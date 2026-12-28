import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api_failure.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../widgets/common.dart';
import '../../widgets/edit_form.dart';
import 'management_screen.dart';

class CampaignsScreen extends ConsumerWidget {
  const CampaignsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    return Scaffold(
      appBar: AppBar(title: Text(l.navCampaigns)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.open<void>(const _CampaignForm(null)),
        icon: const Icon(Icons.add_rounded),
        label: Text(l.newCampaign),
      ),
      body: AsyncView(
        value: ref.watch(campaignsProvider),
        onRetry: () => ref.invalidate(campaignsProvider),
        builder: (campaigns) => campaigns.isEmpty
            ? MessageView(icon: Icons.campaign_outlined, title: l.noCampaigns, message: l.noCampaignsHelp)
            : RefreshIndicator(
                onRefresh: () => ref.refresh(campaignsProvider.future).then((_) {}, onError: (_) {}),
                child: ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(Gap.l, Gap.s, Gap.l, floatingButtonSpace),
                  itemCount: campaigns.length,
                  separatorBuilder: (_, _) => const SizedBox(height: Gap.m),
                  itemBuilder: (context, i) => _CampaignCard(campaigns[i]),
                ),
              ),
      ),
    );
  }
}

class _CampaignCard extends StatelessWidget {
  const _CampaignCard(this.campaign);
  final Campaign campaign;

  @override
  Widget build(BuildContext context) => Card(
    child: InkWell(
      onTap: () => context.open<void>(_CampaignLoader(campaign.id)),
      child: Padding(
        padding: const EdgeInsets.all(Gap.l),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(campaign.name, style: context.text.titleMedium),
            const SizedBox(height: Gap.xs),
            Text('${context.date(campaign.date)} · ${campaign.venue}'),
            Text(
              context.l.campaignSummary(campaign.mandalCount, campaign.submissionCount),
              style: context.text.bodyMedium?.copyWith(color: AppColors.textMuted),
            ),
            const SizedBox(height: Gap.s),
            StatusTag(campaignStyle(context.l, campaign.status)),
          ],
        ),
      ),
    ),
  );
}

/// Loads the full campaign, with its mandals, before it can be edited.
class _CampaignLoader extends ConsumerWidget {
  const _CampaignLoader(this.id);
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(campaignDetailProvider(id));
    if (value.hasValue) return _CampaignForm(value.requireValue);
    return Scaffold(
      appBar: AppBar(title: Text(context.l.editCampaign)),
      body: AsyncView(
        value: value,
        onRetry: () => ref.invalidate(campaignDetailProvider(id)),
        builder: (_) => const SizedBox(),
      ),
    );
  }
}

class _CampaignForm extends ConsumerStatefulWidget {
  const _CampaignForm(this.campaign);
  final Campaign? campaign;

  @override
  ConsumerState<_CampaignForm> createState() => _CampaignFormState();
}

class _CampaignFormState extends ConsumerState<_CampaignForm> {
  late final _name = TextEditingController(text: widget.campaign?.name);
  late final _venue = TextEditingController(text: widget.campaign?.venue);
  late final _description = TextEditingController(text: widget.campaign?.description);
  late DateTime? _date = widget.campaign?.date;
  late CampaignStatus _status = widget.campaign?.status ?? CampaignStatus.upcoming;
  late final Set<String> _mandals = {...?widget.campaign?.mandalIds};

