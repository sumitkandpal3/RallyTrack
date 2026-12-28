import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api_failure.dart';
import '../../core/providers.dart';
import '../../core/registration.dart';
import '../../core/theme.dart';
import '../../data/draft_store.dart';
import '../../data/models.dart';
import '../../widgets/common.dart';
import '../shared/submission_screen.dart';
import 'camera.dart';
import 'entry_submitter.dart';
import 'locator.dart';
import 'photo_evidence.dart';

/// Registers a new vehicle, or corrects an entry that is still under review.
class EntryScreen extends ConsumerStatefulWidget {
  const EntryScreen.create({super.key, required this.draft}) : original = null;

  EntryScreen.correct({super.key, required Submission this.original, required String userId})
    : draft = Draft(userId: userId, campaignId: original.campaignId)
        ..registration = original.registrationNumber
        ..vehicleTypeId = original.vehicleType.id
        ..passengers = original.reportedPassengers?.toString() ?? ''
        ..remarks = original.remarks ?? '';

  final Draft draft;
  final Submission? original;

  @override
  ConsumerState<EntryScreen> createState() => _EntryScreenState();
}

class _EntryScreenState extends ConsumerState<EntryScreen> {
  final _form = GlobalKey<FormState>();
  final _scroll = ScrollController();
  late final Draft _draft = widget.draft;
  late final _registration = TextEditingController(text: _draft.registration);
  late final _passengers = TextEditingController(text: _draft.passengers);
  late final _remarks = TextEditingController(text: _draft.remarks);

  File? _photo;
  CameraProblem? _cameraProblem;
  LocationProblem? _locationProblem;

  /// Runs while the form is being filled in, so it rarely costs any waiting.
  Future<void>? _locating;
  ApiFailure? _failure;
  bool _photoMissing = false;
  bool _typeMissing = false;
  bool _sending = false;
  double? _progress;

  bool get _isNew => widget.original == null;
  DraftStore get _drafts => ref.read(draftStoreProvider);

  @override
  void initState() {
    super.initState();
    for (final field in [_registration, _passengers, _remarks]) {
      field.addListener(_remember);
    }
    _loadPhoto();
  }

