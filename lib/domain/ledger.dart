import 'dart:math' as math;

import 'models.dart';

/// All money math. Pure functions; nothing here is stored.

int accountBalance(BankAccount a, List<Txn> txns) {
  var b = a.openingFils;
  for (final t in txns) {
    switch (t.type) {
      case TxnType.deposit:
      case TxnType.adjustment:
        if (t.accountId == a.id) b += t.amountFils;
      case TxnType.payment:
        if (t.accountId == a.id) b -= t.amountFils;
      case TxnType.transfer:
        if (t.accountId == a.id) b -= t.amountFils;
        if (t.toAccountId == a.id) b += t.amountFils;
    }
  }
  return b;
}

Iterable<Txn> _payments(List<Txn> txns) =>
    txns.where((t) => t.type == TxnType.payment);

int installmentPaid(String installmentId, List<Txn> txns) => _payments(txns)
    .where((t) => t.installmentId == installmentId)
    .fold(0, (s, t) => s + t.amountFils);

int contractPaid(Contract c, List<Txn> txns) => _payments(txns)
    .where((t) => t.contractId == c.id)
    .fold(0, (s, t) => s + t.amountFils);

int contractRemaining(Contract c, List<Txn> txns) =>
    c.status == ContractStatus.cancelled
        ? 0
        : math.max(c.valueFils - contractPaid(c, txns), 0);

int contractOverpaid(Contract c, List<Txn> txns) =>
    math.max(contractPaid(c, txns) - c.valueFils, 0);

int scheduleGap(Contract c) =>
    c.valueFils - c.installments.fold(0, (s, i) => s + i.amountFils);

class DashboardStats {
  final int cashFils;
  final int owedFils;
  final int shortfallFils; // cash - owed; negative = short
  final int paidSoFarFils;
  final double completionPct; // 0..1
  const DashboardStats(
      {required this.cashFils,
      required this.owedFils,
      required this.shortfallFils,
      required this.paidSoFarFils,
      required this.completionPct});
}

DashboardStats dashboard(
    List<BankAccount> accounts, List<Contract> contracts, List<Txn> txns) {
  final cash = accounts
      .where((a) => !a.archived)
      .fold(0, (s, a) => s + accountBalance(a, txns));
  final owed = contracts.fold(0, (s, c) => s + contractRemaining(c, txns));
  final paidSoFar = _payments(txns).fold(0, (s, t) => s + t.amountFils);
  final live = contracts.where((c) => c.status != ContractStatus.cancelled);
  final paidLive = live.fold(
      0, (s, c) => s + math.min(contractPaid(c, txns), c.valueFils));
  final owedLive = live.fold(0, (s, c) => s + contractRemaining(c, txns));
  final denom = paidLive + owedLive;
  return DashboardStats(
    cashFils: cash,
    owedFils: owed,
    shortfallFils: cash - owed,
    paidSoFarFils: paidSoFar,
    completionPct: denom == 0 ? 0 : paidLive / denom,
  );
}

/// Payments grouped by the contract's companyId.
Map<String, int> spendByCompany(List<Contract> contracts, List<Txn> txns) {
  final companyOf = {for (final c in contracts) c.id: c.companyId};
  final out = <String, int>{};
  for (final t in _payments(txns)) {
    final co = companyOf[t.contractId];
    if (co != null) out[co] = (out[co] ?? 0) + t.amountFils;
  }
  return out;
}

/// Non-contract payments grouped by categoryId ('' when uncategorized).
Map<String, int> spendByCategory(List<Txn> txns) {
  final out = <String, int>{};
  for (final t in _payments(txns).where((t) => t.contractId == null)) {
    final k = t.categoryId ?? '';
    out[k] = (out[k] ?? 0) + t.amountFils;
  }
  return out;
}

Map<DateTime, int> monthlySpend(List<Txn> txns) {
  final out = <DateTime, int>{};
  for (final t in _payments(txns)) {
    final m = DateTime(t.date.year, t.date.month);
    out[m] = (out[m] ?? 0) + t.amountFils;
  }
  return Map.fromEntries(
      out.entries.toList()..sort((a, b) => a.key.compareTo(b.key)));
}

class UpcomingInstallment {
  final Contract contract;
  final Installment installment;
  final int paidFils;
  final int remainingFils;
  final bool overdue;
  const UpcomingInstallment(
      {required this.contract,
      required this.installment,
      required this.paidFils,
      required this.remainingFils,
      required this.overdue});
}

List<UpcomingInstallment> upcoming(
    List<Contract> contracts, List<Txn> txns, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final out = <UpcomingInstallment>[];
  for (final c in contracts.where((c) => c.status != ContractStatus.cancelled)) {
    for (final i in c.installments) {
      final paid = installmentPaid(i.id, txns);
      final rem = i.amountFils - paid;
      if (rem <= 0) continue;
      out.add(UpcomingInstallment(
          contract: c,
          installment: i,
          paidFils: paid,
          remainingFils: rem,
          overdue: i.dueDate != null && i.dueDate!.isBefore(today)));
    }
  }
  out.sort((a, b) {
    final x = a.installment.dueDate, y = b.installment.dueDate;
    if (x == null && y == null) return 0;
    if (x == null) return 1;
    if (y == null) return -1;
    return x.compareTo(y);
  });
  return out;
}
