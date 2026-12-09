import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:intl/intl.dart';

import '../data/providers.dart' show HouseData;
import '../l10n/strings.dart';
import 'ledger.dart';
import 'models.dart';

final _money = NumFormat.custom(formatCode: '#,##0.000');
final _date = DateFormat('yyyy-MM-dd');

/// Builds an .xlsx laid out like the user's own spreadsheet: a summary,
/// one block per company with its scheduled payments, and every transaction.
Uint8List buildExportXlsx(HouseData d, {required String houseName, required String lang}) {
  final s = S(lang);
  final x = Excel.createExcel();
  final defaultSheet = x.getDefaultSheet()!;
  final summary = s.t('exportSummary'), companies = s.t('companies'), txns = s.t('txns');
  x.rename(defaultSheet, summary);
  final rtl = lang != 'en';

  final header = CellStyle(
      bold: true, backgroundColorHex: ExcelColor.fromHexString('#F3E2D3'));
  final title = CellStyle(
      bold: true,
      fontSize: 13,
      backgroundColorHex: ExcelColor.fromHexString('#E8C9A8'));
  final moneyStyle = CellStyle(numberFormat: _money);
  final moneyBold = CellStyle(numberFormat: _money, bold: true);

  void put(Sheet sh, int col, int row, Object? v, [CellStyle? st]) {
    final CellValue? cv = switch (v) {
      null => null,
      int f => DoubleCellValue(f / 1000), // fils → KWD
      String t => TextCellValue(t),
      _ => TextCellValue(v.toString()),
    };
    sh.updateCell(CellIndex.indexByColumnRow(columnIndex: col, rowIndex: row), cv,
        cellStyle: st ?? (v is int ? moneyStyle : null));
  }

  String accountName(String? id) => d.account(id)?.name ?? '';

  // ---- summary ----
  final stats = dashboard(d.accounts, d.contracts, d.txns);
  final sum = x[summary];
  var r = 0;
  put(sum, 0, r++, houseName, title);
  put(sum, 0, r, s.t('unpaid'), header);
  put(sum, 1, r++, stats.owedFils, moneyBold);
  put(sum, 0, r, s.t('myMoney'), header);
  put(sum, 1, r++, stats.cashFils, moneyBold);
  put(sum, 0, r, s.t(stats.shortfallFils < 0 ? 'shortBy' : 'leftOver'), header);
  put(sum, 1, r++, stats.shortfallFils.abs(), moneyBold);
  put(sum, 0, r, s.t('paidSoFar'), header);
  put(sum, 1, r++, stats.paidSoFarFils, moneyBold);
  r++;
  put(sum, 0, r, s.t('accountBalances'), title);
  put(sum, 1, r++, '', title);
  for (final a in d.accounts.where((a) => !a.archived)) {
    put(sum, 0, r, a.name);
    put(sum, 1, r++, accountBalance(a, d.txns));
  }
  sum.setColumnWidth(0, 30);
  sum.setColumnWidth(1, 18);

  // ---- companies ----
  final cs = x[companies];
  r = 0;
  final cols = ['#', s.t('installment'), s.t('amount'), s.t('dueDate'), s.t('paid'),
      s.t('remaining'), s.t('exportPaidDetails')];
  for (final co in d.companies) {
    final contracts = d.contracts.where((c) => c.companyId == co.id).toList();
    if (contracts.isEmpty) continue;
    for (final c in contracts) {
      final cancelled = c.status == ContractStatus.cancelled;
      put(cs, 0, r, '', title);
      put(cs, 1, r, [co.name, if (contracts.length > 1) c.title, if (cancelled) '(${s.t('cancelled')})']
          .join(' — '), title);
      for (var i = 2; i < cols.length; i++) {
        put(cs, i, r, i == 2 ? '' : (i == 6 ? (co.phone ?? '') : ''), title);
      }
      r++;
      for (var i = 0; i < cols.length; i++) {
        put(cs, i, r, cols[i], header);
      }
      r++;
      final pays = d.txns.where((t) => t.type == TxnType.payment && t.contractId == c.id).toList()
        ..sort((a, b) => a.date.compareTo(b.date));
      String details(Iterable<Txn> ts) => ts
          .map((t) => '${_date.format(t.date)} ${accountName(t.accountId)} ${(t.amountFils / 1000)}')
          .join(' ؛ ');
      var n = 1;
      for (final inst in c.installments) {
        final paid = installmentPaid(inst.id, d.txns);
        put(cs, 0, r, '${n++}');
        put(cs, 1, r, inst.label);
        put(cs, 2, r, inst.amountFils);
        put(cs, 3, r, inst.dueDate == null ? '' : _date.format(inst.dueDate!));
        put(cs, 4, r, paid);
        put(cs, 5, r, cancelled ? 0 : (inst.amountFils - paid).clamp(0, inst.amountFils));
        put(cs, 6, r, details(pays.where((t) => t.installmentId == inst.id)));
        r++;
      }
      final extra = pays.where((t) => t.installmentId == null).toList();
      if (extra.isNotEmpty) {
        put(cs, 1, r, s.t('payOutsideSchedule'));
        put(cs, 4, r, extra.fold<int>(0, (a, t) => a + t.amountFils));
        put(cs, 6, r, details(extra));
        r++;
      }
      put(cs, 1, r, s.t('exportTotal'), header);
      put(cs, 2, r, c.valueFils, moneyBold);
      put(cs, 4, r, contractPaid(c, d.txns), moneyBold);
      put(cs, 5, r, contractRemaining(c, d.txns), moneyBold);
      r += 2;
    }
  }
  cs.setColumnWidth(1, 28);
  for (final i in [2, 4, 5]) {
    cs.setColumnWidth(i, 14);
  }
  cs.setColumnWidth(3, 14);
  cs.setColumnWidth(6, 45);

  // ---- transactions ----
  final ts = x[txns];
  final th = [s.t('date'), s.t('exportType'), s.t('amount'), s.t('account'), s.t('company'),
      s.t('exportFor'), s.t('notes')];
  for (var i = 0; i < th.length; i++) {
    put(ts, i, 0, th[i], header);
  }
  r = 1;
  for (final t in [...d.txns]..sort((a, b) => a.date.compareTo(b.date))) {
    final c = d.contract(t.contractId);
    final inst = c?.installments.where((i) => i.id == t.installmentId).firstOrNull;
    put(ts, 0, r, _date.format(t.date));
    put(ts, 1, r, s.t(t.type.name));
    put(ts, 2, r, t.amountFils);
    put(ts, 3, r, t.type == TxnType.transfer
        ? '${accountName(t.accountId)} ← ${accountName(t.toAccountId)}'
        : accountName(t.accountId));
    put(ts, 4, r, d.company(c?.companyId)?.name ?? '');
    put(ts, 5, r, inst?.label ?? (c == null ? d.category(t.categoryId)?.name ?? '' : s.t('payOutsideSchedule')));
    put(ts, 6, r, t.note ?? '');
    r++;
  }
  for (final i in [0, 1, 2, 3]) {
    ts.setColumnWidth(i, 16);
  }
  ts.setColumnWidth(4, 24);
  ts.setColumnWidth(5, 24);
  ts.setColumnWidth(6, 30);

  x.setDefaultSheet(summary);
  // The excel package only writes right-to-left for sheets that already
  // exist in the file, so save once, then mark the sheets and save again.
  x.encode();
  for (final name in [summary, companies, txns]) {
    x[name].isRTL = rtl;
  }
  return Uint8List.fromList(x.encode()!);
}
