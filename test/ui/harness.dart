import 'package:banyani/app.dart';
import 'package:banyani/data/house_repo.dart';
import 'package:banyani/data/houses_repo.dart';
import 'package:banyani/data/providers.dart';
import 'package:banyani/domain/models.dart';
import 'package:banyani/services/reminder_service.dart';
import 'package:banyani/services/update_check.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

const k = 1000;

class Harness {
  final FakeFirebaseFirestore db;
  final SharedPreferences prefs;
  final MockFirebaseAuth auth;
  final String houseId;
  Harness(this.db, this.prefs, this.auth, this.houseId);

  HouseRepo get repo => HouseRepo(db, houseId, const Actor('u1', 'me@x.com'));
}

/// Builds a signed-in user 'u1' (me@x.com) with house 'h' where u1 has [role].
Future<Harness> setUpHarness(
    {Role role = Role.owner, String lang = 'ar', bool verified = true, bool withHouse = true}) async {
  await initializeDateFormatting('ar');
  await initializeDateFormatting('en');
  SharedPreferences.setMockInitialValues(
      {if (withHouse) 'selectedHouse': 'h', 'lang': lang});
  final prefs = await SharedPreferences.getInstance();
  final db = FakeFirebaseFirestore();
  final members = role == Role.owner
      ? {'u1': 'owner'}
      : {'u0': 'owner', 'u1': role.name};
  await db.doc('houses/h').set({
    'name': 'بيتي',
    'ownerUid': role == Role.owner ? 'u1' : 'u0',
    'members': members,
    'memberEmails': {for (final u in members.keys) u: '$u@x.com'},
    'memberUids': members.keys.toList(),
  });
  for (final c in defaultCategories) {
    await db.collection('houses/h/categories').doc(c).set({'name': c});
  }
  final auth = MockFirebaseAuth(
      signedIn: true, mockUser: MockUser(uid: 'u1', email: 'me@x.com', isEmailVerified: verified));
  return Harness(db, prefs, auth, 'h');
}

Future<void> pumpApp(WidgetTester tester, Harness h,
    {Widget? home, UpdateInfo? update}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      firestoreProvider.overrideWithValue(h.db),
      firebaseAuthProvider.overrideWithValue(h.auth),
      prefsProvider.overrideWithValue(h.prefs),
      reminderServiceProvider.overrideWithValue(NoopReminderService()),
      appVersionProvider.overrideWith((ref) async => '0.6.1'),
      updateProvider.overrideWith((ref) async => update),
    ],
    child: const BanyaniApp(),
  ));
  await settle(tester);
}

/// pumpAndSettle with a cap (progress indicators animate forever).
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Pushes [page] on top of the running app.
Future<void> push(WidgetTester tester, Widget page) async {
  final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
  nav.push(MaterialPageRoute(builder: (_) => page));
  await settle(tester);
}

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text).last);
  await tester.tap(find.text(text).last);
  await settle(tester);
}
