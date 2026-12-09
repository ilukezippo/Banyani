# Banyani (House-Build Finance) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A Flutter app (Android + web) where users sign in with email/password, track a house build's bank accounts, payments, contractors and contract installments, share a house with family by role, and see a full statistics dashboard.

**Architecture:** All money math lives in pure Dart functions (`lib/domain/ledger.dart`) that derive every balance and total from stored transactions — nothing computed is ever stored. Firestore holds one document tree per house; security rules enforce membership and roles. Riverpod streams Firestore data into the UI.

**Tech Stack:** Flutter 3.x stable, Dart 3, firebase_core, firebase_auth, cloud_firestore (offline persistence on), flutter_riverpod, go_router, fl_chart, intl, flutter_localizations (ARB), uuid. Rules tests: `@firebase/rules-unit-testing` + Firebase emulator (Node).

**Spec:** `docs/2026-12-09-house-build-finance-design.md`

## Global Constraints

- Currency KWD only, 3 decimals. Store every amount as `int` fils (1 KWD = 1000 fils). Never use `double` for money.
- Display: `12,500.000 د.ك` (Arabic) / `KWD 12,500.000` (English).
- UI languages: Arabic (RTL, default) and English. Light and dark themes.
- Firebase Spark (free) plan only: no Cloud Functions, no Storage.
- No stored balances/totals: all derived via `ledger.dart`.
- Every write records `createdBy`, `createdAt`, `updatedBy`, `updatedAt` and appends an audit entry.
- Roles: `owner`, `editor`, `viewer`. Viewer can never write (rules + hidden UI).
- Emails are stored and compared lowercased and trimmed.
- Working name "بنياني / Banyani"; app id `com.ilukezippo.banyani`.

## Review Focus

1. Editing or deleting a payment linked to an installment → installment paid/remaining and account balance update immediately (Task 3 tests `edit_payment_recomputes`, `delete_payment_recomputes`).
2. Cancelling a contract that has partial payments → its remaining drops to 0, paid amounts stay in history and in "paid so far", excluded from completion % (Task 3 `cancelled_contract_*`).
3. Amount input with Arabic-Indic digits (`١٬٠٠٠٫٥`), commas, or more than 3 decimals → parsed exactly or rejected, never rounded silently (Task 1 `parseFils_*`).
4. A viewer, or a signed-in non-member, attempts any write/read on a house → denied (Task 5 rules tests).
5. Invite sent to `Ahmad@Gmail.com`, user signs up as `ahmad@gmail.com` → invite appears (Task 6 `invite_email_case_insensitive`).

---

### Task 1: Project scaffold and money type

**Files:**
- Create: Flutter project at repo root (`flutter create --org com.ilukezippo --project-name banyani --platforms android,web .`)
- Create: `lib/core/money.dart`
- Test: `test/core/money_test.dart`

**Interfaces:**
- Produces: `int parseFils(String input)` (throws `FormatException`); `String formatFils(int fils, {required String locale})`.

- [ ] **Step 1: Write failing tests**

```dart
test('parseFils_plain', () => expect(parseFils('1000'), 1000000));
test('parseFils_decimals', () => expect(parseFils('12,500.250'), 12500250));
test('parseFils_arabic_digits', () => expect(parseFils('١٬٠٠٠٫٥'), 1000500));
test('parseFils_too_many_decimals', () => expect(() => parseFils('1.2345'), throwsFormatException));
test('parseFils_negative_rejected', () => expect(() => parseFils('-5'), throwsFormatException));
test('formatFils_ar', () => expect(formatFils(12500000, locale: 'ar'), '12,500.000 د.ك'));
test('formatFils_en', () => expect(formatFils(12500000, locale: 'en'), 'KWD 12,500.000'));
```

- [ ] **Step 2: Run `flutter test test/core/money_test.dart`** — expect FAIL (undefined).
- [ ] **Step 3: Implement** — normalize Arabic-Indic digits (U+0660–0669) and separators `٬` `٫`, strip commas, integer arithmetic only.
- [ ] **Step 4: Run tests** — expect PASS. Also `flutter analyze` — no issues.
- [ ] **Step 5: Commit** `feat: scaffold project and fils money type`

### Task 2: Domain models

