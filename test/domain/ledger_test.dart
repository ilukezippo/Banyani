import 'package:banyani/domain/ledger.dart';
import 'package:banyani/domain/models.dart';
import 'package:flutter_test/flutter_test.dart';

const k = 1000; // 1 KWD in fils
final d = DateTime(2026, 3, 15);

const acc = BankAccount(id: 'a1', name: 'A', openingFils: 10000 * k);
const acc2 = BankAccount(id: 'a2', name: 'B', openingFils: 0);

Contract contract({ContractStatus status = ContractStatus.active}) => Contract(
      id: 'c1',
      companyId: 'co1',
      title: 'Shell',
      valueFils: 20000 * k,
      status: status,
      installments: [
        Installment(
            id: 'i1', label: 'first', amountFils: 7000 * k, dueDate: DateTime(2026, 1, 1)),
        Installment(
            id: 'i2', label: 'second', amountFils: 13000 * k, dueDate: DateTime(2026, 6, 1)),
      ],
    );

var _n = 0;
Txn pay(int kwd,
        {String account = 'a1',
        String? contract = 'c1',
        String? inst,
        String? cat,
        DateTime? date}) =>
    Txn(
        id: 't${_n++}',
        type: TxnType.payment,
        amountFils: kwd * k,
        date: date ?? d,
        accountId: account,
        contractId: contract,
        installmentId: inst,
        categoryId: cat);
Txn dep(int kwd, {String account = 'a1'}) => Txn(
    id: 't${_n++}', type: TxnType.deposit, amountFils: kwd * k, date: d, accountId: account);
Txn xfer(int kwd, String from, String to) => Txn(
    id: 't${_n++}',
    type: TxnType.transfer,
    amountFils: kwd * k,
    date: d,
    accountId: from,
    toAccountId: to);
Txn adj(int fils) => Txn(
    id: 't${_n++}', type: TxnType.adjustment, amountFils: fils, date: d, accountId: 'a1');

