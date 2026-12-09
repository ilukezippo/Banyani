import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/ledger.dart';
import '../domain/reminders.dart';
import '../domain/models.dart';
import 'auth_repo.dart';
import 'house_repo.dart';
import 'houses_repo.dart';

// ---- roots (overridden in tests) ----
final firestoreProvider =
    Provider<FirebaseFirestore>((ref) => FirebaseFirestore.instance);
final firebaseAuthProvider =
    Provider<FirebaseAuth>((ref) => FirebaseAuth.instance);
final prefsProvider = Provider<SharedPreferences>(
    (ref) => throw UnimplementedError('override prefsProvider'));
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final authRepoProvider =
    Provider<AuthRepo>((ref) => AuthRepo(ref.watch(firebaseAuthProvider)));

final authUserProvider = StreamProvider<User?>(
    (ref) => ref.watch(authRepoProvider).user);

/// The signed-in user as an [Actor]; null when signed out.
final actorProvider = Provider<Actor?>((ref) {
  final u = ref.watch(authUserProvider).value;
  if (u == null) return null;
  return Actor(u.uid, normEmail(u.email ?? ''));
});

// ---- houses ----
final housesRepoProvider = Provider<HousesRepo?>((ref) {
  final a = ref.watch(actorProvider);
  return a == null ? null : HousesRepo(ref.watch(firestoreProvider), a);
});
final inviteRepoProvider = Provider<InviteRepo?>((ref) {
  final a = ref.watch(actorProvider);
  return a == null ? null : InviteRepo(ref.watch(firestoreProvider), a);
});
final myHousesProvider = StreamProvider<List<House>>((ref) {
  final r = ref.watch(housesRepoProvider);
  return r == null ? Stream.value(const []) : r.watchMyHouses();
});
final emailVerifiedProvider = Provider<bool>(
    (ref) => ref.watch(authUserProvider).value?.emailVerified ?? false);

/// Invites are only visible once the email is verified (rules enforce it).
final myInvitesProvider = StreamProvider<List<Invite>>((ref) {
  final r = ref.watch(inviteRepoProvider);
  if (r == null || !ref.watch(emailVerifiedProvider)) return Stream.value(const []);
  return r.mine();
});

class SelectedHouse extends Notifier<String?> {
  static const _key = 'selectedHouse';
  @override
  String? build() => ref.watch(prefsProvider).getString(_key);
  void select(String? id) {
    final p = ref.read(prefsProvider);
    id == null ? p.remove(_key) : p.setString(_key, id);
    state = id;
  }
}

final selectedHouseIdProvider =
    NotifierProvider<SelectedHouse, String?>(SelectedHouse.new);

/// The selected house, only if the user is still a member of it.
final currentHouseProvider = Provider<House?>((ref) {
  final id = ref.watch(selectedHouseIdProvider);
  final houses = ref.watch(myHousesProvider).value ?? const [];
  for (final h in houses) {
    if (h.id == id) return h;
  }
  return null;
});

final myRoleProvider = Provider<Role?>((ref) {
  final h = ref.watch(currentHouseProvider);
  final a = ref.watch(actorProvider);
  if (h == null || a == null) return null;
  return h.roleOf(a.uid);
});
final canWriteProvider =
    Provider<bool>((ref) => ref.watch(myRoleProvider)?.canWrite ?? false);

final houseRepoProvider = Provider<HouseRepo?>((ref) {
  final h = ref.watch(currentHouseProvider);
  final a = ref.watch(actorProvider);
  if (h == null || a == null) return null;
  return HouseRepo(ref.watch(firestoreProvider), h.id, a,
      clock: ref.watch(clockProvider));
});

StreamProvider<List<T>> _houseStream<T>(
        Stream<List<T>> Function(HouseRepo r) f) =>
    StreamProvider<List<T>>((ref) {
      final r = ref.watch(houseRepoProvider);
      return r == null ? Stream.value(<T>[]) : f(r);
    });

final accountsProvider = _houseStream((r) => r.watchAccounts());
final txnsProvider = _houseStream((r) => r.watchTxns());
final companiesProvider = _houseStream((r) => r.watchCompanies());
final contractsProvider = _houseStream((r) => r.watchContracts());
final categoriesProvider = _houseStream((r) => r.watchCategories());
final auditProvider = _houseStream((r) => r.watchAudit());

/// Convenience: all house data loaded (or null while loading).
class HouseData {
  final List<BankAccount> accounts;
  final List<Txn> txns;
  final List<Company> companies;
  final List<Contract> contracts;
  final List<Category> categories;
  const HouseData(
      this.accounts, this.txns, this.companies, this.contracts, this.categories);

  BankAccount? account(String? id) =>
      accounts.where((a) => a.id == id).firstOrNull;
  Company? company(String? id) =>
      companies.where((c) => c.id == id).firstOrNull;
  Contract? contract(String? id) =>
      contracts.where((c) => c.id == id).firstOrNull;
  Category? category(String? id) =>
      categories.where((c) => c.id == id).firstOrNull;
}

final houseDataProvider = Provider<HouseData?>((ref) {
  final a = ref.watch(accountsProvider).value;
  final t = ref.watch(txnsProvider).value;
  final co = ref.watch(companiesProvider).value;
  final c = ref.watch(contractsProvider).value;
  final k = ref.watch(categoriesProvider).value;
  if (a == null || t == null || co == null || c == null || k == null) {
    return null;
  }
  return HouseData(a, t, co, c, k);
});

final dashboardProvider = Provider<DashboardStats?>((ref) {
  final d = ref.watch(houseDataProvider);
  return d == null ? null : dashboard(d.accounts, d.contracts, d.txns);
});

// ---- app settings ----
class AppSettings {
  final Locale locale;
  final ThemeMode themeMode;
  const AppSettings(this.locale, this.themeMode);
}

class SettingsNotifier extends Notifier<AppSettings> {
  @override
  AppSettings build() {
    final p = ref.watch(prefsProvider);
    return AppSettings(
      Locale(p.getString('lang') ?? 'ar'),
      ThemeMode.values.byName(p.getString('theme') ?? 'system'),
    );
  }

  void setLang(String lang) {
    ref.read(prefsProvider).setString('lang', lang);
    state = AppSettings(Locale(lang), state.themeMode);
  }

  void setTheme(ThemeMode m) {
    ref.read(prefsProvider).setString('theme', m.name);
    state = AppSettings(state.locale, m);
  }
}

final settingsProvider =
    NotifierProvider<SettingsNotifier, AppSettings>(SettingsNotifier.new);

// ---- payment reminders ----
class RemindersEnabled extends Notifier<bool> {
  @override
  bool build() => ref.watch(prefsProvider).getBool('reminders') ?? true;
  void set(bool v) {
    ref.read(prefsProvider).setBool('reminders', v);
    state = v;
  }
}

final remindersEnabledProvider =
    NotifierProvider<RemindersEnabled, bool>(RemindersEnabled.new);

/// What should be scheduled right now (null while data is loading).
final plannedRemindersProvider = Provider<List<Reminder>?>((ref) {
  final d = ref.watch(houseDataProvider);
  if (d == null) return null;
  if (!ref.watch(remindersEnabledProvider)) return const [];
  return plannedReminders(d.companies, d.contracts, d.txns, ref.watch(clockProvider)());
});
