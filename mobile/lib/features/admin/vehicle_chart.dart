import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../data/models.dart';
import '../../widgets/common.dart';

/// Vehicles per type: the full bar is everything submitted, its dark part is
/// verified. Each bar carries its numbers, so nothing depends on colour alone.
class VehicleChart extends StatelessWidget {
  const VehicleChart(this.rows, {super.key});
  final List<ReportRow> rows;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final longest = rows.map((r) => r.counts.submitted).reduce(max);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: Gap.l,
          children: [_legend(context, AppColors.navy, l.chartVerified), _legend(context, AppColors.navyTint, l.chartOther)],
        ),
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.only(top: Gap.l),
            child: MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(context.nameOf(row.name))),
                      Text(
                        l.chartValue(row.counts.verified, row.counts.submitted),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  _bar(row.counts, longest),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _legend(BuildContext context, Color color, String label) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
      ),
      const SizedBox(width: 6),
      Text(label, style: context.text.bodySmall),
    ],
  );

  Widget _bar(Counts counts, int longest) {
    final other = counts.submitted - counts.verified;
    const end = BorderRadius.horizontal(right: Radius.circular(4));
    Widget part(int size, Color color, {required bool last}) => Expanded(
      flex: size,
      child: DecoratedBox(
        decoration: BoxDecoration(color: color, borderRadius: last ? end : null),
        child: const SizedBox.expand(),
      ),
    );
    return SizedBox(
      height: 12,
      child: Row(
        children: [
          if (counts.verified > 0) part(counts.verified, AppColors.navy, last: other == 0),
          if (counts.verified > 0 && other > 0) const SizedBox(width: 2),
          if (other > 0) part(other, AppColors.navyTint, last: true),
          if (longest > counts.submitted) Spacer(flex: longest - counts.submitted),
        ],
      ),
    );
  }
}
