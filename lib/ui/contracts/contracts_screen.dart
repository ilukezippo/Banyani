import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/money.dart';
import '../../data/house_repo.dart';
import '../../data/providers.dart';
import '../../domain/ledger.dart';
import '../../domain/models.dart';
import '../../l10n/strings.dart';
import '../common.dart';
import 'contract_detail.dart';

String statusLabel(BuildContext c, ContractStatus s) => c.t(s.name);

Color statusColor(BuildContext c, ContractStatus s) => switch (s) {
      ContractStatus.active => Theme.of(c).colorScheme.primary,
      ContractStatus.completed => Colors.green.shade700,
      ContractStatus.cancelled => Theme.of(c).colorScheme.outline,
    };

class ContractsScreen extends ConsumerWidget {
  const ContractsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(houseDataProvider);
    final canWrite = ref.watch(canWriteProvider);
    if (data == null) return const Loading();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
      children: [
        if (data.companies.isEmpty)
          EmptyState(icon: Icons.handshake_outlined, text: context.t('noContracts')),
        for (final co in data.companies) ...[
          Card(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              ListTile(
                leading: const Icon(Icons.business_outlined),
                title: Text(co.name,
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text([co.kind, co.phone]
                    .where((x) => x != null && x.isNotEmpty)
                    .join(' · ')),
                trailing: canWrite
                    ? PopupMenuButton<String>(
                        onSelected: (v) async {
                          if (v == 'edit') {
                            Navigator.of(context).push(MaterialPageRoute(
                                builder: (_) => CompanyForm(existing: co)));
                          } else if (v == 'contract') {
                            Navigator.of(context).push(MaterialPageRoute(
                                builder: (_) => ContractForm(companyId: co.id)));
                          } else if (await confirm(context, context.t('deleteConfirm')) &&
                              context.mounted) {
                            await guarded(context,
                                () => ref.read(houseRepoProvider)!.deleteCompany(co.id),
                                errors: {'company-has-contracts': 'companyHasContracts'});
                          }
                        },
                        itemBuilder: (c) => [
                          PopupMenuItem(value: 'contract', child: Text(c.t('newContract'))),
                          PopupMenuItem(value: 'edit', child: Text(c.t('edit'))),
                          PopupMenuItem(value: 'delete', child: Text(c.t('delete'))),
                        ],
                      )
                    : null,
              ),
              for (final c in data.contracts.where((c) => c.companyId == co.id))
                _ContractRow(contract: c, txns: data.txns),
              if (canWrite)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(start: 8),
                    child: TextButton.icon(
                      key: Key('newContract_${co.id}'),
                      icon: const Icon(Icons.add),
                      label: Text(context.t('newContract')),
                      onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => ContractForm(companyId: co.id))),
                    ),
                  ),
                ),
              const SizedBox(height: 8),
            ]),
          ),
          const SizedBox(height: 8),
        ],
        if (canWrite)
          OutlinedButton.icon(
            icon: const Icon(Icons.add_business_outlined),
            label: Text(context.t('newCompany')),
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const CompanyForm())),
          ),
      ],
    );
  }
}

class _ContractRow extends StatelessWidget {
  final Contract contract;
  final List<Txn> txns;
  const _ContractRow({required this.contract, required this.txns});

  @override
  Widget build(BuildContext context) {
    final paid = contractPaid(contract, txns);
    final rem = contractRemaining(contract, txns);
    final pct = contract.valueFils == 0
        ? 0.0
        : (paid / contract.valueFils).clamp(0.0, 1.0);
    return InkWell(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => ContractDetail(contractId: contract.id))),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(contract.title)),
            Text(statusLabel(context, contract.status),
                style: TextStyle(color: statusColor(context, contract.status))),
          ]),
          const SizedBox(height: 6),
          LinearProgressIndicator(value: pct, minHeight: 6,
              borderRadius: BorderRadius.circular(3)),
          const SizedBox(height: 4),
          Text(
              '${context.t('paid')} ${money(context, paid)} · '
              '${context.t('remaining')} ${money(context, rem)}',
              style: Theme.of(context).textTheme.bodySmall),
        ]),
      ),
    );
  }
}

