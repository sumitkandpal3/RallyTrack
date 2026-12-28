import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../data/draft_store.dart';
import '../../data/models.dart';
import '../../widgets/common.dart';
import '../shared/submission_screen.dart';
import 'camera.dart';
import 'entry_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  @override
  void initState() {
    super.initState();
    _recoverPhoto();
  }

  /// Android may close the app while the camera is open. The photograph then
  /// arrives on the next launch and belongs to the draft.
  Future<void> _recoverPhoto() async {
    final path = await ref.read(cameraProvider).recoverLost();
    if (path == null || !mounted) return;
    final drafts = ref.read(draftStoreProvider);
    // Without a reliable time it has to be taken again; typed details stay.
    final capturedAt = drafts.recoveredCaptureTime(File(path));
    if (capturedAt == null) return;
    final draft = drafts.read(ref.read(userProvider).id) ?? await _newDraft();
    if (draft == null) return;
    await drafts.deletePhoto(draft.photoFile);
    draft.replacePhoto(await drafts.keepPhoto(path), capturedAt: capturedAt);
    await drafts.save(draft);
    if (mounted) setState(() {});
  }

  Future<Draft?> _newDraft() async {
    try {
      await ref.read(campaignsProvider.future);
    } catch (_) {
      return null;
    }
    final campaign = ref.read(currentCampaignProvider).value;
    return campaign == null ? null : Draft(userId: ref.read(userProvider).id, campaignId: campaign.id);
  }

  Future<void> _openEntry(Draft draft) async {
    await context.open<void>(EntryScreen.create(draft: draft));
    if (mounted) setState(() {});
  }

  Future<void> _refresh() async {
    ref.read(revisionProvider.notifier).bump();
    await ref.read(campaignsProvider.future).then((_) {}, onError: (_) {});
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final user = ref.watch(userProvider);
    // Kept loaded, and reloaded with this page, so the form works offline later.
    ref.listen(vehicleTypesProvider, (_, _) {});
    final current = ref.watch(currentCampaignProvider);
    final campaign = current.value;
    final campaigns = ref.watch(campaignsProvider).value ?? const <Campaign>[];
    final saved = ref.watch(draftStoreProvider).read(user.id);
    // A draft for a campaign that has since closed can no longer be sent.
    final draft = saved != null && campaigns.any((c) => c.id == saved.campaignId) ? saved : null;

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(Gap.l, Gap.xl, Gap.l, floatingButtonSpace),
            children: [
              Text(l.greeting(user.name), style: context.text.titleLarge?.copyWith(color: AppColors.navy)),
              if (user.mandal != null)
                Text(l.mandalNamed(context.nameOf(user.mandal!)), style: context.text.bodyLarge),
              const SizedBox(height: Gap.l),
              AsyncView(
                value: current,
                onRetry: _refresh,
                builder: (campaign) => campaign == null
                    ? MessageView(
                        icon: Icons.event_busy_rounded,
                        title: l.noActiveCampaign,
                        message: l.noActiveCampaignHelp,
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          CampaignSelector(current: campaign, campaigns: campaigns),
                          if (draft != null) ...[
                            const SizedBox(height: Gap.m),
                            _DraftCard(
                              draft: draft,
                              onContinue: () => _openEntry(draft),
                              onDiscard: () async {
                                if (!await confirm(
                                  context,
                                  message: l.discardDraftQuestion,
                                  action: l.discardDraft,
                                  danger: true,
                                )) {
                                  return;
                                }
                                await ref.read(draftStoreProvider).clear();
                                if (mounted) setState(() {});
                              },
                            ),
                          ],
                          const SizedBox(height: Gap.m),
                          _Summary(campaignId: campaign.id),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: campaign == null
          ? null
          : Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.l),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(64),
                    elevation: 3,
                    textStyle: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
                  ),
                  onPressed: () => _openEntry(draft ?? Draft(userId: user.id, campaignId: campaign.id)),
                  icon: const Icon(Icons.add_a_photo_rounded, size: 26),
                  label: Text(l.addVehicle),
                ),
              ),
            ),
    );
  }
}

class _DraftCard extends StatelessWidget {
  const _DraftCard({required this.draft, required this.onContinue, required this.onDiscard});

  final Draft draft;
  final VoidCallback onContinue;
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(Gap.l, Gap.m, Gap.s, Gap.xs),
    decoration: BoxDecoration(color: AppColors.amberTint, borderRadius: BorderRadius.circular(16)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(context.l.draftFound, style: context.text.titleMedium),
        if (draft.registration.isNotEmpty) Text(draft.registration),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton(onPressed: onDiscard, child: Text(context.l.discardDraft)),
            TextButton(onPressed: onContinue, child: Text(context.l.draftContinue)),
          ],
        ),
      ],
    ),
  );
}

class _Summary extends ConsumerWidget {
  const _Summary({required this.campaignId});
  final String campaignId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    return AsyncView(
      value: ref.watch(homeSummaryProvider(campaignId)),
      onRetry: () => ref.invalidate(homeSummaryProvider(campaignId)),
      builder: (summary) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StatGrid([
            StatCard(
              label: l.statSubmitted,
              value: '${summary.totals.submitted}',
              icon: Icons.directions_car_rounded,
            ),
            StatCard(
              label: l.statVerified,
              value: '${summary.totals.verified}',
              icon: Icons.check_circle_rounded,
              tone: Tone.good,
            ),
            StatCard(
              label: l.statPending,
              value: '${summary.totals.pending}',
              icon: Icons.schedule_rounded,
              tone: Tone.waiting,
            ),
            StatCard(
              label: l.statFlagged,
              value: '${summary.totals.flagged}',
              icon: Icons.flag_rounded,
              tone: Tone.bad,
            ),
          ]),
          SectionTitle(l.recentEntries),
          if (summary.recent.isEmpty)
            MessageView(
              icon: Icons.directions_car_outlined,
              title: l.noEntries,
              message: l.noEntriesHelp,
            ),
          for (final item in summary.recent)
            SubmissionCard(item, onTap: () => context.open<void>(SubmissionScreen(id: item.id))),
        ],
      ),
    );
  }
}
