import 'package:banyani/domain/models.dart';
import 'package:banyani/ui/company/company_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

Future<void> seed(Harness h) async {
  await h.repo.saveAccount(const BankAccount(id: 'a1', name: 'التوفير', openingFils: 10000000));
  await h.repo.saveAccount(const BankAccount(id: 'a2', name: 'الإتمان', openingFils: 10000000));
  await h.repo.saveCompany(const Company(id: 'co', name: 'اكسينا'));
  await h.repo.saveContract(const Contract(id: 'c1', companyId: 'co', title: 'اكسينا', valueFils: 7000000,
      installments: [Installment(id: 'i1', label: 'مقدم', amountFils: 3750000)]));
  await h.repo.saveTxn(Txn(id: 't1', type: TxnType.payment, amountFils: 3000000,
      date: DateTime(2024, 9, 15), accountId: 'a1', contractId: 'c1', installmentId: 'i1', note: 'شيك'));
}

void main() {
  testWidgets('tapping_payment_opens_simple_sheet_prefilled', (t) async {
    final h = await setUpHarness();
    await seed(h);
    await pumpApp(t, h);
    await push(t, const CompanyScreen(companyId: 'co'));
    await t.ensureVisible(find.text('شيك'));
    await t.tap(find.text('شيك'));
    await settle(t);
    expect(find.byKey(const Key('paySave')), findsOneWidget);
    expect(find.byKey(const Key('editTxn')), findsNothing); // not the old big form
    final field = t.widget<TextFormField>(find.byKey(const Key('payAmount')));
    expect(field.controller!.text, '3000.000');
    expect(find.text('شيك'), findsWidgets);
  });

  testWidgets('editing_payment_updates_same_record', (t) async {
    final h = await setUpHarness();
    await seed(h);
    await pumpApp(t, h);
    await push(t, const CompanyScreen(companyId: 'co'));
    await t.ensureVisible(find.text('شيك'));
    await t.tap(find.text('شيك'));
    await settle(t);
    await t.enterText(find.byKey(const Key('payAmount')), '3750');
    await t.tap(find.byKey(const Key('paySave')));
    await settle(t);
    final docs = (await h.db.collection('houses/h/txns').get()).docs;
    expect(docs, hasLength(1));
    expect(docs.single.id, 't1');
    expect(docs.single.data()['amountFils'], 3750000);
    expect(docs.single.data()['installmentId'], 'i1');
  });

  testWidgets('editing_does_not_warn_overpay_against_own_amount', (t) async {
    final h = await setUpHarness();
    await seed(h);
    await pumpApp(t, h);
    await push(t, const CompanyScreen(companyId: 'co'));
    await t.ensureVisible(find.text('شيك'));
    await t.tap(find.text('شيك'));
    await settle(t);
    // due for this edit = 3,750 (its own 3,000 excluded); 3,500 must not warn
    await t.enterText(find.byKey(const Key('payAmount')), '3500');
    await t.tap(find.byKey(const Key('paySave')));
    await settle(t);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('delete_payment_from_sheet', (t) async {
    final h = await setUpHarness();
    await seed(h);
    await pumpApp(t, h);
    await push(t, const CompanyScreen(companyId: 'co'));
    await t.ensureVisible(find.text('شيك'));
    await t.tap(find.text('شيك'));
    await settle(t);
    await t.tap(find.byKey(const Key('payDelete')));
    await settle(t);
    await tapText(t, 'موافق');
    expect((await h.db.collection('houses/h/txns').get()).docs, isEmpty);
  });
}
