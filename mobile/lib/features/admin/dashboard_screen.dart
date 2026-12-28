import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../widgets/common.dart';
import '../../widgets/submission_list.dart';
import '../shared/submission_screen.dart';
import 'vehicle_chart.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    return Scaffold(
      appBar: AppBar(title: Text(l.navDashboard)),
      body: AsyncView(
        value: ref.watch(currentCampaignProvider),
        onRetry: () => ref.invalidate(campaignsProvider),
        builder: (campaign) => campaign == null
            ? MessageView(icon: Icons.campaign_outlined, title: l.noCampaigns, message: l.noCampaignsHelp)
            : RefreshIndicator(
                onRefresh: () async {
                  ref.read(revisionProvider.notifier).bump();
                  await ref.read(dashboardProvider(campaign.id).future).then((_) {}, onError: (_) {});
                },
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(Gap.l, Gap.s, Gap.l, Gap.xl),
                  children: [
                    CampaignSelector(
                      current: campaign,
                      campaigns: ref.watch(campaignsProvider).value ?? const [],
                    ),
                    const SizedBox(height: Gap.m),
                    AsyncView(
                      value: ref.watch(dashboardProvider(campaign.id)),
                      onRetry: () => ref.invalidate(dashboardProvider(campaign.id)),
                      builder: (data) => _Report(campaign: campaign, data: data),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _Report extends StatelessWidget {
  const _Report({required this.campaign, required this.data});
  final Campaign campaign;
  final Dashboard data;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = data.totals;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StatGrid([
          StatCard(label: l.statSubmitted, value: context.number(t.submitted), icon: Icons.directions_car_rounded),
          StatCard(
            label: l.statVerified,
            value: context.number(t.verified),
            icon: Icons.check_circle_rounded,
            tone: Tone.good,
          ),
          StatCard(
            label: l.statPending,
            value: context.number(t.pending),
            icon: Icons.schedule_rounded,
            tone: Tone.waiting,
          ),
          StatCard(label: l.statFlagged, value: context.number(t.flagged), icon: Icons.flag_rounded, tone: Tone.bad),
          StatCard(label: l.statRejected, value: context.number(t.rejected), icon: Icons.cancel_rounded, tone: Tone.bad),
          StatCard(
            label: l.statMandals,
            value: l.mandalsOf(data.participatingMandals, data.assignedMandals),
            icon: Icons.groups_rounded,
          ),
        ]),
        SectionTitle(l.attendance),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(Gap.l),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                InfoRow(l.attendanceEstimated, context.number(data.estimated), strong: true),
                Padding(
                  padding: const EdgeInsets.only(left: Gap.l),
                  child: Column(
                    children: [
                      InfoRow(l.attendanceReported, context.number(data.reportedPassengers)),
                      InfoRow(l.attendanceDefault, context.number(data.defaultEstimate)),
                    ],
                  ),
                ),
                const Divider(height: Gap.l),
                InfoRow(
                  l.attendanceConfirmed,
                  data.confirmed == null ? l.attendanceNotRecorded : context.number(data.confirmed!),
                  strong: data.confirmed != null,
                ),
                const SizedBox(height: Gap.s),
                Text(l.attendanceNote, style: context.text.bodySmall?.copyWith(color: AppColors.textMuted)),
              ],
            ),
          ),
        ),
        SectionTitle(l.vehiclesByType),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(Gap.l),
            child: data.vehicleTypes.isEmpty ? Text(l.noEntries) : VehicleChart(data.vehicleTypes),
          ),
        ),
        SectionTitle(l.byMandal),
        if (data.mandals.isEmpty) Text(l.noResults),
        for (final row in data.mandals)
          Padding(
            padding: const EdgeInsets.only(bottom: Gap.m),
            child: _MandalCard(
              row,
              onTap: () => context.open<void>(_MandalScreen(campaign: campaign, row: row)),
            ),
          ),
        SectionTitle(l.recentEntries),
        if (data.recent.isEmpty) Text(l.noEntries),
        for (final item in data.recent)
          SubmissionCard(
            item,
            showMandal: true,
            onTap: () => context.open<void>(SubmissionScreen(id: item.id)),
          ),
      ],
    );
  }
}

class _MandalCard extends StatelessWidget {
  const _MandalCard(this.row, {this.onTap});
  final ReportRow row;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    Widget figure(String label, int value, Color color) => Expanded(
      child: Column(
        children: [
          Text('$value', style: context.text.titleMedium?.copyWith(color: value == 0 ? AppColors.textMuted : color)),
          Text(
            label,
            textAlign: TextAlign.center,
            style: context.text.bodySmall?.copyWith(color: AppColors.textMuted, fontSize: 12),
          ),
        ],
      ),
    );
    return Card(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(Gap.l),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(context.nameOf(row.name), style: context.text.titleMedium),
                        Text(row.presidentName ?? l.noPresident, style: context.text.bodyMedium),
                      ],
                    ),
                  ),
                  if (onTap != null) const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
                ],
              ),
              const SizedBox(height: Gap.m),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  figure(l.statSubmitted, row.counts.submitted, AppColors.navy),
                  figure(l.statVerified, row.counts.verified, AppColors.green),
                  figure(l.statPending, row.counts.pending, AppColors.amber),
                  figure(l.statFlagged, row.counts.flagged, AppColors.red),
                ],
              ),
              const SizedBox(height: Gap.m),
              Text(l.estimatedShort(row.estimatedAttendance), style: context.text.bodyMedium),
            ],
          ),
        ),
      ),
    );
  }
}

/// One mandal's figures and entries in one campaign.
class _MandalScreen extends ConsumerStatefulWidget {
  const _MandalScreen({required this.campaign, required this.row});
  final Campaign campaign;
  final ReportRow row;

  @override
  ConsumerState<_MandalScreen> createState() => _MandalScreenState();
}

class _MandalScreenState extends ConsumerState<_MandalScreen> {
  SubmissionStatus? _status;

  @override
  Widget build(BuildContext context) {
    final live = ref.watch(dashboardProvider(widget.campaign.id)).value?.mandals;
    final row = live?.where((m) => m.name.id == widget.row.name.id).firstOrNull ?? widget.row;
    return Scaffold(
      appBar: AppBar(title: Text(context.nameOf(row.name))),
      body: Column(
        children: [
          Padding(padding: const EdgeInsets.fromLTRB(Gap.l, Gap.s, Gap.l, 0), child: _MandalCard(row)),
          StatusFilter(value: _status, onChanged: (s) => setState(() => _status = s)),
          Expanded(
            child: SubmissionList(campaignId: widget.campaign.id, mandalId: row.name.id, status: _status),
          ),
        ],
      ),
    );
  }
}
