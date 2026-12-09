import 'package:banyani/data/providers.dart';
import 'package:banyani/domain/export_xlsx.dart';
import 'package:banyani/domain/models.dart';
import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final data = HouseData(
    const [BankAccount(id: 'a1', name: 'التوفير', openingFils: 19498190)],
    [
      Txn(id: 't1', type: TxnType.payment, amountFils: 497500, date: DateTime(2024, 6, 10),
          accountId: 'a1', contractId: 'c1', installmentId: 'i1', note: 'مقدم'),
    ],
    const [Company(id: 'co', name: 'اليوسفي للمصاعد', phone: '69619456')],
    [
      Contract(id: 'c1', companyId: 'co', title: 'اليوسفي للمصاعد', valueFils: 4975000, installments: [
        Installment(id: 'i1', label: 'عند التوقيع', amountFils: 497500),
        Installment(id: 'i2', label: 'توريد السكك', amountFils: 1990000, dueDate: DateTime(2027, 1, 5)),
      ]),
    ],
    const [],
  );

  Excel build() => Excel.decodeBytes(buildExportXlsx(data, houseName: 'بيتي', lang: 'ar'));

  String cell(Sheet s, int col, int row) =>
      s.cell(CellIndex.indexByColumnRow(columnIndex: col, rowIndex: row)).value.toString();

  List<String> column(Sheet s, int col) =>
      [for (var r = 0; r < s.maxRows; r++) cell(s, col, r)];

  test('has_summary_companies_and_transactions_sheets', () {
    final x = build();
    expect(x.tables.keys, containsAll(['الملخص', 'الشركات', 'العمليات']));
    expect(x.tables.keys, isNot(contains('Sheet1')));
  });

  test('summary_matches_dashboard', () {
    final s = build().tables['الملخص']!;
    final labels = column(s, 0);
    final values = column(s, 1);
    expect(values[labels.indexOf('المبلغ غير المدفوع')], '4477.5');
    expect(values[labels.indexOf('الرصيد المتوفر لديّ')], '19000.69');
    expect(values[labels.indexOf('المتبقي بعد السداد')], '14523.19');
  });

  test('companies_sheet_lists_installments_with_paid_and_remaining', () {
    final s = build().tables['الشركات']!;
    final text = [for (var r = 0; r < s.maxRows; r++) [for (var c = 0; c < 7; c++) cell(s, c, r)].join('|')];
    expect(text.any((l) => l.contains('اليوسفي للمصاعد')), isTrue);
    final first = text.firstWhere((l) => l.contains('عند التوقيع'));
    expect(first, contains('497.5'));
    expect(first, contains('التوفير'));
    final second = text.firstWhere((l) => l.contains('توريد السكك'));
    expect(second, contains('1990'));
    expect(second, contains('2027-01-05'));
  });

  test('transactions_sheet_has_each_txn', () {
    final s = build().tables['العمليات']!;
    expect(s.maxRows, 2); // header + 1
    expect(cell(s, 0, 1), '2024-06-10');
    expect(cell(s, 2, 1), '497.5');
  });

  test('sheets_are_right_to_left_in_arabic', () {
    expect(build().tables['الملخص']!.isRTL, isTrue);
  });
}
