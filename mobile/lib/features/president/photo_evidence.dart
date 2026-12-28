import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../data/models.dart';
import '../../widgets/common.dart';
import 'locator.dart';

/// When and where the photograph was taken. Read only, by design.
class CaptureCard extends StatelessWidget {
  const CaptureCard({
    super.key,
    required this.capturedAt,
    required this.location,
    required this.locating,
    required this.problem,
    required this.canRetry,
    required this.onRetry,
    required this.onOpenSettings,
  });

  final DateTime capturedAt;
  final CapturedLocation? location;
  final bool locating;
  final LocationProblem? problem;

  /// False once so much time has passed that a new reading would mislead.
  final bool canRetry;
  final VoidCallback onRetry;
  final ValueChanged<LocationProblem> onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final location = this.location;
    final warning = switch (location) {
      _ when locating => null,
      null => switch (problem) {
        LocationProblem.denied || LocationProblem.deniedForever => l.locationDenied,
        LocationProblem.serviceOff => l.locationOff,
        _ => l.locationUnavailable,
      },
      _ when location.mocked => l.locationMocked,
      _ when location.isRough => l.locationRough,
      _ => null,
    };
    final settings = switch (problem) {
      LocationProblem.deniedForever || LocationProblem.serviceOff => problem,
      // Only approximate location may have been allowed.
      _ when location?.isRough ?? false => LocationProblem.denied,
      _ => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(Gap.m),
            child: Column(
              children: [
                _line(context, Icons.schedule_rounded, l.capturedAt, context.exactTime(capturedAt)),
                const SizedBox(height: Gap.m),
                if (location != null)
                  _line(
                    context,
                    Icons.place_rounded,
                    l.capturedLocation,
                    location.address ?? location.coordinates,
                    [if (location.address != null) location.coordinates, accuracyText(l, location)].join(' · '),
                  )
                else
                  _line(
                    context,
                    Icons.place_rounded,
                    l.capturedLocation,
                    locating ? l.locating : l.locationNotRecorded,
                  ),
                if (locating) const Padding(padding: EdgeInsets.only(top: Gap.m), child: LinearProgressIndicator()),
              ],
            ),
          ),
        ),
        if (warning != null) ...[
          const SizedBox(height: Gap.s),
          Notice(
            tone: location == null ? Tone.bad : Tone.waiting,
            icon: Icons.location_off_rounded,
            lines: [warning, if (!canRetry) l.locationExpired],
          ),
          if (canRetry)
            Wrap(
              alignment: WrapAlignment.end,
              children: [
                if (settings != null)
                  TextButton(onPressed: () => onOpenSettings(settings), child: Text(l.openSettings)),
                TextButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.my_location_rounded),
                  label: Text(l.locationRetry),
                ),
              ],
            ),
        ],
      ],
    );
  }

  static Widget _line(BuildContext context, IconData icon, String label, String value, [String? detail]) {
    final muted = context.text.bodySmall?.copyWith(color: AppColors.textMuted);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 22, color: AppColors.navy),
        const SizedBox(width: Gap.m),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: muted),
              Text(value, style: context.text.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
              if (detail != null) Text(detail, style: muted),
            ],
          ),
        ),
      ],
    );
  }
}
