import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/money.dart';
import '../../data/house_repo.dart';
import '../../data/providers.dart';
import '../../domain/ledger.dart';
import '../../domain/models.dart';
import '../../l10n/strings.dart';
import '../common.dart';

Future<void> openTxnForm(BuildContext context,
    {Txn? existing,
    TxnType? type,
    String? accountId,
    String? contractId,
    String? installmentId,
    bool expense = false}) {
  return Navigator.of(context).push(MaterialPageRoute(
    builder: (_) => TxnForm(
      existing: existing,
      initialType: type,
      initialAccountId: accountId,
      initialContractId: contractId,
      initialInstallmentId: installmentId,
      expense: expense,
    ),
  ));
}

String txnTypeLabel(BuildContext c, TxnType t) => c.t(t.name);

class TxnForm extends ConsumerStatefulWidget {
  final Txn? existing;
  final TxnType? initialType;
  final String? initialAccountId;
  final String? initialContractId;
  final String? initialInstallmentId;
  final bool expense;
  const TxnForm(
      {super.key,
      this.existing,
      this.initialType,
      this.initialAccountId,
      this.initialContractId,
      this.initialInstallmentId,
      this.expense = false});

  @override
  ConsumerState<TxnForm> createState() => _TxnFormState();
}

enum _PayTarget { contract, category }

class _TxnFormState extends ConsumerState<TxnForm> {
  final _form = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _note = TextEditingController();
  late TxnType _type;
  late DateTime _date;
  String? _account;
  String? _toAccount;
  _PayTarget _target = _PayTarget.contract;
  String? _contract;
  String? _installment; // null = extra payment
  String? _category;
  late final String _id;

