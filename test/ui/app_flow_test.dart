import 'package:banyani/domain/models.dart';
import 'package:banyani/ui/accounts/accounts_screen.dart';
import 'package:banyani/ui/contracts/contract_detail.dart';
import 'package:banyani/ui/settings/settings_screen.dart';
import 'package:banyani/ui/txns/txn_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

final d = DateTime(2026, 3, 1);

Future<void> seedContract(Harness h) async {
  await h.repo.saveAccount(const BankAccount(id: 'a1', name: 'الوطني', openingFils: 40000 * k));
  await h.repo.saveAccount(const BankAccount(id: 'a2', name: 'بيتك', openingFils: 0));
  await h.repo.saveCompany(const Company(id: 'co', name: 'شركة البناء'));
  await h.repo.saveContract(Contract(
      id: 'c1',
      companyId: 'co',
      title: 'الهيكل الأسود',
      valueFils: 20000 * k,
      installments: [
        Installment(id: 'i1', label: 'الأولى', amountFils: 7000 * k, dueDate: DateTime(2030)),
        Installment(id: 'i2', label: 'الثانية', amountFils: 13000 * k, dueDate: DateTime(2031)),
      ]));
}

Future<List<Txn>> txns(Harness h) async =>
    (await h.db.collection('houses/h/txns').get())
        .docs
        .map((x) => Txn.fromMap(x.id, x.data()))
        .toList();

