import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../domain/ledger.dart';
import '../../domain/models.dart';
import '../../l10n/strings.dart';
import '../common.dart';
import '../txns/txns_screen.dart';
import 'company_editor.dart';
import 'pay_sheet.dart';

/// Company totals across its (normally single) contract.
class CompanyTotals {
  final int total, paid, remaining, overpaid;
  const CompanyTotals(this.total, this.paid, this.remaining, this.overpaid);
  factory CompanyTotals.of(List<Contract> contracts, List<Txn> txns) {
    var t = 0, p = 0, r = 0, o = 0;
    for (final c in contracts) {
      if (c.status != ContractStatus.cancelled) t += c.valueFils;
      p += contractPaid(c, txns);
      r += contractRemaining(c, txns);
      o += contractOverpaid(c, txns);
    }
    return CompanyTotals(t, p, r, o);
  }
}

class CompanyScreen extends ConsumerWidget {
  final String companyId;
  const CompanyScreen({super.key, required this.companyId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(houseDataProvider);
    final canWrite = ref.watch(canWriteProvider);
    final co = data?.company(companyId);
    if (data == null || co == null) return const Scaffold(body: Loading());
    final contracts = data.contracts.where((c) => c.companyId == co.id).toList();
    final totals = CompanyTotals.of(contracts, data.txns);
    final contractIds = contracts.map((c) => c.id).toSet();
    final payments = data.txns
        .where((t) => t.type == TxnType.payment && contractIds.contains(t.contractId))
        .toList();
    final scheme = Theme.of(context).colorScheme;
    final repo = ref.read(houseRepoProvider);
    final cancelled = contracts.isNotEmpty &&
        contracts.every((c) => c.status == ContractStatus.cancelled);

    return Scaffold(
      appBar: AppBar(
        title: Text(co.name),
        actions: [
          if (canWrite) ...[
            IconButton(
              key: const Key('editCompany'),
              tooltip: context.t('edit'),
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => CompanyEditor(companyId: co.id))),
            ),
            PopupMenuButton<String>(
              onSelected: (v) async {
                switch (v) {
                  case 'cancel':
                    if (await confirm(context, context.t('cancelConfirm'),
                            okLabel: context.t('cancelContract')) &&
                        context.mounted) {
                      await guarded(context, () async {
                        for (final c in contracts) {
                          await repo!.saveContract(c.copyWith(status: ContractStatus.cancelled));
                        }
                      });
                    }
                  case 'reactivate':
                    await guarded(context, () async {
                      for (final c in contracts) {
                        await repo!.saveContract(c.copyWith(status: ContractStatus.active));
                      }
                    });
                  case 'delete':
                    if (!await confirm(context, context.t('deleteConfirm'))) return;
                    if (!context.mounted) return;
                    final ok = await guarded(context, () async {
                      for (final c in contracts) {
                        await repo!.deleteContract(c.id);
                      }
                      await repo!.deleteCompany(co.id);
                    }, errors: {'contract-has-payments': 'contractHasPayments'});
                    if (ok && context.mounted) Navigator.pop(context);
                }
              },
              itemBuilder: (m) => [
                if (contracts.isNotEmpty && !cancelled)
                  PopupMenuItem(value: 'cancel', child: Text(m.t('cancelContract'))),
                if (cancelled)
                  PopupMenuItem(value: 'reactivate', child: Text(m.t('reactivate'))),
                PopupMenuItem(value: 'delete', child: Text(m.t('delete'))),
              ],
            ),
          ],
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Card(
            color: scheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _kv(context, context.t('totalAmount'), money(context, totals.total), big: true),
                _kv(context, context.t('paid'), money(context, totals.paid)),
                _kv(context, context.t('unpaid'), money(context, totals.remaining)),
                if (totals.overpaid > 0)
                  _kv(context, context.t('overpaid'), money(context, totals.overpaid),
                      color: scheme.error),
                if (cancelled)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(context.t('cancelled'),
                        style: TextStyle(color: scheme.error, fontWeight: FontWeight.bold)),
                  ),
                if (totals.total > 0) ...[
                  const SizedBox(height: 10),
                  LinearProgressIndicator(
                    key: const Key('companyProgress'),
                    backgroundColor: scheme.surface.withValues(alpha: 0.7),
                    value: (totals.paid / totals.total).clamp(0.0, 1.0),
                    minHeight: 10,
                    borderRadius: BorderRadius.circular(5),
                  ),
                ],
              ]),
            ),
          ),
          if (contracts.isEmpty && canWrite)
            Padding(
              padding: const EdgeInsets.all(16),
              child: FilledButton.icon(
                icon: const Icon(Icons.edit_outlined),
                label: Text(context.t('totalAmount')),
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => CompanyEditor(companyId: co.id))),
              ),
            ),
          for (final c in contracts) ...[
            if (contracts.length > 1)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(c.title, style: Theme.of(context).textTheme.titleMedium),
              ),
            const SizedBox(height: 8),
            for (final i in c.installments)
              _InstallmentRow(
                cancelled: c.status == ContractStatus.cancelled,
                contract: c,
                inst: i,
                paid: installmentPaid(i.id, data.txns),
                canPay: canWrite && c.status != ContractStatus.cancelled,
              ),
            if (canWrite && c.status != ContractStatus.cancelled && contractRemaining(c, data.txns) > 0)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  key: Key('payExtra_${c.id}'),
                  icon: const Icon(Icons.add),
                  label: Text(context.t('payOutsideSchedule')),
                  onPressed: () => showPaySheet(context,
                      contract: c, dueFils: contractRemaining(c, data.txns)),
                ),
              ),
          ],
          if (payments.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(context.t('payments'), style: Theme.of(context).textTheme.titleMedium),
            for (final t in payments) TxnTile(txn: t, data: data),
          ],
        ],
      ),
    );
  }

  Widget _kv(BuildContext context, String k, String v, {bool big = false, Color? color}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(child: Text(k)),
          Text(v,
              style: (big
                      ? Theme.of(context).textTheme.titleLarge
                      : Theme.of(context).textTheme.titleMedium)
                  ?.copyWith(fontWeight: FontWeight.w600, color: color)),
        ]),
      );
}

