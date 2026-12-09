# تجهيز Firebase لتطبيق بنياني

كله مجاني (خطة Spark)، ويأخذ تقريباً 10 دقايق. سوها من الكمبيوتر أسهل.

## 1. سو المشروع
1. افتح https://console.firebase.google.com وسجل بحساب قوقل.
2. اضغط **Create a project** (أو Add project).
3. الاسم: `banyani` ← Continue.
4. Google Analytics: **سكره** ← Create project.

## 2. فعّل الدخول بالإيميل والباسوورد
1. من القائمة: **Build ← Authentication ← Get started**.
2. تبويب **Sign-in method** ← اختار **Email/Password** ← فعّل أول خيار ← Save.

## 3. سو قاعدة البيانات
1. **Build ← Firestore Database ← Create database**.
2. الموقع: اختار **eur3 (europe-west)** أو أقرب واحد للكويت مثل `me-central2` إذا موجود.
3. اختار **Start in production mode** ← Create.
   (قوانين الحماية أنا بعطيك إياها جاهزة.)

## 4. سجل تطبيق الأندرويد
1. من صفحة المشروع الرئيسية (Project Overview) اضغط أيقونة **Android**.
2. Android package name: `com.ilukezippo.banyani` (لازم بالضبط).
3. App nickname: `Banyani Android` ← Register app.
4. نزّل ملف **google-services.json** ← وكمل Next لين آخر شي.

## 5. سجل تطبيق الويب (للآيفون)
1. ارجع Project Overview ← **Add app** ← أيقونة الويب `</>`.
2. App nickname: `Banyani Web` ← (لا تأشر على Hosting الحين) ← Register app.
3. بيطلع لك كود فيه `const firebaseConfig = { apiKey: ..., authDomain: ..., projectId: ..., ... }`.
   انسخ هالكود كامل.

## 6. أرسلي
- ملف **google-services.json**
- كود **firebaseConfig** اللي نسخته

هذي مو أسرار خطيرة (موجودة داخل أي تطبيق)، والحماية الفعلية في قوانين Firestore.

## 7. (بعدين) قوانين الحماية
لما أخلص، بعطيك ملف `firestore.rules`: تفتح **Firestore Database ← Rules**، تلصقه بداله، وتضغط **Publish**.
