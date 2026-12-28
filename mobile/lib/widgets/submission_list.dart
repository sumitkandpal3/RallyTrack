import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api_client.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../features/shared/submission_screen.dart';
import 'common.dart';

/// Vehicle entries, loaded a page at a time as the reader scrolls.
class SubmissionList extends ConsumerStatefulWidget {
  const SubmissionList({
    super.key,
    this.campaignId,
    this.mandalId,
    this.status,
    this.search,
    this.photoWarning = false,
    this.showMandal = false,
    this.showCampaign = false,
  });

  final String? campaignId;
  final String? mandalId;
  final SubmissionStatus? status;
  final String? search;

  /// Only entries whose photograph has a location or time warning.
  final bool photoWarning;
  final bool showMandal;
  final bool showCampaign;

  Json get _query => {
    'campaignId': campaignId,
    'mandalId': mandalId,
    'status': status?.wire,
    'search': search,
    if (photoWarning) 'photoWarning': true,
    'pageSize': 25,
  };

  @override
  ConsumerState<SubmissionList> createState() => _SubmissionListState();
}

class _SubmissionListState extends ConsumerState<SubmissionList> {
  List<Submission>? _items;
  Object? _error;
  int _page = 0;
  bool _hasMore = true;
  bool _loading = false;

  /// Replies that belong to an earlier filter are ignored.
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void didUpdateWidget(SubmissionList old) {
    super.didUpdateWidget(old);
    if (old._query.toString() != widget._query.toString()) {
      _items = null;
      _reload();
    }
  }

  Future<void> _reload() {
    _generation++;
    _loading = false;
    _hasMore = true;
    _page = 0;
    return _loadNext();
  }

  Future<void> _loadNext() async {
    if (_loading || !_hasMore) return;
    _loading = true;
    final generation = _generation;
    final page = _page + 1;
    try {
      final result = await ref.read(apiProvider).getPage('/submissions', {...widget._query, 'page': page});
      if (!mounted || generation != _generation) return;
      setState(() {
        final kept = page == 1 ? const <Submission>[] : _items ?? const <Submission>[];
        final known = {for (final s in kept) s.id};
        // An entry added meanwhile shifts the pages, so skip repeats.
        _items = [...kept, ...result.items.map(Submission.fromJson).where((s) => !known.contains(s.id))];
        _page = page;
        _hasMore = result.items.isNotEmpty && page * 25 < result.total;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(revisionProvider, (_, _) => _reload());
    final items = _items;
    if (items == null) {
      return _error == null
          ? const Center(child: CircularProgressIndicator())
          : ErrorView(
              error: _error!,
              onRetry: () {
                setState(() => _error = null);
                _reload();
              },
            );
    }
    return RefreshIndicator(
      onRefresh: _reload,
      child: items.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                MessageView(icon: Icons.directions_car_outlined, title: context.l.noEntries),
              ],
            )
          : NotificationListener<ScrollNotification>(
              onNotification: (n) {
                if (n.metrics.extentAfter < 400 && _error == null) _loadNext();
                return false;
              },
              child: ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(Gap.l, Gap.s, Gap.l, Gap.xl),
                itemCount: items.length + 1,
                itemBuilder: (context, i) {
                  if (i == items.length) return _footer();
                  return SubmissionCard(
                    items[i],
                    showMandal: widget.showMandal,
                    showCampaign: widget.showCampaign,
                    onTap: () => context.open<void>(SubmissionScreen(id: items[i].id)),
                  );
                },
              ),
            ),
    );
  }

  Widget _footer() {
    if (_error != null) {
      return Center(
        child: TextButton.icon(
          onPressed: () {
            setState(() => _error = null);
            _loadNext();
          },
          icon: const Icon(Icons.refresh_rounded),
          label: Text(context.l.retry),
        ),
      );
    }
    if (!_hasMore) return const SizedBox();
    return const Padding(
      padding: EdgeInsets.all(Gap.l),
      child: Center(child: CircularProgressIndicator()),
    );
  }
}

/// Status chips above a list. Null means every status.
class StatusFilter extends StatelessWidget {
  const StatusFilter({super.key, required this.value, required this.onChanged, this.trailing});

  final SubmissionStatus? value;
  final ValueChanged<SubmissionStatus?> onChanged;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: Gap.l, vertical: Gap.s),
    child: Row(
      children: [
        for (final status in [null, ...SubmissionStatus.values])
          Padding(
            padding: const EdgeInsets.only(right: Gap.s),
            child: ChoiceChip(
              label: Text(status == null ? context.l.filterAll : statusStyle(context.l, status).label),
              selected: value == status,
              onSelected: (_) => onChanged(status),
            ),
          ),
        ?trailing,
      ],
    ),
  );
}
