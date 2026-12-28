import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../core/api_failure.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../l10n/app_localizations.dart';

/// Every time is shown in India's, even on a phone set to another zone.
DateTime _inIndia(DateTime d) => d.toUtc().add(const Duration(hours: 5, minutes: 30));

extension ContextHelpers on BuildContext {
  L10n get l => L10n.of(this);
  String get languageCode => Localizations.localeOf(this).languageCode;
  TextTheme get text => Theme.of(this).textTheme;

  String nameOf(LocalName name) => name.display(languageCode);
  String date(DateTime d) => DateFormat.yMMMd(languageCode).format(d);
  String dateTime(DateTime d) => DateFormat.MMMd(languageCode).add_jm().format(_inIndia(d));

  /// To the second, with the zone, for comparing when things happened.
  String exactTime(DateTime d) => '${DateFormat.yMMMd(languageCode).add_jms().format(_inIndia(d))} IST';
  String number(int n) => NumberFormat.decimalPattern('en_IN').format(n);

  Future<T?> open<T>(Widget screen) =>
      Navigator.of(this).push<T>(MaterialPageRoute(builder: (_) => screen));

  void notify(String message) => ScaffoldMessenger.of(this)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Shows loading, error and data states the same way everywhere. Data already on
/// screen stays there while it reloads, even if the reload fails.
class AsyncView<T> extends StatelessWidget {
  const AsyncView({super.key, required this.value, required this.onRetry, required this.builder});

  final AsyncValue<T> value;
  final VoidCallback onRetry;
  final Widget Function(T data) builder;

  @override
  Widget build(BuildContext context) {
    if (value.hasValue) return builder(value.requireValue);
    if (value.hasError) return ErrorView(error: value.error!, onRetry: onRetry);
    return const Center(
      child: Padding(padding: EdgeInsets.all(Gap.xl), child: CircularProgressIndicator()),
    );
  }
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final failure = ApiFailure.from(error);
    return MessageView(
      icon: failure.isNetwork ? Icons.wifi_off_rounded : Icons.error_outline_rounded,
      title: failure.message(context.l),
      action: OutlinedButton.icon(
        onPressed: onRetry,
        icon: const Icon(Icons.refresh_rounded),
        label: Text(context.l.retry),
      ),
    );
  }
}

class MessageView extends StatelessWidget {
  const MessageView({super.key, required this.icon, required this.title, this.message, this.action});

  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(Gap.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 48, color: AppColors.textMuted),
          const SizedBox(height: Gap.m),
          Text(title, style: context.text.titleMedium, textAlign: TextAlign.center),
          if (message != null) ...[
            const SizedBox(height: Gap.s),
            Text(
              message!,
              textAlign: TextAlign.center,
              style: context.text.bodyMedium?.copyWith(color: AppColors.textMuted),
            ),
          ],
          if (action != null) ...[const SizedBox(height: Gap.l), action!],
        ],
      ),
    ),
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key});
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: Gap.xl, bottom: Gap.m),
    child: Semantics(header: true, child: Text(title, style: context.text.titleMedium)),
  );
}

/// A coloured message box with an icon, so the meaning never rests on colour alone.
class Notice extends StatelessWidget {
  const Notice({super.key, required this.tone, required this.icon, this.title, this.lines = const []});

  final Tone tone;
  final IconData icon;
  final String? title;
  final List<String> lines;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(Gap.m),
    decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(12)),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: tone.color, size: 22),
        const SizedBox(width: Gap.m),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (title != null) Text(title!, style: const TextStyle(fontWeight: FontWeight.w700)),
              for (final line in lines) Text(line),
            ],
          ),
        ),
      ],
    ),
  );
}

enum Tone {
  neutral(AppColors.navy, Color(0xFFE8EDF5)),
  good(AppColors.green, AppColors.greenTint),
  waiting(AppColors.amber, AppColors.amberTint),
  bad(AppColors.red, AppColors.redTint);

  const Tone(this.color, this.tint);
  final Color color;
  final Color tint;
}

({String label, Tone tone, IconData icon}) statusStyle(L10n l, SubmissionStatus status) => switch (status) {
  SubmissionStatus.pending => (label: l.statusPending, tone: Tone.waiting, icon: Icons.schedule_rounded),
  SubmissionStatus.needsCorrection => (
    label: l.statusNeedsCorrection,
    tone: Tone.waiting,
    icon: Icons.edit_rounded,
  ),
  SubmissionStatus.flagged => (label: l.statusFlagged, tone: Tone.bad, icon: Icons.flag_rounded),
  SubmissionStatus.approved => (label: l.statusApproved, tone: Tone.good, icon: Icons.check_circle_rounded),
  SubmissionStatus.rejected => (label: l.statusRejected, tone: Tone.bad, icon: Icons.cancel_rounded),
};

