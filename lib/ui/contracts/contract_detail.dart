import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/money.dart';
import '../../data/house_repo.dart';
import '../../data/providers.dart';
import '../../domain/ledger.dart';
import '../../domain/models.dart';
import '../../l10n/strings.dart';
import '../common.dart';
import '../txns/txn_form.dart';
import '../txns/txns_screen.dart';
import 'contracts_screen.dart';

class ContractDetail extends ConsumerWidget {
  final String contractId;
  const ContractDetail({super.key, required this.contractId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(houseDataProvider);
    final canWrite = ref.watch(canWriteProvider);
    final c = data?.contract(contractId);
    if (data == null || c == null) return const Scaffold(body: Loading());
    final repo = ref.read(houseRepoProvider);
    final paid = contractPaid(c, data.txns);
    final rem = contractRemaining(c, data.txns);
    final over = contractOverpaid(c, data.txns);
    final gap = scheduleGap(c);
    final payments = data.txns
        .where((t) => t.type == TxnType.payment && t.contractId == c.id)
        .toList();
    final extras = payments.where((t) => t.installmentId == null).toList();
    final s = S.of(context);
    final warnStyle = TextStyle(color: Theme.of(context).colorScheme.error);

    Future<void> setStatus(ContractStatus st) => repo!.saveContract(c.copyWith(status: st));

    return Scaffold(
      appBar: AppBar(
        title: Text(c.title),
        actions: [
          if (canWrite)
            PopupMenuButton<String>(
              key: const Key('contractMenu'),
              onSelected: (v) async {
                switch (v) {
                  case 'edit':
                    Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => ContractForm(existing: c)));
                  case 'complete':
                    await setStatus(ContractStatus.completed);
                  case 'reactivate':
                    await setStatus(ContractStatus.active);
                  case 'cancel':
                    if (await confirm(context, context.t('cancelConfirm'),
                        okLabel: context.t('cancelContract'))) {
                      await setStatus(ContractStatus.cancelled);
                    }
                  case 'delete':
                    if (!await confirm(context, context.t('deleteConfirm'))) return;
                    if (!context.mounted) return;
                    if (await guarded(context, () => repo!.deleteContract(c.id),
                            errors: {'contract-has-payments': 'contractHasPayments'}) &&
                        context.mounted) {
                      Navigator.pop(context);
                    }
                }
              },
              itemBuilder: (m) => [
                PopupMenuItem(value: 'edit', child: Text(m.t('edit'))),
                if (c.status == ContractStatus.active)
                  PopupMenuItem(value: 'complete', child: Text(m.t('markCompleted'))),
                if (c.status != ContractStatus.active)
                  PopupMenuItem(value: 'reactivate', child: Text(m.t('reactivate'))),
                if (c.status != ContractStatus.cancelled)
                  PopupMenuItem(value: 'cancel', child: Text(m.t('cancelContract'))),
                PopupMenuItem(value: 'delete', child: Text(m.t('delete'))),
              ],
            ),
        ],
      ),
      floatingActionButton: canWrite && c.status != ContractStatus.cancelled
          ? FloatingActionButton.extended(
              icon: const Icon(Icons.payments_outlined),
              label: Text(context.t('payNow')),
              onPressed: () => openTxnForm(context, contractId: c.id),
            )
          : null,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                      child: Text(data.company(c.companyId)?.name ?? '',
                          style: Theme.of(context).textTheme.titleMedium)),
                  Chip(
                    label: Text(statusLabel(context, c.status)),
                    side: BorderSide(color: statusColor(context, c.status)),
                  ),
                ]),
                const SizedBox(height: 8),
                _kv(context, context.t('value'), money(context, c.valueFils)),
                _kv(context, context.t('paid'), money(context, paid)),
                _kv(context, context.t('remaining'), money(context, rem)),
                if (over > 0)
                  _kv(context, context.t('overpaid'), money(context, over),
                      style: warnStyle),
                if (c.status == ContractStatus.completed && rem > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                        s.t('stillOwedWarning').replaceAll('{r}', money(context, rem)),
                        style: warnStyle),
                  ),
                if (c.notes != null && c.notes!.isNotEmpty)
                  Padding(
                      padding: const EdgeInsets.only(top: 6), child: Text(c.notes!)),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
                child: Text(context.t('installments'),
                    style: Theme.of(context).textTheme.titleMedium)),
            if (canWrite)
              IconButton(
                key: const Key('addInstallment'),
                icon: const Icon(Icons.add_circle_outline),
                onPressed: () => _editInstallment(context, ref, c, null),
              ),
          ]),
          if (gap != 0 && c.installments.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                  s.t('gapWarning').replaceAll('{g}', money(context, gap)),
                  key: const Key('gapWarning'),
                  style: warnStyle),
            ),
          ReorderableListView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: canWrite,
            onReorder: (from, to) {
              final l = [...c.installments];
              if (to > from) to--;
              l.insert(to, l.removeAt(from));
              repo!.saveContract(c.copyWith(installments: l));
            },
            children: [
              for (final i in c.installments)
                _InstallmentTile(
                  key: ValueKey(i.id),
                  contract: c,
                  inst: i,
                  paid: installmentPaid(i.id, data.txns),
                  canWrite: canWrite,
                  onEdit: () => _editInstallment(context, ref, c, i),
                ),
            ],
          ),
          if (payments.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(context.t('txns'), style: Theme.of(context).textTheme.titleMedium),
            for (final t in payments) TxnTile(txn: t, data: data),
          ],
          if (extras.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                  '${context.t('extraPayments')}: ${money(context, extras.fold(0, (s, t) => s + t.amountFils))}',
                  style: Theme.of(context).textTheme.bodySmall),
            ),
        ],
      ),
    );
  }

  Widget _kv(BuildContext context, String k, String v, {TextStyle? style}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(children: [
          Expanded(child: Text(k)),
          Text(v, style: (style ?? const TextStyle()).copyWith(fontWeight: FontWeight.w600)),
        ]),
      );

  Future<void> _editInstallment(
      BuildContext context, WidgetRef ref, Contract c, Installment? existing) async {
    final result = await Navigator.of(context).push<Object>(MaterialPageRoute(
        builder: (_) => InstallmentForm(existing: existing)));
    if (result == null) return;
    final repo = ref.read(houseRepoProvider)!;
    final list = [...c.installments];
    if (result == InstallmentForm.deleted) {
      list.removeWhere((i) => i.id == existing!.id);
    } else if (result is Installment) {
      final idx = list.indexWhere((i) => i.id == result.id);
      idx >= 0 ? list[idx] = result : list.add(result);
    }
    await repo.saveContract(c.copyWith(installments: list));
  }
}

