# إنشاء حسابات Supabase وFirebase لعندنا

> لا ترسل كلمات المرور أو مفاتيح Service Role أو Service Account في الشات.

## الحالة الحالية

- Supabase: تم إنشاء Organization باسم `Endna` ومشروع `endna-dev` على Free Plan في Central EU (Frankfurt)، وحالته Healthy.
- إعدادات Supabase العامة المحلية موجودة في `.env` غير المرفوع إلى Git.
- كلمة مرور قاعدة البيانات وُلدت أثناء إنشاء المشروع ولم تُحفظ في المشروع أو الشات؛ عند الحاجة إليها لاحقًا يمكن إعادة تعيينها من Supabase Project Settings ثم حفظها في مدير كلمات مرور أو Secure Vault.
- Firebase: تم إنشاء مشروع `endna-dev` على Spark مع تعطيل Google Analytics، وتسجيل `com.endna.customer` و`com.endna.restaurant`، وتفعيل Firebase Cloud Messaging API (V1). ملف `android/app/google-services.json` المحلي يحتوي التطبيقين ومستبعد من Git. لم يتم تفعيل Blaze أو إضافة Billing أو إنشاء Service Account.

## 1) Supabase

1. ادخل `supabase.com` وسجل بحسابك.
2. أنشئ Organization باسم مناسب، مثل `Endna`.
3. أنشئ Project:
   - Name: `endna-dev`
   - Database password: كلمة مرور قوية واحفظها في مدير كلمات مرور، ولا ترسلها هنا.
   - Region: اختر أقرب منطقة متاحة لمصر، ويفضل `Central EU (Frankfurt)` إن ظهرت لك.
   - Plan: Free.
4. بعد إنشاء المشروع، افتح `Project Settings → API` أو `Connect`.
5. ابعت لي فقط:
   - Project URL
   - Publishable key، أو Anon key إذا لم يظهر Publishable key.
6. لا تبعت أبدًا:
   - `service_role` key
   - Database password
   - Connection string الذي يحتوي كلمة المرور

المفاتيح العامة محمية بسياسات RLS، لكن مفاتيح Service Role تتجاوز RLS ولا تدخل Flutter أبدًا.

## 2) Firebase

1. ادخل `console.firebase.google.com` بنفس حساب Google الذي تريد ملكية المشروع عليه.
2. أنشئ Project باسم `endna-dev`.
3. Google Analytics اختياري في البداية؛ يمكن تعطيله لتقليل الإعدادات.
4. أضف تطبيق Android للعميل:
   - Package name: `com.endna.customer`
   - App nickname: `Endna Customer`
5. أضف تطبيق Android للمطعم:
   - Package name: `com.endna.restaurant`
   - App nickname: `Endna Restaurant`
6. حمّل `google-services.json` لكل تطبيق واحتفظ بهما؛ سنضبط أماكنهما مع Flavors أو نستخدم FlutterFire CLI.
7. من `Project settings → Cloud Messaging` تأكد أن Firebase Cloud Messaging API مفعلة.
8. لا تنشئ أو ترسل Service Account private key في الشات. عند إعداد إرسال الإشعارات من Supabase Edge Function، سنضع السر في Supabase Secrets مباشرة.

## 3) بعد إنشاء الحسابات

ابعت لي:

```text
Supabase Project URL:
Supabase Publishable/Anon key:
Firebase Project ID:
تم إنشاء تطبيقي Android: نعم/لا
```

ثم نكمل بالترتيب:

1. ~~Schema SQL للجداول والعلاقات.~~ تم.
2. ~~RLS Policies.~~ تم.
3. ~~RPC إنشاء الطلب وتغيير الحالة وحجز/خصم/فك العمولة.~~ تم.
4. ~~استبدال Demo Data Sources بتنفيذ Supabase وAuth والأدوار.~~ تم.
5. ~~FlutterFire وFCM Tokens وإشعارات المطعم.~~ تم.
6. اختبار رحلة كاملة على أجهزة حقيقية.
