import 'package:banyani/data/firebase_init.dart';
import 'package:banyani/data/house_repo.dart';
import 'package:banyani/domain/models.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FakeFirebaseFirestore db;
  late HouseRepo repo;
  final d = DateTime(2026, 12, 1);

  setUp(() {
    db = FakeFirebaseFirestore();
    repo = HouseRepo(db, 'h1', const Actor('u1', 'a@b.com'), clock: () => d);
  });

  Future<List<AuditEntry>> audit() async =>
      (await db.collection('houses/h1/audit').get())
          .docs
          .map((x) => AuditEntry.fromMap(x.id, x.data()))
          .toList();

  test('upsert_writes_audit', () async {
    await repo.saveAccount(
        const BankAccount(id: 'a1', name: 'الوطني', openingFils: 1000));
    final a = await audit();
    expect(a, hasLength(1));
    expect(a.single.action, 'create');
    expect(a.single.uid, 'u1');
  });

  test('edit_amount_audit_summary', () async {
    final t = Txn(
        id: 't1',
        type: TxnType.payment,
        amountFils: 500000,
        date: d,
        accountId: 'a1',
        categoryId: 'k');
    await repo.saveTxn(t);
    await repo.saveTxn(t.copyWith(amountFils: 650000));
    final upd = (await audit()).firstWhere((e) => e.action == 'update');
    expect(upd.summary, contains('500.000'));
    expect(upd.summary, contains('650.000'));
  });

  test('txn_stamps_creator_and_editor', () async {
    final t = Txn(
        id: 't1', type: TxnType.deposit, amountFils: 5, date: d, accountId: 'a1');
    await repo.saveTxn(t);
    final other = HouseRepo(db, 'h1', const Actor('u2', 'c@d.com'), clock: () => d);
    await other.saveTxn(t.copyWith(amountFils: 6));
    final saved = Txn.fromMap('t1', (await db.doc('houses/h1/txns/t1').get()).data()!);
    expect(saved.createdBy, 'u1');
    expect(saved.updatedBy, 'u2');
  });

  test('delete_account_with_txns_refused', () async {
    await repo.saveAccount(const BankAccount(id: 'a1', name: 'x', openingFils: 0));
    await repo.saveTxn(Txn(
        id: 't1', type: TxnType.deposit, amountFils: 5, date: d, accountId: 'a1'));
    expect(() => repo.deleteAccount('a1'), throwsStateError);
  });

  test('delete_company_with_contracts_refused', () async {
    await repo.saveCompany(const Company(id: 'co', name: 'x'));
    await repo.saveContract(
        const Contract(id: 'c', companyId: 'co', title: 't', valueFils: 1));
    expect(() => repo.deleteCompany('co'), throwsStateError);
  });

  test('delete_installment_with_payments_unlinks_to_extra', () async {
    const c = Contract(id: 'c', companyId: 'co', title: 't', valueFils: 10, installments: [
      Installment(id: 'i1', label: 'a', amountFils: 10),
    ]);
    await repo.saveContract(c);
    await repo.saveTxn(Txn(
        id: 't1',
        type: TxnType.payment,
        amountFils: 4,
        date: d,
        accountId: 'a1',
        contractId: 'c',
        installmentId: 'i1'));
    await repo.saveContract(c.copyWith(installments: []));
    final saved = (await db.doc('houses/h1/txns/t1').get()).data()!;
    expect(saved['contractId'], 'c');
    expect(saved['installmentId'], isNull);
  });

  test('offline_persistence_enabled', () {
    expect(firestoreSettings().persistenceEnabled, isTrue);
  });
}
