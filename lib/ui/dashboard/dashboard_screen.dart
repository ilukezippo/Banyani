import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/money.dart';
import '../../data/providers.dart';
import '../../domain/ledger.dart';
import '../../l10n/strings.dart';
import '../common.dart';

const _palette = [
  Color(0xFFB4683A),
  Color(0xFF3A6EA5),
  Color(0xFF5B8C5A),
  Color(0xFFC9A227),
  Color(0xFF8E5572),
  Color(0xFF4F9D9D),
  Color(0xFFD9774B),
  Color(0xFF6C6F7D),
];

Widget _section(BuildContext context, String title) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
      child: Text(title, style: Theme.of(context).textTheme.titleMedium),
    );

class SpendPie extends StatelessWidget {
  final HouseData data;
  const SpendPie({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final byCo = spendByCompany(data.contracts, data.txns);
    final byCat = spendByCategory(data.txns);
    final entries = <(String, int)>[
      for (final e in byCo.entries) (data.company(e.key)?.name ?? '?', e.value),
      for (final e in byCat.entries)
        (data.category(e.key)?.name ?? context.t('uncategorized'), e.value),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    if (entries.isEmpty) return const SizedBox.shrink();
    final total = entries.fold(0, (s, e) => s + e.$2);
    // Collapse the tail into one slice to keep the pie readable.
    final shown = entries.take(7).toList();
    if (entries.length > 7) {
      shown.add((S.of(context).isAr ? 'أخرى' : 'Other',
          entries.skip(7).fold(0, (s, e) => s + e.$2)));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _section(context, context.t('byCompany')),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            SizedBox(
              height: 180,
              child: PieChart(PieChartData(
                sectionsSpace: 2,
                centerSpaceRadius: 40,
                sections: [
                  for (var i = 0; i < shown.length; i++)
                    PieChartSectionData(
                      value: shown[i].$2.toDouble(),
                      color: _palette[i % _palette.length],
                      radius: 50,
                      title: '${(shown[i].$2 * 100 / total).round()}%',
                      titleStyle: const TextStyle(
                          color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                ],
              )),
            ),
            const SizedBox(height: 12),
            for (var i = 0; i < shown.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(children: [
                  Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                          color: _palette[i % _palette.length],
                          borderRadius: BorderRadius.circular(3))),
                  const SizedBox(width: 8),
                  Expanded(child: Text(shown[i].$1, overflow: TextOverflow.ellipsis)),
                  Text(money(context, shown[i].$2)),
                ]),
              ),
          ]),
        ),
      ),
    ]);
  }
}

class MonthlyBars extends StatelessWidget {
  final HouseData data;
  const MonthlyBars({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final m = monthlySpend(data.txns);
    if (m.isEmpty) return const SizedBox.shrink();
    final entries = m.entries.toList();
    final last = entries.length > 12 ? entries.sublist(entries.length - 12) : entries;
    final maxV = last.map((e) => e.value).reduce((a, b) => a > b ? a : b);
    final lang = S.of(context).lang;
    final color = Theme.of(context).colorScheme.primary;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _section(context, context.t('monthly')),
      Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 20, 16, 8),
          child: SizedBox(
            height: 200,
            child: BarChart(BarChartData(
              maxY: maxV / 1000 * 1.15,
              gridData: const FlGridData(drawVerticalLine: false),
              borderData: FlBorderData(show: false),
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  getTooltipItem: (g, _, rod, _) => BarTooltipItem(
                      formatFilsPlain(last[g.x].value),
                      const TextStyle(color: Colors.white)),
                ),
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 44,
                    getTitlesWidget: (v, meta) => Text(
                        NumberFormat.compact(locale: lang).format(v),
                        style: const TextStyle(fontSize: 10)),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    getTitlesWidget: (v, meta) {
                      final i = v.toInt();
                      if (i < 0 || i >= last.length) return const SizedBox();
                      return Text(DateFormat('MMM', lang).format(last[i].key),
                          style: const TextStyle(fontSize: 10));
                    },
                  ),
                ),
              ),
              barGroups: [
                for (var i = 0; i < last.length; i++)
                  BarChartGroupData(x: i, barRods: [
                    BarChartRodData(
                        toY: last[i].value / 1000,
                        color: color,
                        width: 14,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(4))),
                  ]),
              ],
            )),
          ),
        ),
      ),
    ]);
  }
}
