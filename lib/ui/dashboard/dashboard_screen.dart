import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/money.dart';
import '../../data/providers.dart';
import '../../domain/ledger.dart';
import '../../l10n/strings.dart';
import '../common.dart';
import '../contracts/contract_detail.dart';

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

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(houseDataProvider);
    final stats = ref.watch(dashboardProvider);
    if (data == null || stats == null) return const Loading();
    final scheme = Theme.of(context).colorScheme;
    final empty = data.accounts.isEmpty && data.contracts.isEmpty && data.txns.isEmpty;
    final short = stats.shortfallFils < 0;
    final up = upcoming(data.contracts, data.txns, DateTime.now());

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        if (empty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(children: [
                Icon(Icons.lightbulb_outline, color: scheme.primary),
                const SizedBox(width: 12),
                Expanded(
                    child: Text(context.t('onboarding'), key: const Key('onboarding'))),
              ]),
            ),
          ),
        // Headline card
        Card(
          color: scheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              _line(context, context.t('cash'), stats.cashFils),
              _line(context, context.t('owed'), stats.owedFils),
              const Divider(),
              Row(children: [
                Expanded(
                  child: Text(context.t(short ? 'shortfall' : 'surplus'),
                      key: const Key('balanceLabel'),
                      style: Theme.of(context).textTheme.titleMedium),
                ),
                Text(money(context, stats.shortfallFils.abs()),
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: short ? scheme.error : Colors.green.shade700)),
              ]),
            ]),
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _line(context, context.t('paidSoFar'), stats.paidSoFarFils),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                    value: stats.completionPct, minHeight: 12),
              ),
              const SizedBox(height: 6),
              Text(
                  '${(stats.completionPct * 100).toStringAsFixed(0)}% ${context.t('progress')}',
                  textAlign: TextAlign.center),
            ]),
          ),
        ),
        // Upcoming
        _section(context, context.t('upcoming')),
        if (up.isEmpty)
          Padding(
              padding: const EdgeInsets.all(8),
              child: Text(context.t('nothingUpcoming'))),
        for (final u in up.take(6))
          Card(
            child: ListTile(
              dense: true,
              leading: Icon(u.overdue ? Icons.warning_amber : Icons.event_outlined,
                  color: u.overdue ? scheme.error : null),
              title: Text(
                  '${data.company(u.contract.companyId)?.name ?? ''} — ${u.installment.label}'),
              subtitle: Text([
                if (u.installment.dueDate != null) fmtDate(context, u.installment.dueDate!),
                if (u.overdue) context.t('overdue'),
              ].join(' · '),
                  style: u.overdue ? TextStyle(color: scheme.error) : null),
              trailing: Text(money(context, u.remainingFils),
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => ContractDetail(contractId: u.contract.id))),
            ),
          ),
        // Pie
        _SpendPie(data: data),
        // Monthly bars
        _MonthlyBars(data: data),
        // Account balances
        _section(context, context.t('accountBalances')),
        for (final a in data.accounts.where((a) => !a.archived))
          ListTile(
            dense: true,
            leading: const Icon(Icons.account_balance_outlined),
            title: Text(a.name),
            trailing: Text(money(context, accountBalance(a, data.txns))),
          ),
      ],
    );
  }

  Widget _line(BuildContext context, String label, int fils) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(child: Text(label)),
          Text(money(context, fils),
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
        ]),
      );
}

Widget _section(BuildContext context, String title) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
      child: Text(title, style: Theme.of(context).textTheme.titleMedium),
    );

class _SpendPie extends StatelessWidget {
  final HouseData data;
  const _SpendPie({required this.data});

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

class _MonthlyBars extends StatelessWidget {
  final HouseData data;
  const _MonthlyBars({required this.data});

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