void main() {
  test('balance_formula', () {
    final txns = [dep(5000), pay(1000, contract: null, cat: 'k'), xfer(2000, 'a1', 'a2'), adj(-100 * k)];
    expect(accountBalance(acc, txns), 11900 * k);
  });

  test('transfer_in_counts_for_target_account', () {
    expect(accountBalance(acc2, [xfer(2000, 'a1', 'a2')]), 2000 * k);
  });

  test('partial_installment', () {
    final txns = [pay(1000, inst: 'i1'), pay(2000, inst: 'i1')];
    expect(installmentPaid('i1', txns), 3000 * k);
    final up = upcoming([contract()], txns, DateTime(2026, 2, 1));
    expect(up.first.installment.id, 'i1');
    expect(up.first.paidFils, 3000 * k);
    expect(up.first.remainingFils, 4000 * k);
  });

  test('extra_payment_counts_for_contract', () {
    final txns = [pay(500), pay(1000, inst: 'i1')];
    expect(contractPaid(contract(), txns), 1500 * k);
    expect(contractRemaining(contract(), txns), 18500 * k);
  });

  test('edit_payment_recomputes', () {
    final p = pay(1000, inst: 'i1');
    final before = [p];
    final after = [p.copyWith(amountFils: 1500 * k)];
    expect(accountBalance(acc, before), 9000 * k);
    expect(accountBalance(acc, after), 8500 * k);
    expect(installmentPaid('i1', after), 1500 * k);
  });

  test('delete_payment_recomputes', () {
    final p = pay(1000, inst: 'i1');
    expect(contractPaid(contract(), [p]), 1000 * k);
    expect(contractPaid(contract(), []), 0);
    expect(accountBalance(acc, []), 10000 * k);
  });

  test('cancelled_contract_remaining_zero', () {
    final c = contract(status: ContractStatus.cancelled);
    expect(contractRemaining(c, [pay(1000, inst: 'i1')]), 0);
  });

  test('cancelled_contract_paid_kept_in_paidSoFar', () {
    final c = contract(status: ContractStatus.cancelled);
    final s = dashboard([acc], [c], [pay(1000, inst: 'i1')]);
    expect(s.paidSoFarFils, 1000 * k);
    expect(s.owedFils, 0);
  });

  test('cancelled_contract_excluded_from_pct', () {
    final cancelled = contract(status: ContractStatus.cancelled);
    final active = Contract(id: 'c2', companyId: 'co2', title: 'x', valueFils: 10000 * k);
    final s = dashboard([acc], [cancelled, active],
        [pay(5000, contract: 'c1'), pay(2500, contract: 'c2')]);
    expect(s.completionPct, closeTo(0.25, 1e-9));
  });

  test('completed_underpaid_still_owed', () {
    final c = contract(status: ContractStatus.completed);
    expect(contractRemaining(c, [pay(15000)]), 5000 * k);
  });

  test('overpaid_remaining_zero_and_overpaid_reported', () {
    final txns = [pay(21000, account: 'a1')];
    expect(contractRemaining(contract(), txns), 0);
    expect(contractOverpaid(contract(), txns), 1000 * k);
  });

  test('archived_account_excluded_from_cash', () {
    const archived = BankAccount(id: 'a2', name: 'B', openingFils: 999 * k, archived: true);
    final s = dashboard([acc, archived], [], []);
    expect(s.cashFils, 10000 * k);
  });

  test('shortfall_negative_when_owed_exceeds_cash', () {
    final s = dashboard([acc], [contract()], []);
    expect(s.cashFils, 10000 * k);
    expect(s.owedFils, 20000 * k);
    expect(s.shortfallFils, -10000 * k);
  });

  test('paidSoFar_excludes_transfers_deposits_adjustments', () {
    final s = dashboard([acc, acc2], [],
        [dep(100), xfer(50, 'a1', 'a2'), adj(5), pay(10, contract: null, cat: 'k')]);
    expect(s.paidSoFarFils, 10 * k);
  });

  test('pct_zero_when_nothing', () {
    expect(dashboard([], [], []).completionPct, 0);
  });

  test('schedule_gap_reported', () {
    final c = contract().copyWith(valueFils: 21000 * k);
    expect(scheduleGap(c), 1000 * k);
    expect(scheduleGap(contract()), 0);
  });

  test('spend_by_company_and_category', () {
    final contracts = [contract()];
    final txns = [pay(100), pay(50, contract: null, cat: 'k1'), pay(25, contract: null, cat: 'k1')];
    expect(spendByCompany(contracts, txns), {'co1': 100 * k});
    expect(spendByCategory(txns), {'k1': 75 * k});
  });

  test('monthly_spend_buckets', () {
    final txns = [
      pay(10, date: DateTime(2026, 1, 3)),
      pay(20, date: DateTime(2026, 1, 28)),
      pay(5, date: DateTime(2026, 3, 1)),
      dep(999),
    ];
    expect(monthlySpend(txns), {DateTime(2026, 1): 30 * k, DateTime(2026, 3): 5 * k});
  });

  test('upcoming_sorted_overdue_flag', () {
    final c2 = Contract(
        id: 'c2',
        companyId: 'co2',
        title: 'y',
        valueFils: 1000 * k,
        installments: const [Installment(id: 'j1', label: 'no date', amountFils: 1000 * k)]);
    final up = upcoming([contract(), c2], [pay(7000, inst: 'i1')], DateTime(2026, 3, 1));
    // i1 fully paid -> gone; i2 dated before null-dated j1
    expect(up.map((u) => u.installment.id).toList(), ['i2', 'j1']);
    expect(up.first.overdue, false);
    final late = upcoming([contract()], [], DateTime(2026, 3, 1));
    expect(late.first.installment.id, 'i1');
    expect(late.first.overdue, true);
  });

  test('upcoming_excludes_cancelled', () {
    final up = upcoming([contract(status: ContractStatus.cancelled)], [], DateTime(2026, 3, 1));
    expect(up, isEmpty);
  });
}