({String label, Tone tone, IconData icon}) campaignStyle(L10n l, CampaignStatus status) => switch (status) {
  CampaignStatus.upcoming => (label: l.campaignUpcoming, tone: Tone.waiting, icon: Icons.event_rounded),
  CampaignStatus.active => (label: l.campaignActive, tone: Tone.good, icon: Icons.play_circle_rounded),
  CampaignStatus.completed => (label: l.campaignCompleted, tone: Tone.neutral, icon: Icons.task_alt_rounded),
};

String flagText(L10n l, String flag) => switch (flag) {
  'DUPLICATE_REGISTRATION' => l.flagDuplicateRegistration,
  'DUPLICATE_PHOTO' => l.flagDuplicatePhoto,
  'HIGH_PASSENGER_COUNT' => l.flagHighPassengerCount,
  'LOCATION_MISSING' => l.flagLocationMissing,
  'LOCATION_UNRELIABLE' => l.flagLocationUnreliable,
  'MOCK_LOCATION' => l.flagMockLocation,
  'CAPTURE_TIME_GAP' => l.flagCaptureTimeGap,
  _ => l.flagUnusualRegistration,
};

String accuracyText(L10n l, CapturedLocation location) =>
    location.accuracyM == 0 ? l.accuracyUnknown : l.accuracyWithin(location.accuracyM.ceil());

class StatusTag extends StatelessWidget {
  const StatusTag(this.style, {super.key});
  final ({String label, Tone tone, IconData icon}) style;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(color: style.tone.tint, borderRadius: BorderRadius.circular(20)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(style.icon, size: 15, color: style.tone.color),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            style.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: style.tone.color, fontSize: 13, height: 1.3, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}

class StatCard extends StatelessWidget {
  const StatCard({super.key, required this.label, required this.value, required this.icon, this.tone = Tone.neutral});

  final String label;
  final String value;
  final IconData icon;
  final Tone tone;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(Gap.l),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 20, color: tone.color),
                const SizedBox(width: Gap.s),
                Expanded(
                  child: Text(value, style: context.text.titleLarge?.copyWith(fontSize: 24, height: 1.2)),
                ),
              ],
            ),
            const SizedBox(height: Gap.xs),
            Text(label, style: context.text.bodySmall?.copyWith(color: AppColors.textMuted)),
          ],
        ),
      ),
    ),
  );
}

/// Two cards per row, each as tall as its text needs at any font size.
class StatGrid extends StatelessWidget {
  const StatGrid(this.cards, {super.key});
  final List<StatCard> cards;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var i = 0; i < cards.length; i += 2)
        Padding(
          padding: EdgeInsets.only(top: i == 0 ? 0 : Gap.m),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: cards[i]),
                const SizedBox(width: Gap.m),
                Expanded(child: i + 1 < cards.length ? cards[i + 1] : const SizedBox()),
              ],
            ),
          ),
        ),
    ],
  );
}

class InfoRow extends StatelessWidget {
  const InfoRow(this.label, this.value, {super.key, this.strong = false});
  final String label;
  final String value;
  final bool strong;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: Gap.s),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: Text(label, style: context.text.bodyMedium?.copyWith(color: AppColors.textMuted))),
        const SizedBox(width: Gap.m),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: context.text.bodyLarge?.copyWith(fontWeight: strong ? FontWeight.w700 : FontWeight.w500),
          ),
        ),
      ],
    ),
  );
}

/// A button that shows progress and ignores further taps while its work runs.
class BusyButton extends StatefulWidget {
  const BusyButton({super.key, required this.label, required this.onPressed, this.icon, this.color});

  final String label;
  final Future<void> Function() onPressed;
  final IconData? icon;
  final Color? color;

  @override
  State<BusyButton> createState() => _BusyButtonState();
}

class _BusyButtonState extends State<BusyButton> {
  bool _busy = false;

  Future<void> _run() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.onPressed();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => FilledButton.icon(
    style: widget.color == null ? null : FilledButton.styleFrom(backgroundColor: widget.color),
    onPressed: _busy ? null : _run,
    icon: _busy
        ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2.5))
        : Icon(widget.icon ?? Icons.check_rounded),
    label: Text(widget.label, textAlign: TextAlign.center),
  );
}

/// A vehicle photograph loaded through the authenticated API.
class VehiclePhoto extends ConsumerWidget {
  const VehiclePhoto({super.key, required this.id, required this.available, this.thumb = true, this.fit = BoxFit.cover});

