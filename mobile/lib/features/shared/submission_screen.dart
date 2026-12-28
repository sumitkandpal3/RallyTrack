import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api_failure.dart';
import '../../core/providers.dart';
import '../../core/registration.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/common.dart';
import '../../widgets/edit_form.dart';
import '../president/entry_screen.dart';

class SubmissionScreen extends ConsumerWidget {
  const SubmissionScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final user = ref.watch(userProvider);
    final value = ref.watch(submissionProvider(id));
    final item = value.value;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.vehicleDetails),
        actions: [
          if (item != null && user.isAdmin)
            IconButton(
              tooltip: l.correctNumber,
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => context.open<void>(_AdminCorrection(item)),
            ),
        ],
      ),
      body: AsyncView(
        value: value,
        onRetry: () => ref.invalidate(submissionProvider(id)),
        builder: (item) => _Details(item, isAdmin: user.isAdmin),
      ),
      bottomNavigationBar: item == null
          ? null
          : user.isAdmin
          ? _RemoveBar(item)
          : item.campaignActive
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(Gap.l),
                child: FilledButton.icon(
                  onPressed: () => context.open<void>(EntryScreen.correct(original: item, userId: user.id)),
                  icon: const Icon(Icons.edit_rounded),
                  label: Text(l.correctEntry),
                ),
              ),
            )
          : null,
    );
  }
}

