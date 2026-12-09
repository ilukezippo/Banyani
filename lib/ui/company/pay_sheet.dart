import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/money.dart';
import '../../data/house_repo.dart';
import '../../data/providers.dart';
import '../../domain/ledger.dart';
import '../../domain/models.dart';
import '../../l10n/strings.dart';
import '../common.dart';

/// The single place a contract payment is entered: how much, from which
/// account, when. Prefills with what is still due.
Future<void> showPaySheet(BuildContext context,
    {required Contract contract,
    Installment? installment,
    required int dueFils,
    Txn? existing}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _PaySheet(
        contract: contract, installment: installment, dueFils: dueFils, existing: existing),
  );
}

/// Opens [txn] (a contract payment) in the same simple sheet used to pay it.
/// What is "due" excludes the payment's own amount.
Future<void> editPayment(BuildContext context, Txn txn, HouseData data) {
  final contract = data.contract(txn.contractId)!;
  final inst =
      contract.installments.where((i) => i.id == txn.installmentId).firstOrNull;
  final others = data.txns.where((t) => t.id != txn.id).toList();
  final due = inst != null
      ? inst.amountFils - installmentPaid(inst.id, others)
      : contractRemaining(contract, others);
  return showPaySheet(context,
      contract: contract, installment: inst, dueFils: due, existing: txn);
}

class _PaySheet extends ConsumerStatefulWidget {
  final Contract contract;
  final Installment? installment;
  final int dueFils;
  final Txn? existing;
  const _PaySheet(
      {required this.contract, this.installment, required this.dueFils, this.existing});
  @override
  ConsumerState<_PaySheet> createState() => _PaySheetState();
}

class _PaySheetState extends ConsumerState<_PaySheet> {
  final _form = GlobalKey<FormState>();
  late final _amount = TextEditingController(
      text: widget.existing != null
          ? filsToInput(widget.existing!.amountFils)
          : widget.dueFils > 0
              ? filsToInput(widget.dueFils)
              : '');
  late final _note = TextEditingController(text: widget.existing?.note ?? '');
  late final _id = widget.existing?.id ?? newId();
  late DateTime _date = widget.existing?.date ?? DateTime.now();
  late String? _account = widget.existing?.accountId;
  bool _saving = false;

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    final amount = parseFils(_amount.text);
    if (widget.dueFils > 0 && amount > widget.dueFils) {
      final s = S.of(context);
      final ok = await confirm(
          context,
          s
              .t('overDue')
              .replaceAll('{a}', money(context, amount))
              .replaceAll('{d}', money(context, widget.dueFils)),
          okLabel: s.t('continue'),
          danger: false);
      if (!ok || !mounted) return;
    }
    setState(() => _saving = true);
    final txn = Txn(
      id: _id,
      type: TxnType.payment,
      amountFils: amount,
      date: _date,
      accountId: _account!,
      contractId: widget.contract.id,
      installmentId: widget.installment?.id,
      note: _note.text.trim().isEmpty ? null : _note.text.trim(),
      createdBy: widget.existing?.createdBy,
      createdAt: widget.existing?.createdAt,
    );
    final ok = await guarded(context, () => ref.read(houseRepoProvider)!.saveTxn(txn));
    if (!mounted) return;
    ref.read(prefsProvider).setString('lastAccount', _account!);
    if (ok) Navigator.pop(context);
    setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(houseDataProvider);
    final accounts = (data?.accounts ?? const <BankAccount>[]).where((a) => !a.archived).toList();
    final last = ref.read(prefsProvider).getString('lastAccount');
    _account ??= accounts.any((a) => a.id == last)
        ? last
        : accounts.isEmpty
            ? null
            : accounts.first.id;
    final title = widget.installment?.label ?? context.t('payOutsideSchedule');

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: accounts.isEmpty
          ? Padding(
              padding: const EdgeInsets.all(24),
              child: Text(context.t('addAccountFirst'),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium),
            )
          : Form(
              key: _form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(children: [
                    Expanded(
                        child: Text(title, style: Theme.of(context).textTheme.titleLarge)),
                    if (widget.existing != null)
                      IconButton(
                        key: const Key('payDelete'),
                        tooltip: context.t('delete'),
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
                          if (!await confirm(context, context.t('deleteConfirm'))) return;
                          if (!context.mounted) return;
                          final ok = await guarded(context,
                              () => ref.read(houseRepoProvider)!.deleteTxn(widget.existing!.id));
                          if (ok && context.mounted) Navigator.pop(context);
                        },
                      ),
                  ]),
                  const SizedBox(height: 16),
                  TextFormField(
                    key: const Key('payAmount'),
                    controller: _amount,
                    autofocus: true,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    style: Theme.of(context).textTheme.headlineSmall,
                    decoration: InputDecoration(
                        labelText: context.t('howMuchPaid'),
                        suffixText: S.of(context).isAr ? 'د.ك' : 'KWD'),
                    validator: (v) {
                      try {
                        return parseFils(v ?? '') > 0 ? null : context.t('invalidAmount');
                      } on FormatException {
                        return context.t('invalidAmount');
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    key: const Key('payAccount'),
                    isExpanded: true,
                    value: _account,
                    decoration: InputDecoration(labelText: context.t('fromWhichAccount')),
                    items: [
                      for (final a in accounts)
                        DropdownMenuItem(
                            value: a.id,
                            child: Text(
                                '${a.name} · ${money(context, accountBalance(a, data!.txns))}',
                                overflow: TextOverflow.ellipsis)),
                    ],
                    onChanged: (v) => setState(() => _account = v),
                  ),
                  const SizedBox(height: 12),
                  DateField(
                      value: _date,
                      label: context.t('date'),
                      onChanged: (d) => setState(() => _date = d ?? _date)),
                  const SizedBox(height: 12),
                  TextFormField(
                      controller: _note,
                      decoration: InputDecoration(
                          labelText: '${context.t('note')} (${context.t('optional')})')),
                  const SizedBox(height: 16),
                  FilledButton(
                    key: const Key('paySave'),
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                    onPressed: _saving ? null : _save,
                    child: Text(context.t('save')),
                  ),
                ],
              ),
            ),
    );
  }
}
