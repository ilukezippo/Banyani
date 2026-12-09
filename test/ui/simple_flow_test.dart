import 'package:banyani/domain/models.dart';
import 'package:banyani/ui/company/company_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

Future<void> seedElevator(Harness h, {bool paidFirst = true}) async {
  await h.repo.saveAccount(const BankAccount(id: 'a1', name: 'التوفير', openingFils: 19498190));
  await h.repo.saveCompany(const Company(id: 'co', name: 'اليوسفي للمصاعد'));
  await h.repo.saveContract(const Contract(
      id: 'c1',
      companyId: 'co',
      title: 'اليوسفي للمصاعد',
      valueFils: 4975000,
      installments: [
        Installment(id: 'i1', label: 'عند التوقيع', amountFils: 497500),
        Installment(id: 'i2', label: 'توريد السكك', amountFils: 1990000),
        Installment(id: 'i3', label: 'التركيب', amountFils: 1990000),
        Installment(id: 'i4', label: 'التشغيل', amountFils: 497500),
      ]));
  if (paidFirst) {
    await h.repo.saveTxn(Txn(
        id: 't1', type: TxnType.payment, amountFils: 497500, date: DateTime(2024, 6, 10),
        accountId: 'a1', contractId: 'c1', installmentId: 'i1'));
  }
}

Future<List<Txn>> txns(Harness h) async =>
    (await h.db.collection('houses/h/txns').get()).docs
        .map((x) => Txn.fromMap(x.id, x.data()))
        .toList();

