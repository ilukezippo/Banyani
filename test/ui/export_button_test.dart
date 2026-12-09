import 'dart:typed_data';

import 'package:banyani/app.dart';
import 'package:banyani/data/providers.dart';
import 'package:banyani/services/reminder_service.dart';
import 'package:banyani/services/share_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

void main() {
  testWidgets('export_button_shares_xlsx', (t) async {
    final h = await setUpHarness();
    Uint8List? bytes;
    String? name;
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.5;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(overrides: [
      firestoreProvider.overrideWithValue(h.db),
      firebaseAuthProvider.overrideWithValue(h.auth),
      prefsProvider.overrideWithValue(h.prefs),
      reminderServiceProvider.overrideWithValue(NoopReminderService()),
      shareFileProvider.overrideWithValue((b, n) async {
        bytes = b;
        name = n;
      }),
    ], child: const BanyaniApp()));
    await settle(t);
    await tapText(t, 'الإعدادات');
    await t.ensureVisible(find.byKey(const Key('exportExcel')));
    await t.tap(find.byKey(const Key('exportExcel')));
    await settle(t);
    expect(bytes, isNotNull);
    expect(bytes!.length, greaterThan(1000));
    expect(name, endsWith('.xlsx'));
    expect(name, contains('بيتي'));
  });
}