  @override
  void initState() {
    super.initState();
    _id = widget.existing?.id ?? newId();
    final e = widget.existing;
    _type = e?.type ?? widget.initialType ?? TxnType.payment;
    _date = e?.date ?? DateTime.now();
    _account = e?.accountId ?? widget.initialAccountId;
    _toAccount = e?.toAccountId;
    _contract = e?.contractId ?? widget.initialContractId;
    _installment = e?.installmentId ?? widget.initialInstallmentId;
    // Drop a link to an installment that no longer exists (treat as extra).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = ref.read(houseDataProvider)?.contract(_contract);
      if (_installment != null &&
          c != null &&
          !c.installments.any((i) => i.id == _installment)) {
        setState(() => _installment = null);
      }
    });
    _category = e?.categoryId;
    if (widget.expense ||
        (e != null && e.type == TxnType.payment && e.contractId == null)) {
      _target = _PayTarget.category;
    }
    if (e != null) _amount.text = filsToInput(e.amountFils);
    _note.text = e?.note ?? '';
  }

  Future<void> _save() async {
    final repo = ref.read(houseRepoProvider)!;
    final amount = parseFils(_amount.text, allowNegative: _type == TxnType.adjustment);
    final isPay = _type == TxnType.payment;
    final toContract = isPay && _target == _PayTarget.contract;
    final txn = Txn(
      id: _id,
      type: _type,
      amountFils: amount,
      date: _date,
      accountId: _account!,
      toAccountId: _type == TxnType.transfer ? _toAccount : null,
      contractId: toContract ? _contract : null,
      installmentId: toContract ? _installment : null,
      categoryId: isPay && !toContract ? _category : null,
      note: _note.text.trim().isEmpty ? null : _note.text.trim(),
      createdBy: widget.existing?.createdBy,
      createdAt: widget.existing?.createdAt,
    );
    if (await guarded(context, () => repo.saveTxn(txn)) && mounted) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(houseDataProvider);
    if (data == null) return const Scaffold(body: Loading());
    final accounts =
        data.accounts.where((a) => !a.archived || a.id == _account || a.id == _toAccount).toList();
    final contracts = data.contracts
        .where((c) => c.status != ContractStatus.cancelled || c.id == _contract)
        .toList();
    final contract = data.contract(_contract);
    final s = S.of(context);

    return FormPage(
      title: context.t(widget.existing == null ? 'newTxn' : 'editTxn'),
      formKey: _form,
      onSave: _save,
      actions: [
        if (widget.existing != null)
          IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              if (!await confirm(context, context.t('deleteConfirm'))) return;
              await ref.read(houseRepoProvider)!.deleteTxn(widget.existing!.id);
              if (context.mounted) Navigator.pop(context);
            },
          ),
      ],
      children: [
        SegmentedButton<TxnType>(
          showSelectedIcon: false,
          segments: [
            for (final t in TxnType.values)
              ButtonSegment(value: t, label: Text(txnTypeLabel(context, t))),
          ],
          selected: {_type},
          onSelectionChanged: (v) => setState(() => _type = v.first),
        ),
        if (_type == TxnType.adjustment)
          Text(context.t('fixBalanceHint'),
              style: Theme.of(context).textTheme.bodySmall),
        AmountField(
            controller: _amount,
            label: context.t('amount'),
            allowNegative: _type == TxnType.adjustment),
        DateField(
            value: _date,
            label: context.t('date'),
            onChanged: (d) => setState(() => _date = d ?? _date)),
        DropdownButtonFormField<String>(
          isExpanded: true,
          key: const Key('accountField'),
          value: accounts.any((a) => a.id == _account) ? _account : null,
          decoration: InputDecoration(
              labelText: context.t(
                  _type == TxnType.transfer || _type == TxnType.payment
                      ? 'fromAccount'
                      : 'account')),
          items: [
            for (final a in accounts)
              DropdownMenuItem(
                  value: a.id,
                  child: Text(
                      '${a.name} · ${money(context, accountBalance(a, data.txns))}',
                      overflow: TextOverflow.ellipsis)),
          ],
          onChanged: (v) => setState(() => _account = v),
          validator: (v) => v == null ? context.t('required') : null,
        ),
        if (_type == TxnType.transfer)
          DropdownButtonFormField<String>(
            isExpanded: true,
            key: const Key('toAccountField'),
            value: accounts.any((a) => a.id == _toAccount) ? _toAccount : null,
            decoration: InputDecoration(labelText: context.t('toAccount')),
            items: [
              for (final a in accounts)
                DropdownMenuItem(value: a.id, child: Text(a.name)),
            ],
            onChanged: (v) => setState(() => _toAccount = v),
            validator: (v) => v == null
                ? context.t('required')
                : v == _account
                    ? context.t('sameAccount')
                    : null,
          ),
        if (_type == TxnType.payment) ...[
          SegmentedButton<_PayTarget>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(
                  value: _PayTarget.contract, label: Text(context.t('forContract'))),
              ButtonSegment(
                  value: _PayTarget.category, label: Text(context.t('forCategory'))),
            ],
            selected: {_target},
            onSelectionChanged: (v) => setState(() => _target = v.first),
          ),
          if (_target == _PayTarget.contract) ...[
            DropdownButtonFormField<String>(
              isExpanded: true,
              key: const Key('contractField'),
              value: contracts.any((c) => c.id == _contract) ? _contract : null,
              decoration: InputDecoration(labelText: context.t('contract')),
              items: [
                for (final c in contracts)
                  DropdownMenuItem(
                      value: c.id,
                      child: Text(
                          '${data.company(c.companyId)?.name ?? ''} — ${c.title}',
                          overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (v) => setState(() {
                _contract = v;
                _installment = null;
              }),
              validator: (v) => v == null ? context.t('required') : null,
            ),
            if (contract != null)
              DropdownButtonFormField<String?>(
                isExpanded: true,
                key: const Key('installmentField'),
                value: contract.installments.any((i) => i.id == _installment)
                    ? _installment
                    : null,
                decoration: InputDecoration(labelText: context.t('installment')),
                items: [
                  DropdownMenuItem<String?>(
                      value: null, child: Text(context.t('extraPayment'))),
                  for (final i in contract.installments)
                    DropdownMenuItem<String?>(
                        value: i.id,
                        child: Text(
                            '${i.label} · ${money(context, i.amountFils)}',
                            overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (v) => setState(() => _installment = v),
              ),
            if (contract != null &&
                contract.installments.any((i) => i.id == _installment))
              Builder(builder: (context) {
                final inst = contract.installments
                    .firstWhere((i) => i.id == _installment);
                // Exclude this txn's own old amount when editing.
                final others = data.txns
                    .where((t) => t.id != widget.existing?.id)
                    .toList();
                final paid = installmentPaid(inst.id, others);
                final rem = inst.amountFils - paid;
                return Text(
                  s
                      .t('paidOf')
                      .replaceAll('{p}', money(context, paid))
                      .replaceAll('{t}', money(context, inst.amountFils))
                      .replaceAll('{r}', money(context, rem < 0 ? 0 : rem)),
                  key: const Key('installmentProgress'),
                  style: Theme.of(context).textTheme.bodyMedium,
                );
              }),
          ] else
            DropdownButtonFormField<String>(
              isExpanded: true,
              key: const Key('categoryField'),
              value: data.categories.any((c) => c.id == _category) ? _category : null,
              decoration: InputDecoration(labelText: context.t('category')),
              items: [
                for (final c in data.categories)
                  DropdownMenuItem(value: c.id, child: Text(c.name)),
              ],
              onChanged: (v) => setState(() => _category = v),
            ),
        ],
        TextFormField(
            controller: _note,
            decoration: InputDecoration(labelText: context.t('notes'))),
        if (widget.existing != null) _Stamp(txn: widget.existing!),
      ],
    );
  }
}

class _Stamp extends ConsumerWidget {
  final Txn txn;
  const _Stamp({required this.txn});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final h = ref.watch(currentHouseProvider);
    String who(String? uid) => h?.memberEmails[uid] ?? uid ?? '';
    final style = Theme.of(context).textTheme.bodySmall;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (txn.createdBy != null)
        Text(
            '${context.t('addedBy')}: ${who(txn.createdBy)}'
            '${txn.createdAt != null ? ' · ${fmtDate(context, txn.createdAt!)}' : ''}',
            style: style),
      if (txn.updatedBy != null && txn.updatedAt != txn.createdAt)
        Text(
            '${context.t('editedBy')}: ${who(txn.updatedBy)}'
            '${txn.updatedAt != null ? ' · ${fmtDate(context, txn.updatedAt!)}' : ''}',
            style: style),
    ]);
  }
}
