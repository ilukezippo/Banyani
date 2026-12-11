<div dir="rtl">

# بنياني — Banyani

تطبيق لإدارة حسابات ودفعات بناء المنزل: الحسابات البنكية، والشركات المتعاقد معها، والدفعات المستحقة والمسددة، مع إحصائية كاملة توضّح كم بقي عليك وكم بقي معك.

</div>

An app for tracking the money side of building a house: bank accounts, contractor companies, scheduled and paid installments, and a summary of what is still owed versus what you have.

---

<div dir="rtl">

## المزايا

- **الرئيسية مثل جدول Excel:** المبلغ غير المدفوع، والرصيد المتوفر، والمتبقي بعد السداد، ثم بطاقة لكل شركة.
- **الشركة في شاشة واحدة:** المبلغ الإجمالي والدفعات (مبلغ أو نسبة مثل 10%) مع تاريخ استحقاق اختياري.
- **زر «سداد» واحد:** يُعبّأ بالمتبقي تلقائيًا، وتختار الحساب والتاريخ. يدعم الدفع الجزئي.
- **حسابات بنكية:** إيداع، وتحويل بين الحسابات، وتصحيح الرصيد.
- **مشاركة المنزل مع العائلة:** دعوة بالبريد الإلكتروني بصلاحية «تعديل» أو «عرض فقط»، مع سجل لكل تعديل.
- **تذكير بالدفعات:** قبل الموعد بثلاثة أيام وفي يوم الاستحقاق.
- **تصدير إلى Excel:** ملخص، والشركات، وجميع العمليات.
- **عربي (افتراضي) وإنجليزي، ووضع فاتح وداكن.**
- يعمل بدون إنترنت ويزامن عند عودة الاتصال.

</div>

## Features

- Spreadsheet-style home: not paid yet / money I have / left over, then one card per company.
- One screen per company: total plus scheduled payments (amount or percent, optional due date).
- One "Paid" sheet, prefilled with what is due; partial payments supported.
- Accounts with deposits, transfers between accounts and balance corrections.
- Share a house with family by email, with **editor** or **viewer** roles and a change log.
- Local reminders 3 days before and on each due date.
- Excel export (summary, companies, all transactions), right-to-left in Arabic.
- Arabic (default) and English, light and dark themes, offline-first.

## Tech

| | |
|---|---|
| App | Flutter (Android + Web), Riverpod |
| Backend | Firebase Authentication (email/password, verified email for invites), Cloud Firestore |
| Money | Stored as integer **fils** (1 KWD = 1000 fils); every balance and total is computed from transactions, never stored |
| Security | `firestore.rules`: members-only access, owner/editor/viewer roles, invite takeover protection, unforgeable "added by / edited by" stamps |

## Project layout

```
lib/
  core/money.dart          parse/format KWD amounts (Arabic digits, 10% installments)
  domain/                  models, ledger math, reminders, Excel export
  data/                    Firebase repositories and Riverpod providers
  services/                notifications, file sharing
  ui/                      home, company, pay sheet, accounts, settings, …
firestore.rules            security rules
rules-test/                rules tests (Firestore emulator)
test/                      unit + widget tests
docs/                      design and implementation plan
```

## Build

```bash
flutter pub get
flutter test                                   # unit + widget tests
flutter build apk --release --split-per-abi    # Android
flutter build web --release                    # Web (for iPhone users)
```

Rules tests (needs Node + Java):

```bash
cd rules-test && npm install
npx firebase emulators:exec --only firestore "npm test"
```

Release signing reads `android/key.properties` (not committed). Without it the build falls back to debug signing.

The Firebase keys in `lib/firebase_options.dart` are public client identifiers by design; access is enforced by `firestore.rules`.