**Files:**
- Create: `lib/domain/models.dart`
- Test: `test/domain/models_test.dart`

**Interfaces:**
- Produces (all immutable, with `toMap()` / `fromMap(String id, Map)` and `copyWith`):
  - `enum Role { owner, editor, viewer }`
  - `House { id, name, ownerUid, Map<String, Role> members, Map<String,String> memberEmails }`
  - `BankAccount { id, name, bank?, openingFils, notes?, archived }`
  - `enum TxnType { payment, deposit, transfer, adjustment }`
  - `Txn { id, type, amountFils (adjustment may be negative; others > 0), date, accountId, toAccountId? (transfer), contractId?, installmentId?, categoryId?, note?, createdBy, createdAt, updatedBy, updatedAt }`
  - `Company { id, name, kind?, phone?, notes? }`
  - `enum ContractStatus { active, completed, cancelled }`
  - `Installment { id, label, amountFils, dueDate?, stage? }`
  - `Contract { id, companyId, title, valueFils, status, List<Installment> installments, notes? }` (installments embedded in contract doc)
  - `Category { id, name }`
  - `AuditEntry { id, uid, userEmail, action, entity, entityId, summary, at }`
  - `Invite { id, houseId, houseName, email, role, invitedBy, status }`

- [ ] **Step 1: Test** `round_trip_<each model>`: `X.fromMap(id, x.toMap()) == x`; `txn_validation`: payment with `amountFils <= 0` throws `ArgumentError`.
- [ ] **Step 2: Run** — FAIL.
- [ ] **Step 3: Implement** — dates as Firestore `Timestamp` in maps, `DateTime` in models; value equality via `==`/`hashCode`.
- [ ] **Step 4: Run** — PASS.
- [ ] **Step 5: Commit** `feat: domain models`

### Task 3: Ledger calculations (core of the spec)

**Files:**
- Create: `lib/domain/ledger.dart`
- Test: `test/domain/ledger_test.dart`

**Interfaces:**
- Consumes: Task 2 models.
- Produces:
  - `int accountBalance(BankAccount a, List<Txn> txns)`
  - `int installmentPaid(String installmentId, List<Txn> txns)`
  - `int contractPaid(Contract c, List<Txn> txns)` — all payments with `contractId == c.id` (installment-linked or extra)
  - `int contractRemaining(Contract c, List<Txn> txns)` — `cancelled` → 0; else `max(value − paid, 0)`
  - `int contractOverpaid(Contract c, List<Txn> txns)` — `max(paid − value, 0)`
  - `int scheduleGap(Contract c)` — `value − sum(installments)` (UI warning when ≠ 0)
  - `DashboardStats dashboard(List<BankAccount>, List<Contract>, List<Txn>)` → `{ cashFils, owedFils, shortfallFils (cash − owed, may be negative), paidSoFarFils (payments only, no transfers/deposits/adjustments), completionPct (double 0–1; excludes cancelled; 0 when denominator 0) }`
  - `Map<String,int> spendByCompany(...)`, `Map<String,int> spendByCategory(...)`, `Map<DateTime,int> monthlySpend(List<Txn>)` (key = first of month)
  - `List<UpcomingInstallment> upcoming(List<Contract>, List<Txn>, DateTime now)` — unpaid/partially paid installments of active and completed contracts, sorted by dueDate (nulls last), each with `remainingFils`, `overdue`.

- [ ] **Step 1: Write tests** (fixture: account opening 10,000.000; contract value 20,000.000 with installments 7,000 / 13,000):
  - `balance_formula`: deposit 5,000, payment 1,000, transfer out 2,000, adjustment −100 → 11,900.000
  - `transfer_in_counts_for_target_account`
  - `partial_installment`: payments 1,000 + 2,000 on installment 7,000 → paid 3,000, remaining in `upcoming` 4,000
  - `extra_payment_counts_for_contract`: payment with contractId only → contractPaid includes it
  - `edit_payment_recomputes`: replace a payment's amount in list → balance and paid change accordingly
  - `delete_payment_recomputes`
  - `cancelled_contract_remaining_zero`, `cancelled_contract_paid_kept_in_paidSoFar`, `cancelled_contract_excluded_from_pct`
  - `completed_underpaid_still_owed`
  - `overpaid_remaining_zero_and_overpaid_reported`
  - `archived_account_excluded_from_cash`
  - `shortfall_negative_when_owed_exceeds_cash`
  - `schedule_gap_reported`
  - `monthly_spend_buckets`, `upcoming_sorted_overdue_flag`
