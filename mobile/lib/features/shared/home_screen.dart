import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../data/draft_store.dart';
import '../../data/models.dart';
import '../../widgets/common.dart';
import '../president/camera.dart';
import '../president/entry_screen.dart';

/// The same page for everyone; mandal presidents can also add a vehicle here.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  @override
  void initState() {
    super.initState();
    if (!ref.read(userProvider).isAdmin) _recoverPhoto();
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
    if (!user.isAdmin) ref.listen(vehicleTypesProvider, (_, _) {});
    final current = ref.watch(currentCampaignProvider);
    final campaign = current.value;
    final campaigns = ref.watch(campaignsProvider).value ?? const <Campaign>[];
    final saved = ref.watch(draftStoreProvider).read(user.id);
    // A draft for a campaign that has since closed can no longer be sent.
    final draft = saved != null && campaigns.any((c) => c.id == saved.campaignId) ? saved : null;

    return Scaffold(
      appBar: AppBar(
        title: campaign == null
            ? Text(l.navHome)
            : campaigns.length < 2
            ? Text(campaign.name)
            : InkWell(
                onTap: () => chooseCampaign(context, ref, campaign, campaigns),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(child: Text(campaign.name, overflow: TextOverflow.ellipsis)),
                    const Icon(Icons.expand_more_rounded),
                  ],
                ),
              ),
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(Gap.l, Gap.s, Gap.l, floatingButtonSpace),
          children: [
            AsyncView(
              value: current,
              onRetry: _refresh,
              builder: (campaign) => campaign == null
                  ? MessageView(
                      icon: Icons.event_busy_rounded,
                      title: user.isAdmin ? l.noCampaigns : l.noActiveCampaign,
                      message: user.isAdmin ? l.noCampaignsHelp : l.noActiveCampaignHelp,
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (draft != null) ...[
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
                          const SizedBox(height: Gap.m),
                        ],
                        AsyncView(
                          value: ref.watch(summaryProvider(campaign.id)),
                          onRetry: () => ref.invalidate(summaryProvider(campaign.id)),
                          builder: _Summary.new,
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: campaign == null || user.isAdmin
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

/// Two figures and one chart. Everything else is on the other tabs.
class _Summary extends StatelessWidget {
  const _Summary(this.summary);
  final CampaignSummary summary;

  @override
  Widget build(BuildContext context) {
    final presidents = summary.presidents;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(child: _figure(context, summary.vehicles, context.l.vehiclesRegistered)),
        const SizedBox(height: Gap.m),
        Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _figure(context, presidents.length, context.l.presidents),
              if (presidents.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(Gap.l, 0, Gap.l, Gap.l),
                  child: _PresidentChart(presidents),
                ),
            ],
          ),
        ),
      ],
    );
  }

  static Widget _figure(BuildContext context, int value, String label) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.all(Gap.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.number(value),
            style: context.text.displayMedium?.copyWith(color: AppColors.navy, fontWeight: FontWeight.w700, height: 1.1),
          ),
          Text(label, style: context.text.bodyLarge?.copyWith(color: AppColors.textMuted)),
        ],
      ),
    ),
  );
}

/// One bar per president, longest first. Lengths share a scale that starts at zero.
class _PresidentChart extends StatelessWidget {
  const _PresidentChart(this.presidents);
  final List<({String name, int vehicles})> presidents;

  @override
  Widget build(BuildContext context) {
    final most = presidents.map((p) => p.vehicles).reduce(max);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final p in presidents)
          Padding(
            padding: const EdgeInsets.only(top: Gap.l),
            child: MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(p.name, style: context.text.bodyLarge)),
                      const SizedBox(width: Gap.m),
                      Text(
                        context.number(p.vehicles),
                        style: context.text.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: most == 0 ? 0 : p.vehicles / most,
                    child: Container(
                      height: 14,
                      decoration: const BoxDecoration(
                        color: AppColors.navy,
                        borderRadius: BorderRadius.horizontal(right: Radius.circular(4)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
