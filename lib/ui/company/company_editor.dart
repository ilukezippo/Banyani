import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/money.dart';
import '../../data/house_repo.dart';
import '../../data/providers.dart';
import '../../domain/ledger.dart';
import '../../domain/models.dart';
import '../../l10n/strings.dart';
import '../common.dart';

class _Row {
  final String id;
  final TextEditingController amount;
  final TextEditingController note;
  DateTime? due;
  _Row(this.id, String amount, String note, [this.due])
    : amount = TextEditingController(text: amount),
      note = TextEditingController(text: note);
}

/// One screen for a company and what it is owed: name, total, and the
/// scheduled payments (each an amount or a percent of the total).
class CompanyEditor extends ConsumerStatefulWidget {
  final String? companyId;
  const CompanyEditor({super.key, this.companyId});
  @override
  ConsumerState<CompanyEditor> createState() => _CompanyEditorState();
}

class _CompanyEditorState extends ConsumerState<CompanyEditor> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _total = TextEditingController();
  final _rows = <_Row>[];
  Company? _company;
  Contract? _contract;
  bool _loaded = false;

  void _load(HouseData data) {
    if (_loaded) return;
    _loaded = true;
    _company = data.company(widget.companyId);
    _contract = data.contracts
        .where((c) => c.companyId == widget.companyId)
        .firstOrNull;
    _name.text = _company?.name ?? '';
    _phone.text = _company?.phone ?? '';
    if (_contract != null) {
      _total.text = filsToInput(_contract!.valueFils);
      for (final i in _contract!.installments) {
        _rows.add(_Row(i.id, filsToInput(i.amountFils), i.label, i.dueDate));
      }
    }
  }

  int? get _totalFils {
    try {
      return parseFils(_total.text);
    } on FormatException {
      return null;
    }
  }

  Future<void> _save() async {
    final repo = ref.read(houseRepoProvider)!;
    final total = _totalFils!;
    final companyId = _company?.id ?? newId();
    final company = Company(
      id: companyId,
      name: _name.text.trim(),
      kind: _company?.kind,
      phone: _phone.text.trim().isEmpty ? null : _phone.text.trim(),
      notes: _company?.notes,
    );
    final installments = [
      for (final r in _rows)
        if (r.amount.text.trim().isNotEmpty)
          Installment(
            id: r.id,
            label: r.note.text.trim().isEmpty
                ? '${S.of(context).t('installment')} ${_rows.indexOf(r) + 1}'
                : r.note.text.trim(),
            amountFils: parseInstallment(r.amount.text, total),
            dueDate: r.due,
            stage: _contract?.installments
                .where((i) => i.id == r.id)
                .firstOrNull
                ?.stage,
          ),
    ];
    final contract =
        (_contract ??
                Contract(
                  id: newId(),
                  companyId: companyId,
                  title: company.name,
                  valueFils: total,
                ))
            .copyWith(
              title: company.name,
              valueFils: total,
              installments: installments,
            );
    final ok = await guarded(context, () async {
      await repo.saveCompany(company);
      await repo.saveContract(contract);
    });
    if (ok && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(houseDataProvider);
    if (data == null) return const Scaffold(body: Loading());
    _load(data);
    final total = _totalFils;
    var sum = 0;
    for (final r in _rows) {
      try {
        if (total != null && r.amount.text.trim().isNotEmpty) {
          sum += parseInstallment(r.amount.text, total);
        }
      } on FormatException {
        // shown by the row's validator
      }
    }

    return FormPage(
      title: _company == null ? context.t('newCompany') : _company!.name,
      formKey: _form,
      onSave: _save,
      children: [
        TextFormField(
          key: const Key('companyName'),
          controller: _name,
          decoration: InputDecoration(labelText: context.t('companyName')),
          validator: (v) => v!.trim().isEmpty ? context.t('required') : null,
        ),
        TextFormField(
          key: const Key('companyTotal'),
          controller: _total,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: context.t('totalAmount'),
            suffixText: S.of(context).isAr ? 'د.ك' : 'KWD',
          ),
          validator: (v) =>
              _totalFils == null ? context.t('invalidAmount') : null,
        ),
        Text(
          context.t('installmentsHint'),
          style: Theme.of(context).textTheme.titleSmall,
        ),
        for (var i = 0; i < _rows.length; i++)
          Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 110,
                    child: TextFormField(
                      key: Key('instAmount_$i'),
                      controller: _rows[i].amount,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: context.t('amount'),
                        helperText: _preview(
                          context,
                          _rows[i].amount.text,
                          total,
                        ),
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return null;
                        if (total == null) return context.t('invalidPercent');
                        try {
                          parseInstallment(v, total);
                          return null;
                        } on FormatException {
                          return context.t('invalidPercent');
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextFormField(
                      key: Key('instNote_$i'),
                      controller: _rows[i].note,
                      decoration: InputDecoration(labelText: context.t('note')),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () async {
                      final row = _rows[i];
                      final paid = installmentPaid(row.id, data.txns);
                      if (paid > 0 &&
                          !await confirm(
                            context,
                            S
                                .of(context)
                                .t('removePaidRow')
                                .replaceAll('{p}', money(context, paid)),
                            okLabel: context.t('continue'),
                          )) {
                        return;
                      }
                      setState(() => _rows.remove(row));
                    },
                  ),
                ],
              ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  key: Key('instDue_$i'),
                  icon: const Icon(Icons.event_outlined, size: 18),
                  label: Text(
                    _rows[i].due == null
                        ? '${context.t('dueDate')} (${context.t('optional')})'
                        : '${context.t('dueDate')}: ${fmtDate(context, _rows[i].due!)}',
                  ),
                  onPressed: () async {
                    final row = _rows[i];
                    final d = await showDatePicker(
                      context: context,
                      initialDate: row.due ?? DateTime.now(),
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                    );
                    if (d != null) setState(() => row.due = d);
                  },
                ),
              ),
            ],
          ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            key: const Key('addInstallmentRow'),
            icon: const Icon(Icons.add),
            label: Text(context.t('addInstallmentRow')),
            onPressed: () => setState(() => _rows.add(_Row(newId(), '', ''))),
          ),
        ),
        if (total != null && _rows.isNotEmpty && sum != total)
          Text(
            key: const Key('gapWarning'),
            S
                .of(context)
                .t('gapWarning')
                .replaceAll('{g}', money(context, total - sum)),
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        TextFormField(
          controller: _phone,
          keyboardType: TextInputType.phone,
          decoration: InputDecoration(
            labelText: '${context.t('phone')} (${context.t('optional')})',
          ),
        ),
      ],
    );
  }

  String? _preview(BuildContext context, String text, int? total) {
    final t = text.trim();
    if (total == null || !(t.endsWith('%') || t.endsWith('٪'))) return null;
    try {
      return formatFilsPlain(parseInstallment(t, total));
    } on FormatException {
      return null;
    }
  }
}
