import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';
import '../../widgets/submission_list.dart';

class VehiclesScreen extends ConsumerStatefulWidget {
  const VehiclesScreen({super.key});

  @override
  ConsumerState<VehiclesScreen> createState() => _VehiclesScreenState();
}

class _VehiclesScreenState extends ConsumerState<VehiclesScreen> {
  String _search = '';
  bool _photoWarning = false;
  Timer? _typing;

  @override
  void dispose() {
    _typing?.cancel();
    super.dispose();
  }

  void _onSearch(String value) {
    _typing?.cancel();
    _typing = Timer(const Duration(milliseconds: 400), () {
      if (mounted) setState(() => _search = value.trim());
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return Scaffold(
      appBar: AppBar(title: Text(l.navVehicles)),
      body: AsyncView(
        value: ref.watch(currentCampaignProvider),
        onRetry: () => ref.invalidate(campaignsProvider),
        builder: (campaign) => campaign == null
            ? MessageView(icon: Icons.campaign_outlined, title: l.noCampaigns, message: l.noCampaignsHelp)
            : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(Gap.l, Gap.s, Gap.l, Gap.s),
                    child: Column(
                      children: [
                        CampaignSelector(
                          current: campaign,
                          campaigns: ref.watch(campaignsProvider).value ?? const [],
                        ),
                        const SizedBox(height: Gap.m),
                        TextField(
                          onChanged: _onSearch,
                          autocorrect: false,
                          textCapitalization: TextCapitalization.characters,
                          decoration: InputDecoration(
                            hintText: l.searchVehicle,
                            prefixIcon: const Icon(Icons.search_rounded),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: Gap.l, vertical: Gap.s),
                      child: ChoiceChip(
                        avatar: _photoWarning ? null : const Icon(Icons.wrong_location_rounded),
                        label: Text(l.photoWarning),
                        selected: _photoWarning,
                        onSelected: (on) => setState(() => _photoWarning = on),
                      ),
                    ),
                  ),
                  Expanded(
                    child: SubmissionList(
                      campaignId: campaign.id,
                      search: _search,
                      photoWarning: _photoWarning,
                      showMandal: true,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