- [ ] **Step 2: Run** — FAIL.
- [ ] **Step 3: Implement** as pure functions, no Flutter imports.
- [ ] **Step 4: Run** — PASS.
- [ ] **Step 5: Commit** `feat: ledger calculations`

### Task 4: Firebase setup, auth and repository

**Files:**
- Create: `lib/data/firebase_init.dart`, `lib/data/auth_repo.dart`, `lib/data/house_repo.dart`, `lib/data/providers.dart`
- Create: `docs/firebase-setup-ar.md` (Arabic step-by-step: create project, enable Email/Password auth, create Firestore, add Android + web apps, run `flutterfire configure`)
- Test: `test/data/house_repo_test.dart` using `fake_cloud_firestore` + `firebase_auth_mocks`

**Firestore layout:**
```
houses/{houseId}                      House
houses/{houseId}/accounts/{id}        BankAccount
houses/{houseId}/txns/{id}            Txn
houses/{houseId}/companies/{id}       Company
houses/{houseId}/contracts/{id}       Contract (installments embedded)
houses/{houseId}/categories/{id}      Category
houses/{houseId}/audit/{id}           AuditEntry (append-only)
invites/{id}                          Invite
```

**Interfaces:**
- Produces: `AuthRepo { signUp(email, pw), signIn(email, pw), sendReset(email), signOut(), Stream<User?> user }`; `HouseRepo(houseId) { Stream<List<T>> watchAccounts/Txns/Companies/Contracts/Categories/Audit(); Future<void> upsert<T>(T); Future<void> delete<T>(String id) }` — every upsert/delete runs in a `WriteBatch` together with an `AuditEntry` whose `summary` names old→new amount for amount changes. Riverpod providers `currentHouseProvider`, `accountsProvider`, `txnsProvider`, `contractsProvider`, `dashboardProvider` (Task 3 `dashboard`).
- Deleting a company with contracts, or an account with txns, is refused with `StateError` (archive instead).

- [ ] **Step 1: Tests** `upsert_writes_audit`, `edit_amount_audit_summary` (contains `500.000` and `650.000`), `delete_account_with_txns_refused`, `offline_persistence_enabled` (settings check).
- [ ] **Step 2: Run** — FAIL. **Step 3: Implement.** **Step 4: Run** — PASS.
- [ ] **Step 5: Commit** `feat: firebase auth and house repository`

### Task 5: Firestore security rules

**Files:**
- Create: `firestore.rules`, `firebase.json`, `rules-test/package.json`, `rules-test/rules.test.js`

**Rules:** read on `houses/{h}/**` iff `request.auth.uid in house.members`; write iff role in [owner, editor]; `houses/{h}` member map changes only by owner; `audit` create-only (no update/delete), `uid == request.auth.uid`; `invites`: create by house owner; read/update(status) by user whose `request.auth.token.email.lower() == resource.data.email`; accepting adds self to `members` only with the invite's role (rule checks `exists` of a matching pending invite).

- [ ] **Step 1: Tests:** `nonmember_cannot_read`, `viewer_cannot_write_txn`, `editor_can_write_txn`, `editor_cannot_change_members`, `audit_not_updatable`, `invitee_can_join_with_invited_role_only`, `invitee_cannot_escalate_role`.
- [ ] **Step 2: Run** `cd rules-test && npx firebase emulators:exec --only firestore "npm test"` — FAIL before rules.
- [ ] **Step 3: Write rules.** **Step 4: Run** — PASS.
- [ ] **Step 5: Commit** `feat: firestore security rules`

### Task 6: Houses, sharing and invites UI

**Files:**
- Create: `lib/ui/auth/` (sign-in, sign-up, reset), `lib/ui/houses/` (picker, create, members, invite), `lib/app.dart`, `lib/router.dart`
- Test: `test/ui/invite_flow_test.dart`