  @override
  void dispose() {
    for (final field in [_registration, _passengers, _remarks]) {
      field.dispose();
    }
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadPhoto() async {
    if (_draft.photoFile == null) return;
    final file = await _drafts.photo(_draft.photoFile!);
    if (!file.existsSync() || _draft.capturedAt == null) {
      // The phone cleared its storage: ask for a new photograph.
      _draft.replacePhoto(null);
      return;
    }
    if (!mounted) return;
    setState(() => _photo = file);
    if (_draft.location == null && _draft.canStillLocate) _startLocating();
  }

  void _startLocating({bool ask = false}) {
    final task = _locate(ask: ask);
    setState(() {
      _locating = task;
    });
    task.whenComplete(() {
      if (mounted && identical(_locating, task)) setState(() => _locating = null);
    });
  }

  /// Records where the current photograph was taken. An answer that arrives
  /// after the photograph was replaced belongs to no one and is dropped.
  Future<void> _locate({required bool ask}) async {
    final locator = ref.read(locatorProvider);
    final photo = _draft.photoFile;
    bool isCurrent() => mounted && _draft.photoFile == photo;
    _locationProblem = null;
    try {
      if (ask) await locator.askPermission();
      final found = await locator.current();
      if (!isCurrent()) return;
      // Trying again must not replace a good reading with a worse one.
      final previous = _draft.location;
      if (found.isBetterThan(previous) || (previous!.mocked && !found.mocked)) {
        setState(() => _draft.location = found);
        _remember();
      }
      await _findAddress(isCurrent);
    } on LocationProblem catch (problem) {
      if (isCurrent()) setState(() => _locationProblem = problem);
    }
  }

  Future<void> _findAddress(bool Function() isCurrent) async {
    final location = _draft.location;
    if (location == null || location.address != null) return;
    final address = await ref.read(locatorProvider).address(location);
    if (address == null || !isCurrent()) return;
    setState(() => _draft.location = location.withAddress(address));
    _remember();
  }

  void _remember() {
    _draft
      ..registration = _registration.text
      ..passengers = _passengers.text
      ..remarks = _remarks.text;
    if (_isNew && !_sending) _drafts.save(_draft);
  }

  Future<void> _takePhoto() async {
    setState(() => _cameraProblem = null);
    try {
      // Saved first: Android may close the app while the camera is open.
      if (_isNew) await _drafts.save(_draft);
      // Asked now, so that the position can be read the moment the photograph exists.
      await ref.read(locatorProvider).askPermission();
      await _drafts.cameraOpened();
      final path = await ref.read(cameraProvider).take();
      if (path == null) return;
      final capturedAt = DateTime.now();
      final previous = _draft.photoFile;
      _draft.replacePhoto(await _drafts.keepPhoto(path), capturedAt: capturedAt);
      _remember();
      await _drafts.deletePhoto(previous);
      final file = await _drafts.photo(_draft.photoFile!);
      if (!mounted) return;
      setState(() {
        _photo = file;
        _photoMissing = false;
      });
      _startLocating();
    } on CameraProblem catch (problem) {
      if (mounted) setState(() => _cameraProblem = problem);
    } on FileSystemException {
      if (mounted) setState(() => _cameraProblem = CameraProblem.unavailable);
    }
  }

  Future<void> _submit() async {
    if (_sending) return;
    FocusScope.of(context).unfocus();
    final fieldsValid = _form.currentState!.validate();
    setState(() {
      _photoMissing = _isNew && _photo == null;
      _typeMissing = _draft.vehicleTypeId == null;
      _failure = null;
    });
    if (_photoMissing) {
      await _scroll.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      return;
    }
    if (!fieldsValid || _typeMissing) return;

    setState(() => _sending = true);
    if (_photo != null && !await _locationSettled()) {
      if (mounted) setState(() => _sending = false);
      return;
    }
    // Saving pauses while sending, and the location may have arrived since.
    if (_isNew) await _drafts.save(_draft);
    if (!mounted) return;
    final submitter = EntrySubmitter(ref.read(apiProvider), _drafts);
    void onProgress(double? value) {
      if (mounted) setState(() => _progress = value);
    }

    try {
      final original = widget.original;
      final result = original == null
          ? await submitter.create(_draft, onProgress)
          : await submitter.correct(original, _draft, onProgress);
      if (!mounted) return;
      ref.read(revisionProvider.notifier).bump();
      if (_isNew) {
        await Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(builder: (_) => _SubmittedScreen(submission: result)),
        );
      } else {
        context.notify(context.l.correctionSent);
        Navigator.pop(context);
      }
    } catch (e) {
      final failure = ApiFailure.from(e);
      if (!mounted) return;
      if (failure.code == 'INVALID_IMAGE' || failure.code == 'IMAGE_TOO_SMALL') {
        _draft.forgetUpload();
      }
      // The list may be out of date: the type was removed, or the campaign closed.
      if (failure.code == 'VEHICLE_TYPE_NOT_AVAILABLE') ref.invalidate(vehicleTypesProvider);
      setState(() => _failure = failure);
      if (failure.code == 'ALREADY_SUBMITTED') await _openReceived(failure.submissionId!);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  /// Waits for the position, then lets the person decide if there is none.
  Future<bool> _locationSettled() async {
    await _locating;
    if (!mounted) return false;
    if (_draft.location != null) {
      // The address needs a connection, which may be back by now.
      if (_draft.imageId == null) await _findAddress(() => mounted);
      return mounted;
    }
    final l = context.l;
    return await confirm(context, message: l.submitWithoutLocation, action: l.submitAnyway) && mounted;
  }

  /// An earlier attempt did reach the server, but its reply was lost and the
  /// details were edited since. Take the person to the saved entry.
  Future<void> _openReceived(String id) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        content: Text(context.l.alreadyReceived),
        actions: [FilledButton(onPressed: () => Navigator.pop(context), child: Text(context.l.openEntry))],
      ),
    );
    await _drafts.clear();
    if (!mounted) return;
    ref.read(revisionProvider.notifier).bump();
    await Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => SubmissionScreen(id: id)));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return PopScope(
      canPop: !_sending,
      child: Scaffold(
        appBar: AppBar(title: Text(_isNew ? l.addVehicle : l.correctEntry)),
        body: AbsorbPointer(
          absorbing: _sending,
          child: Form(
            key: _form,
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.all(Gap.l),
              children: [
                if (widget.original?.reviewNote case final note?) ...[
                  Notice(tone: Tone.waiting, icon: Icons.message_rounded, title: l.adminNote, lines: [note]),
                  const SizedBox(height: Gap.l),
                ],
                _photoSection(),
                const SizedBox(height: Gap.xl),
                TextFormField(
                  controller: _registration,
                  inputFormatters: const [RegistrationFormatter()],
                  textCapitalization: TextCapitalization.characters,
                  keyboardType: TextInputType.visiblePassword, // Letters and digits, no suggestions.
                  autocorrect: false,
                  textInputAction: TextInputAction.done,
                  style: context.text.titleLarge?.copyWith(letterSpacing: 1.5),
                  validator: (v) => isPossibleRegistration(v ?? '') ? null : l.registrationInvalid,
                  decoration: InputDecoration(labelText: l.registrationNumber, hintText: l.registrationHint),
                ),
                const SizedBox(height: Gap.xl),
                _typeSection(),
                const SizedBox(height: Gap.xl),
                TextFormField(
                  controller: _passengers,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
                  validator: (v) {
                    if ((v ?? '').isEmpty) return null;
                    final n = int.parse(v!);
                    return n >= 1 && n <= 150 ? null : l.passengersInvalid;
                  },
                  decoration: InputDecoration(labelText: l.passengers, helperText: l.passengersHelp),
                ),
                const SizedBox(height: Gap.l),
                TextFormField(
                  controller: _remarks,
                  maxLines: 2,
                  maxLength: 500,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(labelText: l.remarks, counterText: ''),
                ),
              ],
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(Gap.l, Gap.s, Gap.l, Gap.l + MediaQuery.viewInsetsOf(context).bottom),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_failure != null) ...[
                  Notice(
                    tone: Tone.bad,
                    icon: _failure!.isNetwork ? Icons.wifi_off_rounded : Icons.error_outline_rounded,
                    title: _failure!.message(l),
                    lines: [if (_isNew) l.draftKept],
                  ),
                  const SizedBox(height: Gap.m),
                ],
                if (_sending) ...[LinearProgressIndicator(value: _progress), const SizedBox(height: Gap.s)],
                FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(58)),
                  onPressed: _sending ? null : _submit,
                  child: Text(
                    _sending && _locating != null
                        ? l.locating
                        : !_sending
                        ? (_failure != null ? l.retry : (_isNew ? l.submitVehicle : l.sendCorrection))
                        : _progress == null
                        ? l.savingEntry
                        : l.uploadingPhoto((_progress! * 100).round()),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _photoSection() {
    final l = context.l;
    final existing = widget.original;
    final photo = _photo;
    final hasPhoto = photo != null || existing?.photoId != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: AspectRatio(
            aspectRatio: 4 / 3,
            child: photo != null
                ? Image.file(photo, fit: BoxFit.contain, semanticLabel: l.vehicleDetails)
                : hasPhoto
                ? VehiclePhoto(
                    id: existing!.photoId,
                    available: existing.photoAvailable,
                    thumb: false,
                    fit: BoxFit.contain,
                  )
                : Material(
                    color: _photoMissing ? AppColors.redTint : const Color(0xFFE8EDF5),
                    child: InkWell(
                      onTap: _takePhoto,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.photo_camera_rounded, size: 56, color: AppColors.navy),
                          const SizedBox(height: Gap.s),
                          Text(l.takePhoto, style: context.text.titleLarge?.copyWith(color: AppColors.navy)),
                        ],
                      ),
                    ),
                  ),
          ),
        ),
        if (photo != null) ...[
          const SizedBox(height: Gap.m),
          CaptureCard(
            capturedAt: _draft.capturedAt!,
            location: _draft.location,
            locating: _locating != null,
            problem: _locationProblem,
            canRetry: _draft.canStillLocate,
            onRetry: () => _draft.canStillLocate ? _startLocating(ask: true) : setState(() {}),
            onOpenSettings: (problem) => ref.read(locatorProvider).openSettings(problem),
          ),
        ],
        const SizedBox(height: Gap.s),
        if (_photoMissing)
          Text(l.photoRequired, style: const TextStyle(color: AppColors.red, fontWeight: FontWeight.w600)),
        Text(
          hasPhoto ? l.photoCheck : l.photoHelp,
          style: context.text.bodyMedium?.copyWith(color: AppColors.textMuted),
        ),
        if (hasPhoto) ...[
          const SizedBox(height: Gap.s),
          OutlinedButton.icon(
            onPressed: _takePhoto,
            icon: const Icon(Icons.replay_rounded),
            label: Text(l.retakePhoto),
          ),
        ],
        if (_cameraProblem != null) ...[
          const SizedBox(height: Gap.m),
          Notice(
            tone: Tone.bad,
            icon: Icons.no_photography_rounded,
            lines: [_cameraProblem == CameraProblem.denied ? l.cameraDenied : l.cameraUnavailable],
          ),
          if (_cameraProblem == CameraProblem.denied && Platform.isIOS)
            TextButton(onPressed: () => launchUrl(Uri.parse('app-settings:')), child: Text(l.openSettings)),
        ],
      ],
    );
  }

  Widget _typeSection() {
    final l = context.l;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l.vehicleType, style: context.text.titleMedium),
        const SizedBox(height: Gap.s),
        AsyncView(
          value: ref.watch(vehicleTypesProvider),
          onRetry: () => ref.invalidate(vehicleTypesProvider),
          builder: (types) => Wrap(
            spacing: Gap.s,
            runSpacing: Gap.s,
            children: [
              for (final type in types)
                ChoiceChip(
                  label: Text(context.nameOf(type.name)),
                  selected: _draft.vehicleTypeId == type.id,
                  onSelected: (_) {
                    setState(() {
                      _draft.vehicleTypeId = type.id;
                      _typeMissing = false;
                    });
                    _remember();
                  },
                ),
            ],
          ),
        ),
        if (_typeMissing)
          Padding(
            padding: const EdgeInsets.only(top: Gap.s),
            child: Text(
              l.vehicleTypeRequired,
              style: const TextStyle(color: AppColors.red, fontWeight: FontWeight.w600),
            ),
          ),
      ],
    );
  }
}