class _Details extends StatelessWidget {
  const _Details(this.item, {required this.isAdmin});
  final Submission item;
  final bool isAdmin;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return ListView(
      padding: const EdgeInsets.all(Gap.l),
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: AspectRatio(
            aspectRatio: 4 / 3,
            child: GestureDetector(
              onTap: item.photoAvailable ? () => context.open<void>(_PhotoScreen(item)) : null,
              child: VehiclePhoto(
                id: item.photoId,
                available: item.photoAvailable,
                thumb: false,
                fit: BoxFit.contain,
              ),
            ),
          ),
        ),
        const SizedBox(height: Gap.l),
        Text(
          item.registrationNumber,
          style: context.text.headlineSmall?.copyWith(fontWeight: FontWeight.w700, letterSpacing: 1.5),
        ),
        if (isAdmin && item.flags.isNotEmpty) ...[
          const SizedBox(height: Gap.m),
          Notice(
            tone: Tone.waiting,
            icon: Icons.info_outline_rounded,
            lines: [for (final flag in item.flags) flagText(l, flag)],
          ),
        ],
        const SizedBox(height: Gap.m),
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Gap.l, vertical: Gap.s),
            child: Column(
              children: [
                InfoRow(l.vehicleType, context.nameOf(item.vehicleType)),
                InfoRow(l.reportedPassengers, item.reportedPassengers?.toString() ?? l.notReported),
                InfoRow(l.mandalLabel, context.nameOf(item.mandal)),
                InfoRow(l.campaign, item.campaignName),
                if (isAdmin) InfoRow(l.submittedBy, item.submittedByName),
                InfoRow(l.submittedAt, context.dateTime(item.createdAt)),
                if (item.remarks != null) InfoRow(l.remarksLabel, item.remarks!),
              ],
            ),
          ),
        ),
        if (item.photoId != null) ...[
          SectionTitle(l.photoEvidence),
          _PhotoEvidence(item, isAdmin: isAdmin),
        ],
        if (item.history.isNotEmpty) ...[
          SectionTitle(l.historyTitle),
          Card(
            child: Column(
              children: [
                for (final h in item.history)
                  ListTile(
                    title: Text(_actionText(l, h.action)),
                    subtitle: Text(
                      [l.historyBy(h.actorName, context.dateTime(h.createdAt)), ?h.note].join('\n'),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  static String _actionText(L10n l, String action) => switch (action) {
    'SUBMITTED' => l.actionSubmitted,
    'APPROVED' => l.actionApproved,
    'REJECTED' => l.actionRejected,
    'CORRECTION_REQUESTED' => l.actionCorrectionRequested,
    'AUTO_FLAGGED' => l.actionAutoFlagged,
    _ => l.actionCorrected,
  };
}

/// When and where the photograph was taken, next to the server's own time.
class _PhotoEvidence extends StatelessWidget {
  const _PhotoEvidence(this.item, {required this.isAdmin});
  final Submission item;
  final bool isAdmin;

  Future<void> _openMap(BuildContext context, CapturedLocation at) async {
    final map = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': '${at.latitude},${at.longitude}',
    });
    var opened = false;
    try {
      opened = await launchUrl(map, mode: LaunchMode.externalApplication);
    } on PlatformException {
      // No map or browser on this phone.
    }
    if (!opened && context.mounted) context.notify(context.l.mapFailed);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final location = item.photoLocation;
    final (captured, submitted) = (item.photoCapturedAt, item.photoSubmittedAt);
    final gap = captured == null || submitted == null ? null : submitted.difference(captured).abs();
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Gap.l, Gap.s, Gap.l, Gap.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InfoRow(l.capturedAt, captured == null ? l.locationNotRecorded : context.exactTime(captured)),
            if (submitted != null) InfoRow(l.photoSubmittedAt, context.exactTime(submitted)),
            if (gap != null) InfoRow(l.timeDifference, l.duration(gap.inHours, gap.inMinutes % 60)),
            if (location == null)
              InfoRow(l.capturedLocation, l.locationNotRecorded)
            else ...[
              if (location.address != null) InfoRow(l.capturedAddress, location.address!),
              InfoRow(l.coordinates, location.coordinates),
              InfoRow(l.locationAccuracy, accuracyText(l, location)),
            ],
            const SizedBox(height: Gap.xs),
            Text(l.evidenceNote, style: context.text.bodySmall?.copyWith(color: AppColors.textMuted)),
            if (isAdmin && location != null) ...[
              const SizedBox(height: Gap.m),
              OutlinedButton.icon(
                onPressed: () => _openMap(context, location),
                icon: const Icon(Icons.map_rounded),
                label: Text(l.viewOnMap),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Full screen with zoom, for reading the number plate.
class _PhotoScreen extends StatelessWidget {
  const _PhotoScreen(this.item);
  final Submission item;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(
      backgroundColor: Colors.black,
      foregroundColor: Colors.white,
      title: Text(item.registrationNumber, style: const TextStyle(color: Colors.white, letterSpacing: 1.5)),
    ),
    body: InteractiveViewer(
      maxScale: 8,
      child: SizedBox.expand(
        child: VehiclePhoto(id: item.photoId, available: true, thumb: false, fit: BoxFit.contain),
      ),
    ),
  );
}

/// For an entry that should not be there. Its number can then be registered again.
class _RemoveBar extends ConsumerWidget {
  const _RemoveBar(this.item);
  final Submission item;

  Future<void> _remove(BuildContext context, WidgetRef ref) async {
    final l = context.l;
    if (!await confirm(
      context,
      message: l.removeVehicleQuestion(item.registrationNumber),
      action: l.removeVehicle,
      danger: true,
    )) {
      return;
    }
    final revision = ref.read(revisionProvider.notifier);
    try {
      await ref.read(apiProvider).delete('/submissions/${item.id}', {'version': item.version});
      if (context.mounted) {
        context.notify(l.saved);
        Navigator.pop(context);
      }
    } catch (e) {
      if (context.mounted) context.notify(ApiFailure.from(e).message(l));
    }
    // Also after a failure: someone else may have changed the entry.
    revision.bump();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(Gap.l, Gap.s, Gap.l, Gap.l),
      child: BusyButton(
        label: context.l.removeVehicle,
        icon: Icons.delete_outline_rounded,
        color: AppColors.red,
        onPressed: () => _remove(context, ref),
      ),
    ),
  );
}

/// Administrators can fix a mistyped number or type. The entry is then checked again.
class _AdminCorrection extends ConsumerStatefulWidget {
  const _AdminCorrection(this.item);
  final Submission item;

  @override
  ConsumerState<_AdminCorrection> createState() => _AdminCorrectionState();
}

class _AdminCorrectionState extends ConsumerState<_AdminCorrection> {
  late final _number = TextEditingController(text: widget.item.registrationNumber);
  late String _typeId = widget.item.vehicleType.id;

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final types = (ref.watch(vehicleTypesProvider).value ?? const <VehicleType>[])
        .where((t) => t.isActive || t.id == widget.item.vehicleType.id);
    return EditForm(
      title: context.l.correctNumber,
      onSave: () => ref.read(apiProvider).patch('/submissions/${widget.item.id}', {
        'version': widget.item.version,
        'registrationNumber': _number.text,
        'vehicleTypeId': _typeId,
      }),
      builder: (context) => [
        TextFormField(
          controller: _number,
          inputFormatters: const [RegistrationFormatter()],
          autocorrect: false,
          style: context.text.titleLarge?.copyWith(letterSpacing: 1.5),
          validator: (v) => isPossibleRegistration(v ?? '') ? null : context.l.registrationInvalid,
          decoration: InputDecoration(labelText: context.l.registrationNumber),
        ),
        DropdownButtonFormField<String>(
          // Rebuilt once the list arrives, so the current type can be selected.
          key: ValueKey(types.length),
          initialValue: types.any((t) => t.id == _typeId) ? _typeId : null,
          decoration: InputDecoration(labelText: context.l.vehicleType),
          items: [
            for (final t in types) DropdownMenuItem(value: t.id, child: Text(context.nameOf(t.name))),
          ],
          onChanged: (id) => _typeId = id ?? _typeId,
        ),
      ],
    );
  }
}
