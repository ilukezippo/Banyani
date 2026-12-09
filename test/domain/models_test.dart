import 'package:banyani/domain/models.dart';
import 'package:flutter_test/flutter_test.dart';

final d = DateTime(2026, 12, 9);

void main() {
  test('round_trip_house', () {
    final h = House(
        id: 'h1',
        name: 'بيتي',
        ownerUid: 'u1',
        members: {'u1': Role.owner, 'u2': Role.viewer},
        memberEmails: {'u1': 'a@b.com', 'u2': 'c@d.com'});
    expect(House.fromMap('h1', h.toMap()), h);
  });
  test('round_trip_account', () {
    const a = BankAccount(
        id: 'a1', name: 'الوطني', bank: 'NBK', openingFils: 5000, notes: 'x');
    expect(BankAccount.fromMap('a1', a.toMap()), a);
  });
  test('round_trip_txn', () {
    final t = Txn(
        id: 't1',
        type: TxnType.payment,
        amountFils: 1000,
        date: d,
        accountId: 'a1',
        contractId: 'c1',
        installmentId: 'i1',
        note: 'n',
        createdBy: 'u1',
        createdAt: d,
        updatedBy: 'u1',
        updatedAt: d);
    expect(Txn.fromMap('t1', t.toMap()), t);
  });
  test('round_trip_contract', () {
    final c = Contract(
        id: 'c1',
        companyId: 'co1',
        title: 'الهيكل',
        valueFils: 20000000,
        status: ContractStatus.active,
        installments: [
          Installment(id: 'i1', label: 'أولى', amountFils: 7000000, dueDate: d),
          const Installment(
              id: 'i2', label: 'ثانية', amountFils: 13000000, stage: 'السقف'),
        ]);
    expect(Contract.fromMap('c1', c.toMap()), c);
  });
  test('round_trip_company_category_audit_invite', () {
    const co = Company(id: 'co1', name: 'شركة', kind: 'مقاول', phone: '9');
    expect(Company.fromMap('co1', co.toMap()), co);
    const cat = Category(id: 'k1', name: 'كهرباء');
    expect(Category.fromMap('k1', cat.toMap()), cat);
    final au = AuditEntry(
        id: 'x',
        uid: 'u1',
        userEmail: 'a@b.com',
        action: 'update',
        entity: 'txn',
        entityId: 't1',
        summary: 's',
        at: d);
    expect(AuditEntry.fromMap('x', au.toMap()), au);
    const inv = Invite(
        id: 'v',
        houseId: 'h1',
        houseName: 'بيتي',
        email: 'a@b.com',
        role: Role.editor,
        invitedBy: 'u1',
        status: InviteStatus.pending);
    expect(Invite.fromMap('v', inv.toMap()), inv);
  });
  test('txn_validation', () {
    expect(
        () => Txn(
            id: 't',
            type: TxnType.payment,
            amountFils: 0,
            date: d,
            accountId: 'a'),
        throwsArgumentError);
    expect(
        () => Txn(
            id: 't',
            type: TxnType.transfer,
            amountFils: 5,
            date: d,
            accountId: 'a',
            toAccountId: 'a'),
        throwsArgumentError);
    // adjustment may be negative but not zero
    expect(
        Txn(
                id: 't',
                type: TxnType.adjustment,
                amountFils: -5,
                date: d,
                accountId: 'a')
            .amountFils,
        -5);
  });
  test('invite_email_normalized', () {
    const inv = Invite(
        id: 'v',
        houseId: 'h',
        houseName: 'n',
        email: ' Ahmad@Gmail.com ',
        role: Role.viewer,
        invitedBy: 'u',
        status: InviteStatus.pending);
    expect(inv.toMap()['email'], 'ahmad@gmail.com');
  });
}