void main() {
  // ---- roles ----
  testWidgets('viewer_sees_no_add_buttons', (t) async {
    final h = await setUpHarness(role: Role.viewer);
    await pumpApp(t, h);
    expect(find.text('بيتي'), findsWidgets);
    expect(find.byKey(const Key('addTxnFab')), findsNothing);
    expect(find.text('يشوف بس'), findsOneWidget);
  });

  testWidgets('editor_sees_add_button', (t) async {
    final h = await setUpHarness(role: Role.editor);
    await pumpApp(t, h);
    expect(find.byKey(const Key('addTxnFab')), findsOneWidget);
  });

  // ---- dashboard ----
  testWidgets('empty_house_shows_onboarding_hint', (t) async {
    final h = await setUpHarness();
    await pumpApp(t, h);
    expect(find.byKey(const Key('onboarding')), findsOneWidget);
  });

  testWidgets('dashboard_shows_shortfall_label', (t) async {
    final h = await setUpHarness();
    await h.repo.saveAccount(const BankAccount(id: 'a1', name: 'x', openingFils: 1000 * k));
    await h.repo.saveContract(
        const Contract(id: 'c', companyId: 'co', title: 't', valueFils: 5000 * k));
    await pumpApp(t, h);
    final label = t.widget<Text>(find.byKey(const Key('balanceLabel')));
    expect(label.data, 'ناقصك');
    expect(find.text('4,000.000 د.ك'), findsWidgets);
  });

  testWidgets('dashboard_shows_surplus_label', (t) async {
    final h = await setUpHarness();
    await h.repo.saveAccount(const BankAccount(id: 'a1', name: 'x', openingFils: 9000 * k));
    await h.repo.saveContract(
        const Contract(id: 'c', companyId: 'co', title: 't', valueFils: 5000 * k));
    await pumpApp(t, h);
    expect(t.widget<Text>(find.byKey(const Key('balanceLabel'))).data, 'فايض');
  });

  // ---- transactions ----
  testWidgets('payment_partial_amount_allowed', (t) async {
    final h = await setUpHarness();
    await seedContract(h);
    await pumpApp(t, h);
    await push(t, const TxnForm(initialContractId: 'c1', initialInstallmentId: 'i1', initialAccountId: 'a1'));
    expect(find.byKey(const Key('installmentProgress')), findsOneWidget);
    await t.enterText(find.byType(TextFormField).first, '1000');
    await t.tap(find.byKey(const Key('saveButton')));
    await settle(t);
    final saved = (await txns(h)).single;
    expect(saved.amountFils, 1000 * k);
    expect(saved.installmentId, 'i1');
    expect(saved.contractId, 'c1');
    expect(saved.createdBy, 'u1');
  });

  testWidgets('transfer_same_account_rejected', (t) async {
    final h = await setUpHarness();
    await seedContract(h);
    await pumpApp(t, h);
    await push(t, const TxnForm(initialType: TxnType.transfer, initialAccountId: 'a1'));
    await t.enterText(find.byType(TextFormField).first, '50');
    await t.tap(find.byKey(const Key('toAccountField')));
    await settle(t);
    await t.tap(find.text('الوطني').last);
    await settle(t);
    await t.tap(find.byKey(const Key('saveButton')));
    await settle(t);
    expect(find.text('اختار حساب ثاني'), findsOneWidget);
    expect(await txns(h), isEmpty);
  });

  test('adjustment_from_real_balance', () {
    expect(adjustmentFor(10000 * k, 9850 * k), -150 * k);
    expect(adjustmentFor(0, 500), 500);
  });

  testWidgets('edit_txn_prefills', (t) async {
    final h = await setUpHarness();
    await seedContract(h);
    final p = Txn(
        id: 't1',
        type: TxnType.payment,
        amountFils: 2500 * k,
        date: d,
        accountId: 'a1',
        contractId: 'c1',
        installmentId: 'i1',
        note: 'دفعة أولى');
    await h.repo.saveTxn(p);
    await pumpApp(t, h);
    await push(t, TxnForm(existing: (await txns(h)).single));
    expect(find.text('2500.000'), findsOneWidget);
    expect(find.text('دفعة أولى'), findsOneWidget);
    // progress excludes this txn's own amount while editing
    expect(find.textContaining('مدفوع 0.000 د.ك من 7,000.000 د.ك'), findsOneWidget);
    await t.enterText(find.byType(TextFormField).first, '3000');
    await t.tap(find.byKey(const Key('saveButton')));
    await settle(t);
    final saved = (await txns(h)).single;
    expect(saved.amountFils, 3000 * k);
    expect(saved.note, 'دفعة أولى');
  });

  // ---- contracts ----
  testWidgets('installment_progress_partial', (t) async {
    final h = await setUpHarness();
    await seedContract(h);
    await h.repo.saveTxn(Txn(
        id: 't1', type: TxnType.payment, amountFils: 1000 * k, date: d,
        accountId: 'a1', contractId: 'c1', installmentId: 'i1'));
    await pumpApp(t, h);
    await push(t, const ContractDetail(contractId: 'c1'));
    final txt = t.widget<Text>(find.byKey(const Key('instProgress_i1'))).data!;
    expect(txt, contains('1,000.000'));
    expect(txt, contains('6,000.000'));
  });

  testWidgets('schedule_gap_warning_shown', (t) async {
    final h = await setUpHarness();
    await seedContract(h);
    final c = Contract.fromMap('c1', (await h.db.doc('houses/h/contracts/c1').get()).data()!);
    await h.repo.saveContract(c.copyWith(valueFils: 21000 * k));
    await pumpApp(t, h);
    await push(t, const ContractDetail(contractId: 'c1'));
    expect(find.byKey(const Key('gapWarning')), findsOneWidget);
  });

  testWidgets('cancel_contract_confirm_dialog', (t) async {
    final h = await setUpHarness();
    await seedContract(h);
    await pumpApp(t, h);
    await push(t, const ContractDetail(contractId: 'c1'));
    await t.tap(find.byKey(const Key('contractMenu')));
    await settle(t);
    await tapText(t, 'إلغاء العقد');
    expect(find.byType(AlertDialog), findsOneWidget);
    await tapText(t, 'إلغاء العقد');
    final c = Contract.fromMap('c1', (await h.db.doc('houses/h/contracts/c1').get()).data()!);
    expect(c.status, ContractStatus.cancelled);
  });

  // ---- settings ----
  testWidgets('default_locale_ar_rtl', (t) async {
    final h = await setUpHarness();
    await pumpApp(t, h);
    final dir = Directionality.of(t.element(find.byType(NavigationBar)));
    expect(dir, TextDirection.rtl);
    expect(find.text('الرئيسية'), findsOneWidget);
  });

  testWidgets('switch_to_en_ltr', (t) async {
    final h = await setUpHarness();
    await pumpApp(t, h);
    await tapText(t, 'الإعدادات');
    await tapText(t, 'EN');
    expect(Directionality.of(t.element(find.byType(NavigationBar))), TextDirection.ltr);
    expect(find.text('Home'), findsOneWidget);
    expect(h.prefs.getString('lang'), 'en');
  });

  testWidgets('dark_mode_toggle_persists', (t) async {
    final h = await setUpHarness();
    await pumpApp(t, h);
    await tapText(t, 'الإعدادات');
    await tapText(t, 'داكن');
    expect(h.prefs.getString('theme'), 'dark');
    expect(Theme.of(t.element(find.byType(NavigationBar))).brightness, Brightness.dark);
  });

  testWidgets('categories_crud', (t) async {
    final h = await setUpHarness();
    await pumpApp(t, h);
    await push(t, const CategoriesScreen());
    expect(find.text('كهرباء'), findsOneWidget);
    await t.tap(find.byKey(const Key('addCategory')));
    await settle(t);
    await t.enterText(find.byType(TextField).last, 'نجارة');
    await tapText(t, 'حفظ');
    expect(find.text('نجارة'), findsOneWidget);
  });

  testWidgets('category_in_use_not_deleted', (t) async {
    final h = await setUpHarness();
    await seedContract(h);
    await h.repo.saveTxn(Txn(
        id: 't1', type: TxnType.payment, amountFils: 5, date: d, accountId: 'a1',
        categoryId: 'كهرباء'));
    await pumpApp(t, h);
    await push(t, const CategoriesScreen());
    await t.tap(find.descendant(
        of: find.ancestor(of: find.text('كهرباء'), matching: find.byType(ListTile)),
        matching: find.byIcon(Icons.delete_outline)));
    await settle(t);
    await tapText(t, 'تمام');
    expect(find.text('ما ينحذف لأنه مستخدم'), findsOneWidget);
    expect((await h.db.doc('houses/h/categories/كهرباء').get()).exists, isTrue);
  });

  testWidgets('new_contract_button_visible_under_company', (t) async {
    final h = await setUpHarness();
    await h.repo.saveCompany(const Company(id: 'co', name: 'شركو اكسينا'));
    await pumpApp(t, h);
    await tapText(t, 'العقود');
    expect(find.byKey(const Key('newContract_co')), findsOneWidget);
    await t.tap(find.byKey(const Key('newContract_co')));
    await settle(t);
    expect(find.byKey(const Key('contractTitle')), findsOneWidget);
  });

  testWidgets('viewer_has_no_new_contract_button', (t) async {
    final h = await setUpHarness(role: Role.viewer);
    await h.db.doc('houses/h/companies/co').set({'name': 'x'});
    await pumpApp(t, h);
    await tapText(t, 'العقود');
    expect(find.byKey(const Key('newContract_co')), findsNothing);
  });
}
