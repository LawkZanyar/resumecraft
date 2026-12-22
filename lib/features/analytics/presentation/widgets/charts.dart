import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../../core/utils/formatters.dart';
import '../../domain/analytics.dart';

/// Shared look of every chart: theme colors, so they read well in light and
/// dark mode.
TextStyle _axis(BuildContext context) => Theme.of(
  context,
).textTheme.labelSmall!.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);

/// Columns for the last 8 weeks (applications or new applicants).
class WeeklyChart extends StatelessWidget {
  const WeeklyChart({super.key, required this.weeks, required this.label});

  final List<WeekCount> weeks;

  /// For screen readers, e.g. "applications per week".
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final max = weeks.fold<int>(0, (m, w) => w.count > m ? w.count : m);
    return Semantics(
      label: '$label: ${weeks.map((w) => w.count).join(', ')}',
      child: SizedBox(
        height: 180,
        child: BarChart(
          BarChartData(
            maxY: (max < 3 ? 3 : max + 1).toDouble(),
            alignment: BarChartAlignment.spaceAround,
            borderData: FlBorderData(show: false),
            gridData: FlGridData(
              drawVerticalLine: false,
              horizontalInterval: 1,
              getDrawingHorizontalLine: (_) =>
                  FlLine(color: scheme.outlineVariant, strokeWidth: 0.5),
            ),
            barTouchData: const BarTouchData(enabled: false),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(),
              rightTitles: const AxisTitles(),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 24,
                  interval: 1,
                  getTitlesWidget: (v, _) => Text('${v.toInt()}', style: _axis(context)),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 22,
                  getTitlesWidget: (v, _) {
                    final i = v.toInt();
                    if (i < 0 || i >= weeks.length || i.isOdd) return const SizedBox.shrink();
                    return Text(Formatters.shortDate(weeks[i].weekStart), style: _axis(context));
                  },
                ),
              ),
            ),
            barGroups: [
              for (var i = 0; i < weeks.length; i++)
                BarChartGroupData(
                  x: i,
                  barRods: [
                    BarChartRodData(
                      toY: weeks[i].count.toDouble(),
                      width: 14,
                      color: scheme.secondary,
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A labelled horizontal bar per item (status breakdown, funnel, per job).
class HorizontalBars extends StatelessWidget {
  const HorizontalBars({super.key, required this.items});

  /// Label, value and color.
  final List<(String, int, Color)> items;

  @override
  Widget build(BuildContext context) {
    final max = items.fold<int>(0, (m, i) => i.$2 > m ? i.$2 : m);
    final track = Theme.of(context).colorScheme.surfaceContainerHighest;
    return Column(
      children: [
        for (final (label, value, color) in items)
          Semantics(
            label: '$label: $value',
            excludeSemantics: true,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  SizedBox(
                    width: 112,
                    child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: max == 0 ? 0 : value / max,
                        minHeight: 12,
                        color: color,
                        backgroundColor: track,
                      ),
                    ),
                  ),
                  SizedBox(width: 32, child: Text('$value', textAlign: TextAlign.end)),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// A ring of shares (status breakdown).
class ShareRing extends StatelessWidget {
  const ShareRing({super.key, required this.items});

  final List<(String, int, Color)> items;

  @override
  Widget build(BuildContext context) {
    final shown = items.where((i) => i.$2 > 0).toList();
    final total = shown.fold<int>(0, (s, i) => s + i.$2);
    if (total == 0) return const SizedBox.shrink();
    return Semantics(
      label: shown.map((i) => '${i.$1} ${i.$2}').join(', '),
      excludeSemantics: true,
      child: SizedBox(
        height: 160,
        child: PieChart(
          PieChartData(
            centerSpaceRadius: 42,
            sectionsSpace: 2,
            sections: [
              for (final (_, value, color) in shown)
                PieChartSectionData(
                  value: value.toDouble(),
                  color: color,
                  radius: 28,
                  title: '${(value * 100 / total).round()}%',
                  titleStyle: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bullet list of the text summary.
class TrendSummary extends StatelessWidget {
  const TrendSummary({super.key, required this.lines});

  final List<String> lines;

  @override
  Widget build(BuildContext context) => Column(
    key: const Key('trend_summary'),
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final l in lines)
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('•  '),
              Expanded(child: Text(l)),
            ],
          ),
        ),
    ],
  );
}