class _InstallmentRow extends StatelessWidget {
  final Contract contract;
  final Installment inst;
  final int paid;
  final bool canPay;
  final bool cancelled;
  const _InstallmentRow(
      {required this.cancelled,
      required this.contract, required this.inst, required this.paid, required this.canPay});

  @override
  Widget build(BuildContext context) {
    final rem = inst.amountFils - paid;
    final done = rem <= 0;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Row(children: [
          Icon(done ? Icons.check_circle : Icons.radio_button_unchecked,
              color: done ? Colors.green.shade700 : scheme.outline),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(inst.label, style: const TextStyle(fontWeight: FontWeight.w600)),
              Text(money(context, inst.amountFils)),
              if (inst.dueDate != null)
                Text('${context.t('dueDate')}: ${fmtDate(context, inst.dueDate!)}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: !done && inst.dueDate!.isBefore(DateTime.now())
                            ? scheme.error
                            : null)),
              if (paid > 0 && !done && cancelled)
                Text('${context.t('paid')} ${money(context, paid)}',
                    style: Theme.of(context).textTheme.bodySmall),
              if (paid > 0 && !done && !cancelled)
                Text(
                  S.of(context)
                      .t('paidOf')
                      .replaceAll('{p}', money(context, paid))
                      .replaceAll('{t}', money(context, inst.amountFils))
                      .replaceAll('{r}', money(context, rem)),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
            ]),
          ),
          if (done)
            Text(context.t('paidDone'), style: TextStyle(color: Colors.green.shade700))
          else if (canPay)
            FilledButton(
              key: Key('pay_${inst.id}'),
              onPressed: () => showPaySheet(context,
                  contract: contract, installment: inst, dueFils: rem),
              child: Text(context.t('paidBtn')),
            ),
        ]),
      ),
    );
  }
}
