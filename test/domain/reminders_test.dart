import 'package:banyani/domain/models.dart';
import 'package:banyani/domain/reminders.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 9, 21, 0);
  const co = Company(id: 'co', name: 'اليوسفي');
  Contract contract({ContractStatus status = ContractStatus.active}) => Contract(
          id: 'c1', companyId: 'co', title: 'x', valueFils: 3000, status: status, installments: [
        Installment(id: 'i1', label: 'التوريد', amountFils: 1000, dueDate: DateTime(2026, 12, 20)),
        Installment(id: 'i2', label: 'التركيب', amountFils: 1000, dueDate: DateTime(2026, 12, 10)),
        const Installment(id: 'i3', label: 'بدون تاريخ', amountFils: 1000),
      ]);

  test('three_days_before_and_on_the_day_at_9am', () {
    final r = plannedReminders([co], [contract()], [], now);
    final i1 = r.where((x) => x.installmentId == 'i1').toList();
    expect(i1.map((x) => x.at), [DateTime(2026, 12, 17, 9), DateTime(2026, 12, 20, 9)]);
    expect(i1.first.daysBefore, 3);
    expect(i1.last.daysBefore, 0);
    expect(i1.first.companyName, 'اليوسفي');
    expect(i1.first.remainingFils, 1000);
  });

  test('past_times_skipped', () {
    // i2 due tomorrow: "3 days before" already passed, on-the-day stays
    final r = plannedReminders([co], [contract()], [], now);
    expect(r.where((x) => x.installmentId == 'i2').map((x) => x.daysBefore), [0]);
  });

  test('no_date_no_reminder', () {
    final r = plannedReminders([co], [contract()], [], now);
    expect(r.where((x) => x.installmentId == 'i3'), isEmpty);
  });

  test('paid_installment_no_reminder_partial_keeps_remaining', () {
    final txns = [
      Txn(id: 't', type: TxnType.payment, amountFils: 1000, date: now, accountId: 'a',
          contractId: 'c1', installmentId: 'i1'),
      Txn(id: 'u', type: TxnType.payment, amountFils: 400, date: now, accountId: 'a',
          contractId: 'c1', installmentId: 'i2'),
    ];
    final r = plannedReminders([co], [contract()], txns, now);
    expect(r.where((x) => x.installmentId == 'i1'), isEmpty);
    expect(r.singleWhere((x) => x.installmentId == 'i2').remainingFils, 600);
  });

  test('cancelled_contract_no_reminders', () {
    expect(plannedReminders([co], [contract(status: ContractStatus.cancelled)], [], now), isEmpty);
  });

  test('ids_stable_and_unique', () {
    final a = plannedReminders([co], [contract()], [], now);
    final b = plannedReminders([co], [contract()], [], now);
    expect(a.map((x) => x.id), b.map((x) => x.id));
    expect(a.map((x) => x.id).toSet().length, a.length);
  });
}