**Interfaces:** Consumes Task 4 repos. Produces `InviteRepo { send(houseId, email, role), Stream<List<Invite>> mine(email), accept(Invite), decline(Invite) }`; route names `/signin`, `/houses`, `/house/:id/...`.

- [ ] **Step 1: Tests** `invite_email_case_insensitive`, `accept_adds_member_with_role`, `owner_can_remove_member`, `viewer_sees_no_add_buttons`.
- [ ] **Steps 2–4:** fail → implement → pass. New house seeds default categories: كهرباء، صحي، تشطيب، أخرى.
- [ ] **Step 5: Commit** `feat: auth, houses and sharing`

### Task 7: Accounts and transactions UI

**Files:** `lib/ui/accounts/`, `lib/ui/txns/` (list with search/filter by type/account/date, add/edit sheet for payment/deposit/transfer/adjustment); Test: `test/ui/txn_form_test.dart`

- Payment form: amount, date, account, then either contract (+ optional installment, showing "paid X of Y, remaining Z" and prefilling remaining as a hint, never forcing it) or category.
- Adjustment flow: user enters the real bank balance; app saves `adjustment = real − current`.
- Each row shows who added it and when.

- [ ] **Step 1: Tests** `payment_partial_amount_allowed`, `transfer_same_account_rejected`, `adjustment_from_real_balance`, `edit_txn_prefills`.
- [ ] **Steps 2–4**, **Step 5: Commit** `feat: accounts and transactions screens`

### Task 8: Companies and contracts UI

**Files:** `lib/ui/companies/`, `lib/ui/contracts/`; Test: `test/ui/contract_screen_test.dart`

- Contract screen: value, status chip, paid/remaining/overpaid, schedule-gap warning, installment list with progress bars; add/edit/delete/reorder installments; change value; mark completed; cancel (confirmation dialog explaining paid stays, remaining removed); reactivate.

- [ ] **Step 1: Tests** `schedule_gap_warning_shown`, `cancel_contract_confirm_dialog`, `installment_progress_partial`, `delete_installment_with_payments_unlinks_to_extra` (payments keep contractId, lose installmentId).
- [ ] **Steps 2–4**, **Step 5: Commit** `feat: companies and contracts screens`

### Task 9: Dashboard

**Files:** `lib/ui/dashboard/`; Test: `test/ui/dashboard_test.dart`

- Cards: cash, owed, shortfall (red) / surplus (green), paid so far, completion progress bar. Pie by company+category (fl_chart), monthly bar chart, account balances list, upcoming installments (overdue red). Big "+" FAB on all main tabs.

- [ ] **Step 1: Tests** `dashboard_shows_shortfall_label`, `dashboard_shows_surplus_label`, `empty_house_shows_onboarding_hint`.
- [ ] **Steps 2–4**, **Step 5: Commit** `feat: dashboard`

### Task 10: Settings, localization, theme, audit view

**Files:** `lib/l10n/app_ar.arb`, `lib/l10n/app_en.arb`, `lib/ui/settings/`, `lib/ui/audit/`; Test: `test/ui/locale_test.dart`

- [ ] **Step 1: Tests** `default_locale_ar_rtl`, `switch_to_en_ltr`, `dark_mode_toggle_persists`, `categories_crud`.
- [ ] **Steps 2–4**, **Step 5: Commit** `feat: settings, l10n, theme, audit log`

### Task 11: Build and release pipeline

**Files:** `.github/workflows/build.yml` (on push: `flutter test`, `flutter build apk --release`, `flutter build web`, upload APK artifact; deploy web to Firebase Hosting when `FIREBASE_TOKEN` secret present), app icon + splash (`flutter_launcher_icons`, `flutter_native_splash`), `README.md`.

- [ ] **Step 1:** Local `flutter build apk --release` and `flutter build web` succeed (or CI run green).
- [ ] **Step 2:** Install APK on emulator/device; smoke test: sign up → create house → add account → add contract with 2 installments → partial payment → dashboard numbers match Task 3 fixture.
- [ ] **Step 3: Commit** `chore: build pipeline, icon, splash`

## After the plan

Mubarak will send his past payments; import them into his house with a one-off script (`tool/import_history.dart` using the Firestore REST API under his own sign-in), mapping each row to `Txn`/`Contract` and reviewing a dry-run summary with him before writing.