  final String? id;
  final bool available;
  final bool thumb;
  final BoxFit fit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (id == null || !available) {
      return _placeholder(Icons.hide_image_outlined, thumb ? null : context.l.photoDeleted);
    }
    final request = (id: id!, thumb: thumb);
    final photo = ref.watch(photoProvider(request));
    if (photo.hasValue) {
      return Image.memory(
        photo.requireValue,
        fit: fit,
        gaplessPlayback: true,
        semanticLabel: context.l.vehicleDetails,
        errorBuilder: (_, _, _) => _placeholder(Icons.broken_image_outlined, null),
      );
    }
    if (photo.hasError) {
      return InkWell(
        onTap: () => ref.invalidate(photoProvider(request)),
        child: _placeholder(Icons.refresh_rounded, thumb ? null : context.l.photoFailed),
      );
    }
    return _placeholder(null, null);
  }

  Widget _placeholder(IconData? icon, String? label) => ColoredBox(
    color: const Color(0xFFE9EDF3),
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) Icon(icon, color: AppColors.textMuted),
          if (label != null)
            Padding(padding: const EdgeInsets.all(Gap.s), child: Text(label, textAlign: TextAlign.center)),
        ],
      ),
    ),
  );
}

/// One vehicle in a list.
class SubmissionCard extends StatelessWidget {
  const SubmissionCard(this.item, {super.key, required this.onTap, this.showMandal = false, this.showCampaign = false});

  final Submission item;
  final VoidCallback onTap;
  final bool showMandal;
  final bool showCampaign;

  @override
  Widget build(BuildContext context) {
    final muted = context.text.bodySmall?.copyWith(color: AppColors.textMuted);
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.m),
      child: Card(
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(Gap.m),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    width: 84,
                    height: 84,
                    child: VehiclePhoto(id: item.photoId, available: item.photoAvailable),
                  ),
                ),
                const SizedBox(width: Gap.m),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.registrationNumber,
                        style: context.text.titleMedium?.copyWith(letterSpacing: 0.6, fontWeight: FontWeight.w700),
                      ),
                      Text(
                        [
                          context.nameOf(item.vehicleType),
                          if (showMandal) context.nameOf(item.mandal),
                          if (showCampaign) item.campaignName,
                        ].join(' · '),
                        style: context.text.bodyMedium,
                      ),
                      if (item.reportedPassengers != null)
                        Text('${context.l.reportedPassengers}: ${item.reportedPassengers}', style: muted),
                      Text(context.dateTime(item.createdAt), style: muted),
                      const SizedBox(height: Gap.s),
                      Wrap(
                        spacing: Gap.s,
                        runSpacing: Gap.xs,
                        children: [
                          StatusTag(statusStyle(context.l, item.status)),
                          if (showMandal && item.hasPhotoWarning)
                            StatusTag((
                              label: context.l.photoWarning,
                              tone: Tone.waiting,
                              icon: Icons.wrong_location_rounded,
                            )),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The campaign picker at the top of a screen.
class CampaignSelector extends ConsumerWidget {
  const CampaignSelector({super.key, required this.current, required this.campaigns});

  final Campaign current;
  final List<Campaign> campaigns;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canChange = campaigns.length > 1;
    return Card(
      color: AppColors.navy,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: Gap.l, vertical: Gap.xs),
        textColor: Colors.white,
        iconColor: Colors.white,
        leading: const Icon(Icons.campaign_rounded),
        title: Text(current.name, style: context.text.titleMedium?.copyWith(color: Colors.white)),
        subtitle: Text(
          '${context.date(current.date)} · ${current.venue}',
          style: context.text.bodyMedium?.copyWith(color: Colors.white),
        ),
        trailing: canChange ? const Icon(Icons.expand_more_rounded) : null,
        onTap: canChange ? () => _choose(context, ref) : null,
      ),
    );
  }

  Future<void> _choose(BuildContext context, WidgetRef ref) async {
    final id = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
      builder: (context) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.only(bottom: Gap.xl),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Gap.l, vertical: Gap.s),
            child: Text(context.l.chooseCampaign, style: context.text.titleLarge),
          ),
          for (final c in campaigns)
            ListTile(
              selected: c.id == current.id,
              title: Text(c.name),
              subtitle: Text('${context.date(c.date)} · ${c.venue}'),
              trailing: StatusTag(campaignStyle(context.l, c.status)),
              onTap: () => Navigator.pop(context, c.id),
            ),
        ],
      ),
    );
    if (id != null) ref.read(chosenCampaignProvider.notifier).choose(id);
  }
}

Future<bool> confirm(BuildContext context, {required String message, required String action, bool danger = false}) async {
  final yes = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      content: Text(message, style: context.text.bodyLarge),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: Text(context.l.cancel)),
        FilledButton(
          style: danger ? FilledButton.styleFrom(backgroundColor: AppColors.red) : null,
          onPressed: () => Navigator.pop(context, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return yes ?? false;
}