void main() {
  testWidgets('shell_has_three_tabs', (t) async {
    final h = await setUpHarness();
    await pumpApp(t, h);
    expect(find.byType(NavigationDestination), findsNWidgets(3));
  });

  testWidgets('home_shows_sheet_numbers_and_company', (t) async {
    final h = await setUpHarness();
    await seedElevator(h);
    await pumpApp(t, h);
    expect(find.text('المبلغ غير المدفوع'), findsOneWidget);
    expect(find.text('الرصيد المتوفر لديّ'), findsOneWidget);
    expect(t.widget<Text>(find.byKey(const Key('balanceLabel'))).data, 'المتبقي بعد السداد');
    expect(t.widget<Text>(find.byKey(const Key('unpaidValue'))).data, '4,477.500 د.ك');
    expect(t.widget<Text>(find.byKey(const Key('cashValue'))).data, '19,000.690 د.ك');
    expect(t.widget<Text>(find.byKey(const Key('balanceValue'))).data, '14,523.190 د.ك');
    expect(find.byKey(const Key('companyCard_co')), findsOneWidget);
  });

  testWidgets('add_company_with_total_and_percent_installments_in_one_screen', (t) async {
    final h = await setUpHarness();
    await pumpApp(t, h);
    await t.tap(find.byKey(const Key('addCompany')));
    await settle(t);
    await t.enterText(find.byKey(const Key('companyName')), 'اليوسفي للمصاعد');
    await t.enterText(find.byKey(const Key('companyTotal')), '4975');
    await t.tap(find.byKey(const Key('addInstallmentRow')));
    await settle(t);
    await t.enterText(find.byKey(const Key('instAmount_0')), '10%');
    await t.enterText(find.byKey(const Key('instNote_0')), 'عند التوقيع');
    await t.ensureVisible(find.byKey(const Key('addInstallmentRow')));
    await t.tap(find.byKey(const Key('addInstallmentRow')));
    await settle(t);
    await t.enterText(find.byKey(const Key('instAmount_1')), '1990');
    await t.ensureVisible(find.byKey(const Key('saveButton')));
    await t.tap(find.byKey(const Key('saveButton')));
    await settle(t);
    final companies = (await h.db.collection('houses/h/companies').get()).docs;
    expect(companies.single.data()['name'], 'اليوسفي للمصاعد');
    final c = Contract.fromMap('x', (await h.db.collection('houses/h/contracts').get()).docs.single.data());
    expect(c.companyId, companies.single.id);
    expect(c.valueFils, 4975000);
    expect(c.installments.map((i) => i.amountFils), [497500, 1990000]);
    expect(c.installments.first.label, 'عند التوقيع');
  });

  testWidgets('pay_button_prefills_remaining_and_records_actual_amount', (t) async {
    final h = await setUpHarness();
    await seedElevator(h, paidFirst: false);
    await pumpApp(t, h);
    await push(t, const CompanyScreen(companyId: 'co'));
    await t.ensureVisible(find.byKey(const Key('pay_i2')));
    await t.tap(find.byKey(const Key('pay_i2')));
    await settle(t);
    expect(find.text('1990.000'), findsOneWidget); // prefilled remaining
    await t.enterText(find.byKey(const Key('payAmount')), '1000');
    await t.tap(find.byKey(const Key('paySave')));
    await settle(t);
    final saved = (await txns(h)).single;
    expect(saved.amountFils, 1000000);
    expect(saved.installmentId, 'i2');
    expect(saved.contractId, 'c1');
    expect(saved.accountId, 'a1');
    // second press now prefills what's left
    await t.ensureVisible(find.byKey(const Key('pay_i2')));
    await t.tap(find.byKey(const Key('pay_i2')));
    await settle(t);
    expect(find.text('990.000'), findsOneWidget);
  });

  testWidgets('fully_paid_installment_has_no_pay_button', (t) async {
    final h = await setUpHarness();
    await seedElevator(h);
    await pumpApp(t, h);
    await push(t, const CompanyScreen(companyId: 'co'));
    expect(find.byKey(const Key('pay_i1')), findsNothing);
    expect(find.byKey(const Key('pay_i2')), findsOneWidget);
  });

  testWidgets('viewer_has_no_add_or_pay_buttons', (t) async {
    final h = await setUpHarness(role: Role.viewer);
    await h.db.doc('houses/h/companies/co').set({'name': 'x'});
    await h.db.doc('houses/h/contracts/c1').set(const Contract(
        id: 'c1', companyId: 'co', title: 'x', valueFils: 10,
        installments: [Installment(id: 'i1', label: 'a', amountFils: 10)]).toMap());
    await pumpApp(t, h);
    expect(find.byKey(const Key('addCompany')), findsNothing);
    await push(t, const CompanyScreen(companyId: 'co'));
    expect(find.byKey(const Key('pay_i1')), findsNothing);
  });

  testWidgets('pay_without_accounts_explains_what_to_do', (t) async {
    final h = await setUpHarness();
    await h.repo.saveCompany(const Company(id: 'co', name: 'x'));
    await h.repo.saveContract(const Contract(id: 'c1', companyId: 'co', title: 'x', valueFils: 10,
        installments: [Installment(id: 'i1', label: 'a', amountFils: 10)]));
    await pumpApp(t, h);
    await push(t, const CompanyScreen(companyId: 'co'));
    await t.tap(find.byKey(const Key('pay_i1')));
    await settle(t);
    expect(find.text('يرجى إضافة حساب بنكي أولًا من تبويب الحسابات'), findsOneWidget);
  });

  testWidgets('installment_due_date_saved_from_editor', (t) async {
    final h = await setUpHarness();
    await pumpApp(t, h);
    await t.tap(find.byKey(const Key('addCompany')));
    await settle(t);
    await t.enterText(find.byKey(const Key('companyName')), 'x');
    await t.enterText(find.byKey(const Key('companyTotal')), '100');
    await t.tap(find.byKey(const Key('addInstallmentRow')));
    await settle(t);
    await t.enterText(find.byKey(const Key('instAmount_0')), '100');
    await t.ensureVisible(find.byKey(const Key('instDue_0')));
    await t.tap(find.byKey(const Key('instDue_0')));
    await settle(t);
    final ok = MaterialLocalizations.of(t.element(find.byType(DatePickerDialog))).okButtonLabel;
    await t.tap(find.text(ok));
    await settle(t);
    await t.ensureVisible(find.byKey(const Key('saveButton')));
    await t.tap(find.byKey(const Key('saveButton')));
    await settle(t);
    final c = Contract.fromMap('x', (await h.db.collection('houses/h/contracts').get()).docs.single.data());
    final due = c.installments.single.dueDate!;
    final today = DateTime.now();
    expect([due.year, due.month, due.day], [today.year, today.month, today.day]);
  });
}
