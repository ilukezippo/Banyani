import 'package:banyani/app.dart';
import 'package:banyani/data/providers.dart';
import 'package:banyani/domain/models.dart';
import 'package:banyani/domain/reminders.dart';
import 'package:banyani/services/reminder_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

class FakeReminders implements ReminderService {
  List<Reminder>? last;
  int syncs = 0;
  @override
  Future<void> sync(List<Reminder> r, {required String lang}) async {
    syncs++;
    last = r;
  }

  @override
  Future<bool> requestPermission() async => true;
}

Future<FakeReminders> pumpWithFake(WidgetTester t, Harness h) async {
  final fake = FakeReminders();
  t.view.physicalSize = const Size(1080, 2400);
  t.view.devicePixelRatio = 2.5;
  addTearDown(t.view.reset);
  await t.pumpWidget(ProviderScope(overrides: [
    firestoreProvider.overrideWithValue(h.db),
    firebaseAuthProvider.overrideWithValue(h.auth),
    prefsProvider.overrideWithValue(h.prefs),
    reminderServiceProvider.overrideWithValue(fake),
  ], child: const BanyaniApp()));
  await settle(t);
  return fake;
}

void main() {
  testWidgets('reminders_synced_from_house_data', (t) async {
    final h = await setUpHarness();
    final due = DateTime.now().add(const Duration(days: 10));
    await h.repo.saveCompany(const Company(id: 'co', name: 'اليوسفي'));
    await h.repo.saveContract(Contract(id: 'c1', companyId: 'co', title: 'x', valueFils: 1000,
        installments: [Installment(id: 'i1', label: 'التوريد', amountFils: 1000, dueDate: due)]));
    final fake = await pumpWithFake(t, h);
    expect(fake.last, isNotNull);
    expect(fake.last!.map((r) => r.daysBefore), [3, 0]);
  });

  testWidgets('reminders_off_clears_schedule', (t) async {
    final h = await setUpHarness();
    await h.prefs.setBool('reminders', false);
    final due = DateTime.now().add(const Duration(days: 10));
    await h.repo.saveContract(Contract(id: 'c1', companyId: 'co', title: 'x', valueFils: 1000,
        installments: [Installment(id: 'i1', label: 'a', amountFils: 1000, dueDate: due)]));
    final fake = await pumpWithFake(t, h);
    expect(fake.last, isEmpty);
  });
}