class _SubmittedScreen extends ConsumerWidget {
  const _SubmittedScreen({required this.submission});
  final Submission submission;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final flagged = submission.status == SubmissionStatus.flagged;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(Gap.xl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(
                  flagged ? Icons.flag_rounded : Icons.check_circle_rounded,
                  size: 80,
                  color: flagged ? AppColors.amber : AppColors.green,
                ),
                const SizedBox(height: Gap.l),
                Text(
                  flagged ? l.submittedFlagged : l.submittedTitle,
                  textAlign: TextAlign.center,
                  style: context.text.titleLarge,
                ),
                const SizedBox(height: Gap.s),
                Text(
                  submission.registrationNumber,
                  textAlign: TextAlign.center,
                  style: context.text.headlineSmall?.copyWith(fontWeight: FontWeight.w700, letterSpacing: 1.5),
                ),
                if (submission.flags.isNotEmpty) ...[
                  const SizedBox(height: Gap.l),
                  Notice(
                    tone: Tone.waiting,
                    icon: Icons.info_outline_rounded,
                    lines: [for (final flag in submission.flags) flagText(l, flag)],
                  ),
                ],
                const SizedBox(height: 40),
                FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(60)),
                  onPressed: () => Navigator.of(context).pushReplacement(
                    MaterialPageRoute<void>(
                      builder: (_) => EntryScreen.create(
                        draft: Draft(userId: ref.read(userProvider).id, campaignId: submission.campaignId),
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.add_a_photo_rounded),
                  label: Text(l.addAnother),
                ),
                const SizedBox(height: Gap.m),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                  onPressed: () => Navigator.of(context).popUntil((route) => route.isFirst),
                  icon: const Icon(Icons.home_rounded),
                  label: Text(l.goHome),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
