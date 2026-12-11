<p align="center">
  <img src="assets/banyani.png" width="96" alt="Banyani icon">
</p>

<h1 align="center">بنياني · Banyani</h1>

<p align="center">
  <b>كل حسابات بناء منزلك في مكان واحد.</b><br>
  الشركات، والدفعات المستحقة والمسددة، وأرصدة حساباتك، وكم يتبقى معك بعد السداد.<br><br>
  <b>Every payment of your house build, in one place.</b><br>
  Contractors, due and paid installments, your bank balances, and what is left after paying everyone.
</p>

<p align="center">
  <a href="../../releases/latest"><img src="https://img.shields.io/github/downloads/ilukezippo/Banyani/total?label=downloads&color=B4683A" alt="Downloads"></a>
  <a href="../../releases/latest"><img src="https://img.shields.io/github/v/release/ilukezippo/Banyani?color=2b2c30" alt="Latest release"></a>
  <img src="https://img.shields.io/badge/Android-7%2B-2b2c30" alt="Android 7 and newer">
  <img src="https://img.shields.io/badge/العربية%20%7C%20English-2b2c30" alt="Arabic and English">
  <a href="../../stargazers"><img src="https://img.shields.io/github/stars/ilukezippo/Banyani?style=flat&color=B4683A" alt="GitHub stars"></a>
</p>

<p align="center">
  <a href="https://github.com/ilukezippo/Banyani/releases/download/v0.6.1/Banyani-0.6.1.apk"><img src="assets/download-android-button.svg" width="340" alt="Download Banyani for Android"></a>
</p>

<p align="center">
  <img src="docs/img/home.webp" width="200" alt="الرئيسية: المبلغ غير المدفوع، والرصيد، والمتبقي، وبطاقة لكل شركة">
  <img src="docs/img/company.webp" width="200" alt="الشركة: الدفعات، وما سُدد منها، وزر سداد">
  <img src="docs/img/pay.webp" width="200" alt="سداد: المبلغ معبأ تلقائيًا، والحساب، والتاريخ">
  <img src="docs/img/editor.webp" width="200" alt="إضافة شركة: المبلغ الإجمالي والدفعات بمبلغ أو نسبة">
</p>

<p align="center">
  <sub>Downloads the latest APK straight away. Older versions are on <a href="../../releases">all releases</a>.</sub>
</p>

<p align="center">
  <a href="../../releases/latest">All downloads</a> ·
  <a href="#المزايا">المزايا</a> ·
  <a href="#features">Features</a> ·
  <a href="#how-to-use">How to use</a> ·
  <a href="#build-from-source">Build</a>
</p>

<p align="center"><sub>If Banyani helps you, a ⭐ star on this page helps other people find it.</sub></p>

---

<div dir="rtl">

## المزايا

- **الرئيسية مثل جدول Excel:** المبلغ غير المدفوع، والرصيد المتوفر لديك، والمتبقي بعد السداد (أو العجز)، ثم بطاقة لكل شركة فيها المدفوع والمتبقي.
- **الشركة في شاشة واحدة:** المبلغ الإجمالي والدفعات، وكل دفعة بمبلغ أو نسبة مثل `10%` مع تاريخ استحقاق اختياري.
- **زر «سداد» واحد:** يُعبّأ بالمبلغ المتبقي تلقائيًا، وتختار الحساب والتاريخ. يدعم الدفع الجزئي، وينبهك إذا كتبت مبلغًا أكبر من المستحق.
- **الحسابات البنكية:** إيداع، وتحويل بين الحسابات، وتصحيح الرصيد ليطابق البنك.
- **مشاركة المنزل مع العائلة:** دعوة بالبريد الإلكتروني بصلاحية «تعديل» أو «عرض فقط»، وسجل يوضح من أضاف أو عدّل كل شيء.
- **تذكير بالدفعات:** قبل الموعد بثلاثة أيام وفي يوم الاستحقاق.
- **تصدير إلى Excel:** الملخص، والشركات بدفعاتها، وجميع العمليات.
- **عربي وإنجليزي، ووضع فاتح وداكن.** يعمل بدون إنترنت ويزامن عند عودة الاتصال.

</div>

## Features

- **A home screen like a spreadsheet:** not paid yet, money you have, left over (or short by), then one card per company.
- **One screen per company:** total plus scheduled payments, each an amount or a percent like `10%`, with an optional due date.
- **One "Paid" button:** prefilled with what is due; pick the account and date. Partial payments work, and it asks before saving more than is due.
- **Bank accounts:** deposits, transfers between accounts, and balance corrections to match the bank.
- **Share a house with family** by email, as **editor** or **view only**, with a log of who added or changed what.
- **Reminders** 3 days before and on each due date.
- **Excel export:** summary, companies with their payments, all transactions (right-to-left in Arabic).
- **Arabic and English, light and dark.** Works offline and syncs when back online.

## How to use

1. **Accounts tab → New bank account:** add each account with its current balance.
2. **Home → New company:** name, total amount, and its payments (type `1990` or `40%`).
3. Open the company and tap **سداد** next to a payment. The remaining amount is already filled in; change it if you paid less, pick the account, save.
4. Home now shows what is still owed, what you have, and what is left. **Settings → Members** invites family.

## Install

Download [Banyani-0.6.1.apk](https://github.com/ilukezippo/Banyani/releases/download/v0.6.1/Banyani-0.6.1.apk) on your phone and open it. Android asks once to allow installing from your browser or file manager. New versions install over the old one and keep your data, which lives in your account online.

Requires Android 7 or newer.

## Build from source

```bash
flutter pub get
flutter test                       # unit + widget tests
flutter build apk --release        # Android (one APK for all phones)
flutter build web --release        # Web
```

Security-rules tests (Node + Java):

```bash
cd rules-test && npm install
npx firebase emulators:exec --only firestore "npm test"
```

Release signing reads `android/key.properties`, which is not in the repository. Without it the build uses debug signing.

## How it works

| | |
|---|---|
| App | Flutter (Android + Web), Riverpod |
| Backend | Firebase Authentication (email + password; verified email to accept invites) and Cloud Firestore |
| Money | Stored as whole **fils** (1 KWD = 1000 fils). Every balance and total is calculated from the transactions, never stored, so editing or deleting a payment updates everything at once |
| Security | [`firestore.rules`](firestore.rules): only members can read a house, viewers cannot write, invites cannot be taken over, and "added by / edited by" cannot be faked |

```
lib/
  core/money.dart     KWD amounts: Arabic digits, thousands separators, 10% installments
  domain/             models, ledger math, reminders, Excel export
  data/               Firebase repositories and Riverpod providers
  services/           notifications, file sharing
  ui/                 home, company, pay sheet, accounts, settings…
firestore.rules       security rules (tests in rules-test/)
docs/                 design, plan, screenshots
```

The Firebase keys in `lib/firebase_options.dart` are public client identifiers by design; what protects the data is `firestore.rules`.
