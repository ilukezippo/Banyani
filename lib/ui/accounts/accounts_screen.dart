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

class AccountsScreen extends ConsumerWidget {
  const AccountsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(houseDataProvider);
    final canWrite = ref.watch(canWriteProvider);
    if (data == null) return const Loading();
    final active = data.accounts.where((a) => !a.archived).toList();
    final archived = data.accounts.where((a) => a.archived).toList();
    final total = active.fold(0, (s, a) => s + accountBalance(a, data.txns));

    Widget tile(BankAccount a) => Card(
          child: ListTile(
            leading: const Icon(Icons.account_balance_outlined),
            title: Text(a.name),
            subtitle: a.bank == null ? null : Text(a.bank!),
            trailing: Text(money(context, accountBalance(a, data.txns)),
                style: const TextStyle(fontWeight: FontWeight.w600)),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => AccountDetail(accountId: a.id))),
          ),
        );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
      children: [
        Card(
          color: Theme.of(context).colorScheme.primaryContainer,
          child: ListTile(
            title: Text(context.t('cash')),
            trailing: Text(money(context, total),
                style: Theme.of(context).textTheme.titleLarge),
          ),
        ),
        if (data.accounts.isEmpty)
          EmptyState(icon: Icons.account_balance_outlined, text: context.t('noAccounts')),
        ...active.map(tile),
        if (archived.isNotEmpty)
          ExpansionTile(
            title: Text(context.t('archived')),
            children: archived.map(tile).toList(),
          ),
        if (canWrite)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: OutlinedButton.icon(
              icon: const Icon(Icons.add),
              label: Text(context.t('newAccount')),
              onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const AccountForm())),
            ),
          ),
      ],
    );
  }
}

class AccountForm extends ConsumerStatefulWidget {
  final BankAccount? existing;
  const AccountForm({super.key, this.existing});
  @override
  ConsumerState<AccountForm> createState() => _AccountFormState();
}

class _AccountFormState extends ConsumerState<AccountForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.existing?.name);
  late final _bank = TextEditingController(text: widget.existing?.bank);
  late final _opening = TextEditingController(
      text: widget.existing == null ? '' : filsToInput(widget.existing!.openingFils));
  late final _notes = TextEditingController(text: widget.existing?.notes);

  @override
  Widget build(BuildContext context) => FormPage(
        title: context.t(widget.existing == null ? 'newAccount' : 'edit'),
        formKey: _form,
        onSave: () async {
          String? opt(TextEditingController c) =>
              c.text.trim().isEmpty ? null : c.text.trim();
          final a = BankAccount(
            id: widget.existing?.id ?? newId(),
            name: _name.text.trim(),
            bank: opt(_bank),
            openingFils: parseFils(_opening.text, allowNegative: true),
            notes: opt(_notes),
            archived: widget.existing?.archived ?? false,
          );
          if (await guarded(context, () => ref.read(houseRepoProvider)!.saveAccount(a)) &&
              context.mounted) {
            Navigator.pop(context);
          }
        },
        children: [
          TextFormField(
            key: const Key('accountName'),
            controller: _name,
            decoration: InputDecoration(labelText: context.t('accountName')),
            validator: (v) => v!.trim().isEmpty ? context.t('required') : null,
          ),
          TextFormField(
              controller: _bank,
              decoration: InputDecoration(
                  labelText: '${context.t('bank')} (${context.t('optional')})')),
          AmountField(
              controller: _opening,
              label: context.t('openingBalance'),
              allowNegative: true),
          TextFormField(
              controller: _notes,
              maxLines: 2,
              decoration: InputDecoration(labelText: context.t('notes'))),
        ],
      );
}

/// Computes the adjustment needed so the balance equals [realFils].
int adjustmentFor(int currentFils, int realFils) => realFils - currentFils;

class AccountDetail extends ConsumerWidget {
  final String accountId;
  const AccountDetail({super.key, required this.accountId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(houseDataProvider);
    final canWrite = ref.watch(canWriteProvider);
    final a = data?.account(accountId);
    if (data == null || a == null) return const Scaffold(body: Loading());
    final balance = accountBalance(a, data.txns);
    final txns = data.txns
        .where((t) => t.accountId == a.id || t.toAccountId == a.id)
        .toList();
    final repo = ref.read(houseRepoProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(a.name),
        actions: [
          if (canWrite)
            PopupMenuButton<String>(
              onSelected: (v) async {
                switch (v) {
                  case 'edit':
                    Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => AccountForm(existing: a)));
                  case 'fix':
                    await _fixBalance(context, ref, a, balance);
                  case 'archive':
                    await repo!.saveAccount(a.copyWith(archived: !a.archived));
                  case 'delete':
                    if (!await confirm(context, context.t('deleteConfirm'))) return;
                    if (!context.mounted) return;
                    if (await guarded(context, () => repo!.deleteAccount(a.id),
                            errors: {'account-has-transactions': 'accountHasTxns'}) &&
                        context.mounted) {
                      Navigator.pop(context);
                    }
                }
              },
              itemBuilder: (c) => [
                PopupMenuItem(value: 'edit', child: Text(c.t('edit'))),
                PopupMenuItem(value: 'fix', child: Text(c.t('fixBalance'))),
                PopupMenuItem(
                    value: 'archive',
                    child: Text(c.t(a.archived ? 'unarchive' : 'archive'))),
                PopupMenuItem(value: 'delete', child: Text(c.t('delete'))),
              ],
            ),
        ],
      ),
      floatingActionButton: canWrite
          ? FloatingActionButton(
              onPressed: () => openTxnForm(context, accountId: a.id),
              child: const Icon(Icons.add))
          : null,
      body: ListView(
        padding: const EdgeInsets.only(bottom: 88),
        children: [
          Card(
            margin: const EdgeInsets.all(16),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(children: [
                Text(context.t('balance')),
                Text(money(context, balance),
                    style: Theme.of(context).textTheme.headlineMedium),
                Text('${context.t('openingBalance')}: ${money(context, a.openingFils)}',
                    style: Theme.of(context).textTheme.bodySmall),
              ]),
            ),
          ),
          if (txns.isEmpty)
            EmptyState(icon: Icons.receipt_long_outlined, text: context.t('noTxns')),
          for (final t in txns) TxnTile(txn: t, data: data),
        ],
      ),
    );
  }

  Future<void> _fixBalance(
      BuildContext context, WidgetRef ref, BankAccount a, int balance) async {
    final note = S.of(context).t('fixBalance');
    final ctl = TextEditingController(text: filsToInput(balance));
    final form = GlobalKey<FormState>();
    final real = await showDialog<int>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(c.t('fixBalance')),
        content: Form(
          key: form,
          child: AmountField(
              controller: ctl,
              label: c.t('realBalance'),
              allowNegative: true,
              helper: c.t('fixBalanceHint')),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: Text(c.t('cancel'))),
          FilledButton(
              onPressed: () {
                if (form.currentState!.validate()) {
                  Navigator.pop(c, parseFils(ctl.text, allowNegative: true));
                }
              },
              child: Text(c.t('save'))),
        ],
      ),
    );
    if (real == null) return;
    final diff = adjustmentFor(balance, real);
    if (diff == 0) return;
    await ref.read(houseRepoProvider)!.saveTxn(Txn(
        id: newId(),
        type: TxnType.adjustment,
        amountFils: diff,
        date: DateTime.now(),
        accountId: a.id,
        note: note));
  }
}