  @override
  void dispose() {
    for (final c in [_name, _venue, _description]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final api = ref.read(apiProvider);
    final body = {
      'name': _name.text.trim(),
      'date': DateFormat('yyyy-MM-dd', 'en').format(_date!),
      'venue': _venue.text.trim(),
      'description': _description.text.trim(),
      'status': _status.wire,
      'mandalIds': _mandals.toList(),
    };
    final campaign = widget.campaign;
    if (campaign == null) {
      await api.post('/campaigns', body);
    } else {
      await api.patch('/campaigns/${campaign.id}', body);
    }
  }

  Future<void> _delete(String path, {String? confirmName, bool close = false}) async {
    try {
      await ref.read(apiProvider).delete(path, confirmName == null ? null : {'confirmName': confirmName});
      if (!mounted) return;
      context.notify(context.l.saved);
      if (close) Navigator.pop(context);
      ref.read(revisionProvider.notifier).bump();
    } catch (e) {
      if (mounted) context.notify(ApiFailure.from(e).message(context.l));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final campaign = widget.campaign;
    return EditForm(
      title: campaign == null ? l.newCampaign : l.editCampaign,
      onSave: _save,
      builder: (context) => [
        LabeledField(controller: _name, label: l.campaignName, maxLength: 150),
        FormField<DateTime>(
          initialValue: _date,
          validator: (v) => v == null ? l.requiredField : null,
          builder: (field) => InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () async {
              final now = DateTime.now();
              final picked = await showDatePicker(
                context: context,
                initialDate: _date ?? now,
                firstDate: DateTime(now.year - 5),
                lastDate: DateTime(now.year + 5),
              );
              if (picked == null) return;
              _date = picked;
              field.didChange(picked);
            },
            child: InputDecorator(
              isEmpty: field.value == null,
              decoration: InputDecoration(
                labelText: l.campaignDate,
                errorText: field.errorText,
                suffixIcon: const Icon(Icons.calendar_today_rounded),
              ),
              child: field.value == null ? null : Text(context.date(field.value!), style: context.text.bodyLarge),
            ),
          ),
        ),
        LabeledField(controller: _venue, label: l.venue, maxLength: 200),
        LabeledField(
          controller: _description,
          label: l.description,
          required: false,
          maxLength: 1000,
          maxLines: 3,
        ),
        DropdownButtonFormField<CampaignStatus>(
          initialValue: _status,
          decoration: InputDecoration(labelText: l.status, helperText: l.campaignStatusHelp),
          items: [
            for (final s in CampaignStatus.values)
              DropdownMenuItem(value: s, child: Text(campaignStyle(l, s).label)),
          ],
          onChanged: (s) => _status = s ?? _status,
        ),
        _MandalPicker(selected: _mandals),
      ],
      footer: [
        if (campaign != null) ...[
          SectionTitle(l.dataRetention),
          Text(l.dataRetentionHelp, style: context.text.bodyMedium?.copyWith(color: AppColors.textMuted)),
          const SizedBox(height: Gap.m),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: AppColors.red),
            onPressed: campaign.status != CampaignStatus.completed
                ? null
                : () async {
                    if (await confirm(context, message: l.deletePhotosQuestion, action: l.delete, danger: true)) {
                      await _delete('/campaigns/${campaign.id}/photos');
                    }
                  },
            icon: const Icon(Icons.hide_image_outlined),
            label: Text(l.deletePhotos),
          ),
          const SizedBox(height: Gap.m),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: AppColors.red),
            onPressed: campaign.status != CampaignStatus.completed && campaign.submissionCount > 0
                ? null
                : () async {
                    final typed = await showDialog<String>(
                      context: context,
                      builder: (_) => const _DeleteCampaignDialog(),
                    );
                    if (typed != null) {
                      await _delete('/campaigns/${campaign.id}', confirmName: typed, close: true);
                    }
                  },
            icon: const Icon(Icons.delete_outline_rounded),
            label: Text(l.deleteCampaign),
          ),
        ],
      ],
    );
  }
}

class _DeleteCampaignDialog extends StatefulWidget {
  const _DeleteCampaignDialog();
  @override
  State<_DeleteCampaignDialog> createState() => _DeleteCampaignDialogState();
}

class _DeleteCampaignDialogState extends State<_DeleteCampaignDialog> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.l.deleteCampaign),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(context.l.deleteCampaignQuestion),
        const SizedBox(height: Gap.l),
        TextField(controller: _name, decoration: InputDecoration(labelText: context.l.campaignName)),
      ],
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: Text(context.l.cancel)),
      FilledButton(
        style: FilledButton.styleFrom(backgroundColor: AppColors.red),
        onPressed: () => Navigator.pop(context, _name.text),
        child: Text(context.l.delete),
      ),
    ],
  );
}

class _MandalPicker extends ConsumerStatefulWidget {
  const _MandalPicker({required this.selected});

  /// Changed in place; the form reads it when saving.
  final Set<String> selected;

  @override
  ConsumerState<_MandalPicker> createState() => _MandalPickerState();
}

class _MandalPickerState extends ConsumerState<_MandalPicker> {
  String? _newest;

  /// Something added from here is meant for this campaign, so its mandal is ticked.
  void _select(String mandalId) => setState(() {
    _newest = mandalId;
    widget.selected.add(mandalId);
  });

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return Card(
      child: AsyncView(
        value: ref.watch(mandalsProvider),
        onRetry: () => ref.invalidate(mandalsProvider),
        builder: (all) {
          final mandals = all.where((m) => m.isActive || widget.selected.contains(m.id)).toList();
          final allSelected = mandals.isNotEmpty && mandals.every((m) => widget.selected.contains(m.id));
          final list = ExpansionTile(
            shape: const Border(),
            initiallyExpanded: mandals.length <= 8,
            title: Text(l.assignedMandals),
            subtitle: Text(l.selectedCount(widget.selected.length)),
            children: [
              CheckboxListTile(
                title: Text(l.selectAll, style: const TextStyle(fontWeight: FontWeight.w600)),
                value: allSelected,
                onChanged: (_) => setState(() {
                  allSelected ? widget.selected.clear() : widget.selected.addAll(mandals.map((m) => m.id));
                }),
              ),
              for (final m in mandals)
                CheckboxListTile(
                  title: Text(context.nameOf(m.name)),
                  subtitle: Text(l.memberCount(m.memberCount)),
                  value: widget.selected.contains(m.id),
                  onChanged: (on) => setState(() {
                    on! ? widget.selected.add(m.id) : widget.selected.remove(m.id);
                  }),
                ),
            ],
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              list,
              const Divider(),
              Wrap(
                children: [
                  TextButton.icon(
                    onPressed: () => context.open<void>(MandalForm(null, onCreated: _select)),
                    icon: const Icon(Icons.add_location_alt_outlined),
                    label: Text(l.newMandal),
                  ),
                  TextButton.icon(
                    onPressed: () => context.open<void>(
                      MemberForm(
                        null,
                        mandalId: _newest ?? (widget.selected.length == 1 ? widget.selected.first : null),
                        onCreated: _select,
                      ),
                    ),
                    icon: const Icon(Icons.person_add_alt_1_outlined),
                    label: Text(l.newMember),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
