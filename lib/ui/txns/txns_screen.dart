import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../domain/models.dart';
import '../../l10n/strings.dart';
import '../common.dart';
import '../company/pay_sheet.dart';
import 'txn_form.dart';

/// One-line description of where a txn went.
String txnSubtitle(BuildContext context, Txn t, HouseData d) {
  final acc = d.account(t.accountId)?.name ?? '';
  switch (t.type) {
    case TxnType.payment:
      if (t.contractId != null) {
        final c = d.contract(t.contractId);
        final inst = c?.installments.where((i) => i.id == t.installmentId).firstOrNull;
        final co = d.company(c?.companyId)?.name ?? '';
        return [co, c?.title, inst?.label, acc]
            .where((x) => x != null && x.isNotEmpty)
            .join(' · ');
      }
      return [
        d.category(t.categoryId)?.name ?? context.t('uncategorized'),
        acc
      ].join(' · ');
    case TxnType.transfer:
      return '$acc ← ${d.account(t.toAccountId)?.name ?? ''}';
    case TxnType.deposit:
    case TxnType.adjustment:
      return acc;
  }
}

class TxnTile extends ConsumerWidget {
  final Txn txn;
  final HouseData data;
  const TxnTile({super.key, required this.txn, required this.data});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final canWrite = ref.watch(canWriteProvider);
    final (icon, color, sign) = switch (txn.type) {
      TxnType.payment => (Icons.north_east, scheme.error, '-'),
      TxnType.deposit => (Icons.south_west, Colors.green.shade700, '+'),
      TxnType.transfer => (Icons.swap_horiz, scheme.primary, ''),
      TxnType.adjustment => (Icons.tune, scheme.outline, txn.amountFils > 0 ? '+' : ''),
    };
    final house = ref.watch(currentHouseProvider);
    final by = house?.memberEmails[txn.createdBy]?.split('@').first;
    return ListTile(
      leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: .12),
          child: Icon(icon, color: color, size: 20)),
      title: Text(txn.note?.isNotEmpty == true
          ? txn.note!
          : txnTypeLabel(context, txn.type)),
      subtitle: Text(
        '${txnSubtitle(context, txn, data)}\n${fmtDate(context, txn.date)}'
        '${by != null ? ' · $by' : ''}',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      isThreeLine: true,
      trailing: Text('$sign${money(context, txn.amountFils.abs())}',
          style: TextStyle(color: color, fontWeight: FontWeight.w600)),
      onTap: !canWrite
          ? null
          : txn.type == TxnType.payment && data.contract(txn.contractId) != null
              ? () => editPayment(context, txn, data)
              : () => openTxnForm(context, existing: txn),
    );
  }
}

class TxnsScreen extends ConsumerStatefulWidget {
  const TxnsScreen({super.key});
  @override
  ConsumerState<TxnsScreen> createState() => _TxnsScreenState();
}

class _TxnsScreenState extends ConsumerState<TxnsScreen> {
  String _q = '';
  TxnType? _type;
  String? _account;

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(houseDataProvider);
    if (data == null) return const Loading();
    final q = _q.trim().toLowerCase();
    final list = data.txns.where((t) {
      if (_type != null && t.type != _type) return false;
      if (_account != null && t.accountId != _account && t.toAccountId != _account) {
        return false;
      }
      if (q.isEmpty) return true;
      final hay = '${t.note ?? ''} ${txnSubtitle(context, t, data)} '
              '${money(context, t.amountFils)}'
          .toLowerCase();
      return hay.contains(q);
    }).toList();

    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
        child: TextField(
          decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: context.t('search'),
              isDense: true),
          onChanged: (v) => setState(() => _q = v),
        ),
      ),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(children: [
          ChoiceChip(
              label: Text(context.t('all')),
              selected: _type == null,
              onSelected: (_) => setState(() => _type = null)),
          for (final t in TxnType.values)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 6),
              child: ChoiceChip(
                  label: Text(txnTypeLabel(context, t)),
                  selected: _type == t,
                  onSelected: (_) => setState(() => _type = _type == t ? null : t)),
            ),
          const SizedBox(width: 12),
          DropdownButton<String?>(
            value: _account,
            hint: Text(context.t('accounts')),
            underline: const SizedBox(),
            items: [
              DropdownMenuItem<String?>(value: null, child: Text(context.t('all'))),
              for (final a in data.accounts)
                DropdownMenuItem<String?>(value: a.id, child: Text(a.name)),
            ],
            onChanged: (v) => setState(() => _account = v),
          ),
        ]),
      ),
      Expanded(
        child: list.isEmpty
            ? EmptyState(icon: Icons.receipt_long_outlined, text: context.t('noTxns'))
            : ListView.separated(
                padding: const EdgeInsets.only(bottom: 88),
                itemCount: list.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (_, i) => TxnTile(txn: list[i], data: data),
              ),
      ),
    ]);
  }
}
