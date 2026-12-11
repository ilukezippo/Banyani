import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../domain/ledger.dart';
import '../../domain/models.dart';
import '../../l10n/strings.dart';
import '../common.dart';
import '../../services/update_check.dart';
import '../company/company_editor.dart';
import '../company/company_screen.dart';
import '../dashboard/dashboard_screen.dart';
import '../txns/txn_form.dart';
import '../txns/txns_screen.dart';

/// Home = the user's spreadsheet: three totals, then one card per company.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(houseDataProvider);
    final stats = ref.watch(dashboardProvider);
    final canWrite = ref.watch(canWriteProvider);
    if (data == null || stats == null) return const Loading();
    final scheme = Theme.of(context).colorScheme;
    final short = stats.shortfallFils < 0;
    final empty = data.accounts.isEmpty && data.companies.isEmpty;
    final up = upcoming(data.contracts, data.txns, DateTime.now());

    Widget line(String label, int fils, Key valueKey,
            {Key? labelKey, Color? color, bool big = false}) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            Expanded(
                child: Text(label,
                    key: labelKey,
                    style: big
                        ? Theme.of(context).textTheme.titleMedium
                        : Theme.of(context).textTheme.bodyLarge)),
            Text(money(context, fils),
                key: valueKey,
                style: (big
                        ? Theme.of(context).textTheme.headlineSmall
                        : Theme.of(context).textTheme.titleMedium)
                    ?.copyWith(fontWeight: FontWeight.bold, color: color)),
          ]),
        );

    final update = ref.watch(updateProvider).value;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        if (update != null)
          Card(
            key: const Key('updateBanner'),
            color: scheme.secondaryContainer,
            child: ListTile(
              leading: const Icon(Icons.system_update_outlined),
              title: Text(S.of(context).t('updateAvailable').replaceAll('{v}', update.version)),
              trailing: FilledButton(
                onPressed: () => openLink(update.downloadUrl),
                child: Text(context.t('updateNow')),
              ),
            ),
          ),
        Card(
          color: scheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: Column(children: [
              line(context.t('unpaid'), stats.owedFils, const Key('unpaidValue')),
              line(context.t('myMoney'), stats.cashFils, const Key('cashValue')),
              const Divider(),
              line(context.t(short ? 'shortBy' : 'leftOver'), stats.shortfallFils.abs(),
                  const Key('balanceValue'),
                  labelKey: const Key('balanceLabel'),
                  big: true,
                  color: short ? scheme.error : Colors.green.shade700),
            ]),
          ),
        ),
        for (final inv in ref.watch(myInvitesProvider).value ?? const <Invite>[])
          Card(
            key: const Key('inviteBanner'),
            color: scheme.tertiaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(S.of(context).t('inviteBanner').replaceAll('{h}', inv.houseName),
                    style: Theme.of(context).textTheme.titleSmall),
                Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                  TextButton(
                      onPressed: () => guarded(
                          context, () => ref.read(inviteRepoProvider)!.decline(inv)),
                      child: Text(context.t('decline'))),
                  FilledButton(
                      onPressed: () async {
                        if (await guarded(
                            context, () => ref.read(inviteRepoProvider)!.accept(inv))) {
                          ref.read(selectedHouseIdProvider.notifier).select(inv.houseId);
                        }
                      },
                      child: Text(context.t('accept'))),
                ]),
              ]),
            ),
          ),
        if (empty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(children: [
                Icon(Icons.lightbulb_outline, color: scheme.primary),
                const SizedBox(width: 12),
                Expanded(child: Text(context.t('onboarding'), key: const Key('onboarding'))),
              ]),
            ),
          ),
        const SizedBox(height: 8),
        for (final co in data.companies) _CompanyCard(company: co, data: data),
        if (canWrite) ...[
          const SizedBox(height: 8),
          FilledButton.icon(
            key: const Key('addCompany'),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            icon: const Icon(Icons.add_business_outlined),
            label: Text(context.t('newCompany')),
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const CompanyEditor())),
          ),
          TextButton.icon(
            icon: const Icon(Icons.shopping_bag_outlined),
            label: Text(context.t('otherExpense')),
            onPressed: () => openTxnForm(context, type: TxnType.payment, expense: true),
          ),
        ],
        const SizedBox(height: 8),
        ExpansionTile(
          key: const Key('moreDetails'),
          title: Text(context.t('moreDetails')),
          tilePadding: EdgeInsets.zero,
          children: [
            Card(
              child: ListTile(
                leading: const Icon(Icons.receipt_long_outlined),
                title: Text(context.t('allTxns')),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (c) => Scaffold(
                        appBar: AppBar(title: Text(c.t('allTxns'))),
                        body: const TxnsScreen()))),
              ),
            ),
            Card(
              child: ListTile(
                leading: const Icon(Icons.pie_chart_outline),
                title: Text(context.t('paidSoFar')),
                trailing: Text(money(context, stats.paidSoFarFils)),
              ),
            ),
            if (up.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 12, 4, 4),
                child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(context.t('upcoming'),
                        style: Theme.of(context).textTheme.titleMedium)),
              ),
            for (final u in up.take(6))
              ListTile(
                dense: true,
                leading: Icon(u.overdue ? Icons.warning_amber : Icons.event_outlined,
                    color: u.overdue ? scheme.error : null),
                title: Text(
                    '${data.company(u.contract.companyId)?.name ?? ''} — ${u.installment.label}'),
                trailing: Text(money(context, u.remainingFils)),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => CompanyScreen(companyId: u.contract.companyId))),
              ),
            SpendPie(data: data),
            MonthlyBars(data: data),
          ],
        ),
      ],
    );
  }
}

class _CompanyCard extends StatelessWidget {
  final Company company;
  final HouseData data;
  const _CompanyCard({required this.company, required this.data});

  @override
  Widget build(BuildContext context) {
    final contracts = data.contracts.where((c) => c.companyId == company.id).toList();
    final t = CompanyTotals.of(contracts, data.txns);
    final cancelled = contracts.isNotEmpty &&
        contracts.every((c) => c.status == ContractStatus.cancelled);
    return Card(
      key: Key('companyCard_${company.id}'),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => CompanyScreen(companyId: company.id))),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(
                  child: Text(company.name,
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold))),
              Text(money(context, t.total)),
            ]),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: t.total == 0 ? 0 : (t.paid / t.total).clamp(0.0, 1.0),
              minHeight: 8,
              borderRadius: BorderRadius.circular(4),
            ),
            const SizedBox(height: 6),
            Text(
              cancelled
                  ? context.t('cancelled')
                  : '${context.t('paid')} ${money(context, t.paid)}  ·  '
                      '${context.t('unpaid')} ${money(context, t.remaining)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ]),
        ),
      ),
    );
  }
}
