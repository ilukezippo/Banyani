import 'package:banyani/domain/models.dart';
import 'package:banyani/ui/company/company_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

void main() {
  testWidgets('other_expense_opens_on_category_not_contract', (t) async {
    final h = await setUpHarness();
    await pumpApp(t, h);
    await t.ensureVisible(find.text('مصروف آخر (غير مرتبط بشركة)'));
    await t.tap(find.text('مصروف آخر (غير مرتبط بشركة)'));
    await settle(t);
    expect(find.byKey(const Key('categoryField')), findsOneWidget);
  });

  testWidgets('cancelled_company_installments_do_not_show_remaining', (t) async {
    final h = await setUpHarness();
    await h.repo.saveAccount(const BankAccount(id: 'a1', name: 'x', openingFils: 10000));
    await h.repo.saveCompany(const Company(id: 'co', name: 'x'));
    await h.repo.saveContract(const Contract(id: 'c1', companyId: 'co', title: 'x', valueFils: 1000,
        status: ContractStatus.cancelled,
        installments: [Installment(id: 'i1', label: 'a', amountFils: 1000)]));
    await h.repo.saveTxn(Txn(id: 't', type: TxnType.payment, amountFils: 400, date: DateTime(2026),
        accountId: 'a1', contractId: 'c1', installmentId: 'i1'));
    await pumpApp(t, h);
    await push(t, const CompanyScreen(companyId: 'co'));
    expect(find.textContaining('والمتبقي'), findsNothing);
  });

  testWidgets('pending_invite_visible_to_user_who_already_has_a_house', (t) async {
    final h = await setUpHarness(); // user already inside house 'h'
    await h.db.doc('invites/x_me@x.com').set({
      'houseId': 'x', 'houseName': 'بيت أخي', 'email': 'me@x.com',
      'role': 'editor', 'invitedBy': 'u9', 'status': 'pending',
    });
    await pumpApp(t, h);
    expect(find.byKey(const Key('inviteBanner')), findsOneWidget);
  });

  testWidgets('removing_paid_installment_row_warns', (t) async {
    final h = await setUpHarness();
    await h.repo.saveAccount(const BankAccount(id: 'a1', name: 'x', openingFils: 10000));
    await h.repo.saveCompany(const Company(id: 'co', name: 'x'));
    await h.repo.saveContract(const Contract(id: 'c1', companyId: 'co', title: 'x', valueFils: 1000,
        installments: [Installment(id: 'i1', label: 'a', amountFils: 1000)]));
    await h.repo.saveTxn(Txn(id: 't', type: TxnType.payment, amountFils: 400, date: DateTime(2026),
        accountId: 'a1', contractId: 'c1', installmentId: 'i1'));
    await pumpApp(t, h);
    await push(t, const CompanyScreen(companyId: 'co'));
    await t.tap(find.byKey(const Key('editCompany')));
    await settle(t);
    await t.tap(find.byIcon(Icons.close).first);
    await settle(t);
    expect(find.byType(AlertDialog), findsOneWidget);
  });

  testWidgets('paying_more_than_due_asks_to_confirm', (t) async {
    final h = await setUpHarness();
    await h.repo.saveAccount(const BankAccount(id: 'a1', name: 'x', openingFils: 10000000));
    await h.repo.saveCompany(const Company(id: 'co', name: 'x'));
    await h.repo.saveContract(const Contract(id: 'c1', companyId: 'co', title: 'x', valueFils: 1000000,
        installments: [Installment(id: 'i1', label: 'a', amountFils: 1000000)]));
    await pumpApp(t, h);
    await push(t, const CompanyScreen(companyId: 'co'));
    await t.tap(find.byKey(const Key('pay_i1')));
    await settle(t);
    await t.enterText(find.byKey(const Key('payAmount')), '10000'); // typo: extra zero
    await t.tap(find.byKey(const Key('paySave')));
    await settle(t);
    expect(find.byType(AlertDialog), findsOneWidget);
  });

  testWidgets('company_progress_bar_spans_card', (t) async {
    final h = await setUpHarness();
    await h.repo.saveCompany(const Company(id: 'co', name: 'x'));
    await h.repo.saveContract(const Contract(id: 'c1', companyId: 'co', title: 'x', valueFils: 1000,
        installments: [Installment(id: 'i1', label: 'a', amountFils: 1000)]));
    await pumpApp(t, h);
    await push(t, const CompanyScreen(companyId: 'co'));
    final bar = t.getSize(find.byKey(const Key('companyProgress')));
    final screen = t.view.physicalSize / t.view.devicePixelRatio;
    expect(bar.width, greaterThan(screen.width * 0.7));
  });
}