class CompanyForm extends ConsumerStatefulWidget {
  final Company? existing;
  const CompanyForm({super.key, this.existing});
  @override
  ConsumerState<CompanyForm> createState() => _CompanyFormState();
}

class _CompanyFormState extends ConsumerState<CompanyForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.existing?.name);
  late final _kind = TextEditingController(text: widget.existing?.kind);
  late final _phone = TextEditingController(text: widget.existing?.phone);
  late final _notes = TextEditingController(text: widget.existing?.notes);

  @override
  Widget build(BuildContext context) {
    String? opt(TextEditingController c) =>
        c.text.trim().isEmpty ? null : c.text.trim();
    return FormPage(
      title: context.t(widget.existing == null ? 'newCompany' : 'edit'),
      formKey: _form,
      onSave: () async {
        final c = Company(
            id: widget.existing?.id ?? newId(),
            name: _name.text.trim(),
            kind: opt(_kind),
            phone: opt(_phone),
            notes: opt(_notes));
        if (await guarded(context, () => ref.read(houseRepoProvider)!.saveCompany(c)) &&
            context.mounted) {
          Navigator.pop(context);
        }
      },
      children: [
        TextFormField(
          key: const Key('companyName'),
          controller: _name,
          decoration: InputDecoration(labelText: context.t('companyName')),
          validator: (v) => v!.trim().isEmpty ? context.t('required') : null,
        ),
        TextFormField(
            controller: _kind,
            decoration: InputDecoration(
                labelText: '${context.t('kind')} (${context.t('optional')})')),
        TextFormField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(
                labelText: '${context.t('phone')} (${context.t('optional')})')),
        TextFormField(
            controller: _notes,
            maxLines: 2,
            decoration: InputDecoration(labelText: context.t('notes'))),
      ],
    );
  }
}

class ContractForm extends ConsumerStatefulWidget {
  final Contract? existing;
  final String? companyId;
  const ContractForm({super.key, this.existing, this.companyId});
  @override
  ConsumerState<ContractForm> createState() => _ContractFormState();
}

class _ContractFormState extends ConsumerState<ContractForm> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.existing?.title);
  late final _value = TextEditingController(
      text: widget.existing == null ? '' : filsToInput(widget.existing!.valueFils));
  late final _notes = TextEditingController(text: widget.existing?.notes);
  late String? _company = widget.existing?.companyId ?? widget.companyId;

  @override
  Widget build(BuildContext context) {
    final companies = ref.watch(companiesProvider).value ?? const [];
    return FormPage(
      title: context.t(widget.existing == null ? 'newContract' : 'edit'),
      formKey: _form,
      onSave: () async {
        final base = widget.existing ??
            Contract(id: newId(), companyId: _company!, title: '', valueFils: 0);
        final c = base.copyWith(
          companyId: _company,
          title: _title.text.trim(),
          valueFils: parseFils(_value.text),
          notes: _notes.text.trim(),
        );
        if (await guarded(context, () => ref.read(houseRepoProvider)!.saveContract(c)) &&
            context.mounted) {
          Navigator.pop(context);
        }
      },
      children: [
        DropdownButtonFormField<String>(
          isExpanded: true,
          value: companies.any((c) => c.id == _company) ? _company : null,
          decoration: InputDecoration(labelText: context.t('company')),
          items: [
            for (final c in companies)
              DropdownMenuItem(value: c.id, child: Text(c.name)),
          ],
          onChanged: (v) => setState(() => _company = v),
          validator: (v) => v == null ? context.t('required') : null,
        ),
        TextFormField(
          key: const Key('contractTitle'),
          controller: _title,
          decoration: InputDecoration(labelText: context.t('title')),
          validator: (v) => v!.trim().isEmpty ? context.t('required') : null,
        ),
        AmountField(controller: _value, label: context.t('value')),
        TextFormField(
            controller: _notes,
            maxLines: 2,
            decoration: InputDecoration(labelText: context.t('notes'))),
      ],
    );
  }
}