class _InstallmentTile extends StatelessWidget {
  final Contract contract;
  final Installment inst;
  final int paid;
  final bool canWrite;
  final VoidCallback onEdit;
  const _InstallmentTile(
      {super.key,
      required this.contract,
      required this.inst,
      required this.paid,
      required this.canWrite,
      required this.onEdit});

  @override
  Widget build(BuildContext context) {
    final rem = inst.amountFils - paid;
    final done = rem <= 0;
    final pct = inst.amountFils == 0 ? 1.0 : (paid / inst.amountFils).clamp(0.0, 1.0);
    final overdue = !done &&
        inst.dueDate != null &&
        inst.dueDate!.isBefore(DateTime.now()) &&
        contract.status != ContractStatus.cancelled;
    final s = S.of(context);
    final meta = [
      if (inst.dueDate != null) fmtDate(context, inst.dueDate!),
      if (inst.stage != null && inst.stage!.isNotEmpty) inst.stage!,
      if (overdue) context.t('overdue'),
    ].join(' · ');
    return Card(
      child: ListTile(
        onTap: canWrite ? onEdit : null,
        leading: Icon(done ? Icons.check_circle : Icons.radio_button_unchecked,
            color: done
                ? Colors.green.shade700
                : overdue
                    ? Theme.of(context).colorScheme.error
                    : null),
        title: Row(children: [
          Expanded(child: Text(inst.label)),
          Text(money(context, inst.amountFils),
              style: const TextStyle(fontWeight: FontWeight.w600)),
        ]),
        subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (meta.isNotEmpty)
            Text(meta,
                style: overdue
                    ? TextStyle(color: Theme.of(context).colorScheme.error)
                    : null),
          const SizedBox(height: 4),
          LinearProgressIndicator(value: pct, borderRadius: BorderRadius.circular(3)),
          const SizedBox(height: 2),
          Text(
              s
                  .t('paidOf')
                  .replaceAll('{p}', money(context, paid))
                  .replaceAll('{t}', money(context, inst.amountFils))
                  .replaceAll('{r}', money(context, rem < 0 ? 0 : rem)),
              key: Key('instProgress_${inst.id}')),
          if (canWrite && !done && contract.status != ContractStatus.cancelled)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                icon: const Icon(Icons.payments_outlined, size: 18),
                label: Text(context.t('payNow')),
                onPressed: () => openTxnForm(context,
                    contractId: contract.id, installmentId: inst.id),
              ),
            ),
        ]),
      ),
    );
  }
}

class InstallmentForm extends StatefulWidget {
  static const deleted = 'deleted';
  final Installment? existing;
  const InstallmentForm({super.key, this.existing});
  @override
  State<InstallmentForm> createState() => _InstallmentFormState();
}

class _InstallmentFormState extends State<InstallmentForm> {
  final _form = GlobalKey<FormState>();
  late final _label = TextEditingController(text: widget.existing?.label);
  late final _amount = TextEditingController(
      text: widget.existing == null ? '' : filsToInput(widget.existing!.amountFils));
  late final _stage = TextEditingController(text: widget.existing?.stage);
  late DateTime? _due = widget.existing?.dueDate;

  @override
  Widget build(BuildContext context) => FormPage(
        title: context.t(widget.existing == null ? 'newInstallment' : 'edit'),
        formKey: _form,
        actions: [
          if (widget.existing != null)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                if (await confirm(context, context.t('deleteConfirm')) &&
                    context.mounted) {
                  Navigator.pop(context, InstallmentForm.deleted);
                }
              },
            ),
        ],
        onSave: () async {
          Navigator.pop(
              context,
              Installment(
                id: widget.existing?.id ?? newId(),
                label: _label.text.trim(),
                amountFils: parseFils(_amount.text),
                dueDate: _due,
                stage: _stage.text.trim().isEmpty ? null : _stage.text.trim(),
              ));
        },
        children: [
          TextFormField(
            key: const Key('instLabel'),
            controller: _label,
            decoration: InputDecoration(labelText: context.t('label')),
            validator: (v) => v!.trim().isEmpty ? context.t('required') : null,
          ),
          AmountField(controller: _amount, label: context.t('amount')),
          DateField(
              value: _due,
              label: context.t('dueDate'),
              clearable: true,
              onChanged: (d) => setState(() => _due = d)),
          TextFormField(
              controller: _stage,
              decoration: InputDecoration(
                  labelText: '${context.t('stage')} (${context.t('optional')})')),
        ],
      );
}
