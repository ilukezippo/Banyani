import 'ledger.dart';
import 'models.dart';

/// A local notification to show for an upcoming scheduled payment.
class Reminder {
  final int id;
  final DateTime at;
  final int daysBefore; // 3 or 0
  final String installmentId;
  final String companyName;
  final String label;
  final int remainingFils;
  const Reminder(
      {required this.id,
      required this.at,
      required this.daysBefore,
      required this.installmentId,
      required this.companyName,
      required this.label,
      required this.remainingFils});
}

const reminderHour = 9;
const reminderLeadDays = [3, 0];

/// Stable 31-bit id from the installment id and lead time (FNV-1a).
int _stableId(String s, int lead) {
  var h = 0x811c9dc5;
  for (final c in '$s#$lead'.codeUnits) {
    h ^= c;
    h = (h * 0x01000193) & 0x7fffffff;
  }
  return h;
}

/// Reminders 3 days before and on the due day (9:00 local) for every unpaid
/// installment with a due date, skipping cancelled contracts and past times.
List<Reminder> plannedReminders(List<Company> companies, List<Contract> contracts,
    List<Txn> txns, DateTime now) {
  final out = <Reminder>[];
  for (final u in upcoming(contracts, txns, now)) {
    final due = u.installment.dueDate;
    if (due == null) continue;
    final name = companies.where((c) => c.id == u.contract.companyId).firstOrNull?.name ??
        u.contract.title;
    for (final lead in reminderLeadDays) {
      final day = DateTime(due.year, due.month, due.day - lead, reminderHour);
      if (!day.isAfter(now)) continue;
      out.add(Reminder(
        id: _stableId(u.installment.id, lead),
        at: day,
        daysBefore: lead,
        installmentId: u.installment.id,
        companyName: name,
        label: u.installment.label,
        remainingFils: u.remainingFils,
      ));
    }
  }
  return out;
}
