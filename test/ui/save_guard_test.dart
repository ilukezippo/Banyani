import 'dart:async';

import 'package:banyani/domain/models.dart';
import 'package:banyani/ui/common.dart';
import 'package:banyani/ui/txns/txn_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

void main() {
  testWidgets('double_tap_save_creates_one_payment', (t) async {
    final h = await setUpHarness();
    await h.repo.saveAccount(const BankAccount(id: 'a1', name: 'الوطني', openingFils: 1000 * k));
    await pumpApp(t, h);
    await push(t, const TxnForm(initialType: TxnType.deposit, initialAccountId: 'a1'));
    await t.enterText(find.byType(TextFormField).first, '50');
    await t.tap(find.byKey(const Key('saveButton')));
    await t.tap(find.byKey(const Key('saveButton')), warnIfMissed: false);
    await settle(t);
    expect((await h.db.collection('houses/h/txns').get()).docs, hasLength(1));
  });

  testWidgets('offline_save_does_not_hang', (t) async {
    late bool result;
    await t.pumpWidget(MaterialApp(home: Builder(builder: (c) {
      return TextButton(
        onPressed: () async {
          // A write that never gets server confirmation (offline).
          result = await guarded(c, () => Completer<void>().future);
        },
        child: const Text('go'),
      );
    })));
    await t.tap(find.text('go'));
    await t.pump(const Duration(seconds: 5));
    expect(result, isTrue);
  });

  testWidgets('stale_installment_link_does_not_crash', (t) async {
    final h = await setUpHarness();
    await h.repo.saveAccount(const BankAccount(id: 'a1', name: 'الوطني', openingFils: 1000 * k));
    await h.repo.saveContract(const Contract(id: 'c1', companyId: 'co', title: 'T', valueFils: 10 * k));
    // Payment points at an installment that no longer exists on the contract.
    await h.db.doc('houses/h/txns/t1').set(Txn(
            id: 't1', type: TxnType.payment, amountFils: 5 * k, date: DateTime(2026),
            accountId: 'a1', contractId: 'c1', installmentId: 'gone')
        .toMap());
    await pumpApp(t, h);
    final txn = Txn.fromMap('t1', (await h.db.doc('houses/h/txns/t1').get()).data()!);
    await push(t, TxnForm(existing: txn));
    expect(t.takeException(), isNull);
    expect(find.byKey(const Key('installmentField')), findsOneWidget);
  });

  testWidgets('malformed_doc_does_not_block_house', (t) async {
    final h = await setUpHarness();
    await h.repo.saveAccount(const BankAccount(id: 'a1', name: 'الوطني', openingFils: 1000 * k));
    await h.db.doc('houses/h/txns/bad').set({'type': 'payment', 'amountFils': 'oops'});
    await pumpApp(t, h);
    expect(find.byKey(const Key('balanceLabel')), findsOneWidget);
  });
}
