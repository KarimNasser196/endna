# عندنا (Endna)

منصة طلب أكل محلية لقرية إنشاص الرمل، مبنية بـ Flutter في مشروع واحد:

- تطبيق عميل Android — Flavor `customer`
- تطبيق مطعم Android — Flavor `restaurant`
- داش بورد أدمن Flutter Web — `lib/main_admin.dart`

المطاعم تنفذ التوصيل بنفسها. العميل يدفع كاش أو يحوّل مباشرة لرقم محفظة المطعم، والمطعم يراجع التحويل قبل تجهيز الطلب. عمولة المنصة تُحجز من رصيد مسبق الشحن عند قبول الطلب، وتُخصم عند التسليم، وتُفك عند الرفض أو الإلغاء.

## قواعد المشروع

اقرأ `CLAUDE.md` قبل أي تعديل. أهم القواعد:

- `presentation → domain → data`
- Cubit/Bloc فقط، وCubits تعتمد على Use Cases فقط
- `get_it` لحقن التبعيات من `lib/core/di/`
- `ApiResult<T>` و`Failure` لعقد الأخطاء
- لا Freezed ولا build_runner
- Domain Layer بدون Flutter imports
- لا أسرار داخل الكود أو Git

## التشغيل

```bash
flutter pub get

# تطبيق العميل
flutter run --flavor customer -t lib/main_customer.dart

# تطبيق المطعم
flutter run --flavor restaurant -t lib/main_restaurant.dart

# داش بورد الأدمن Flutter Web
flutter run -d chrome -t lib/main_admin.dart
```

الواجهات مربوطة فعليًا بـ Supabase: Auth والأدوار، الكتالوج، الطلبات، الدفع بالمحفظة، ورصيد العمولة. تم تطبيق Schema وRLS وRPC على مشروع `endna-dev`؛ التفاصيل في `docs/database.md`.

## ربط Supabase

تم إنشاء مشروع Supabase المجاني `endna-dev` في منطقة Central EU (Frankfurt)، وحالته Healthy. رابط المشروع والـ Publishable Key العام موجودان كإعداد افتراضي لبيئة التطوير، ويمكن تجاوزهما بـ `--dart-define`. الـ Publishable Key مخصص لتطبيقات العميل وRLS هي طبقة الحماية.

مرر الإعدادات العامة فقط وقت التشغيل:

```bash
flutter run --flavor customer -t lib/main_customer.dart \
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co \
  --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY
```

ممنوع وضع `service_role` أو كلمة مرور قاعدة البيانات داخل التطبيق أو Git.

## ربط Firebase FCM

تم إنشاء مشروع Firebase المجاني `endna-dev` على Spark، مع تعطيل Google Analytics، وتسجيل تطبيقي Android:

- العميل: `com.endna.customer`
- المطعم: `com.endna.restaurant`

ملف `android/app/google-services.json` المحلي يحتوي إعدادات التطبيقين ومستبعد من Git، وتم تفعيل Google Services Gradle Plugin. Firebase Cloud Messaging API (V1) مفعلة.

Firebase مفعّل افتراضيًا في تطبيقي Android. بعد تسجيل الدخول، التطبيق يحفظ FCM Token في جدول `user_devices`، وعند تسجيل الخروج يعطّل أجهزة المستخدم.

إرسال الإشعارات يتم من Supabase Edge Function باسم `send-notifications`:

- RPCs الطلبات تكتب في `notification_outbox`.
- Trigger يستدعي Edge Function فورًا عبر `pg_net`.
- Cron كل دقيقة يعيد محاولة الإشعارات المعلقة وينهي الطلبات منتهية المهلة.
- Firebase Service Account محفوظ في Supabase Secrets باسم `FIREBASE_SERVICE_ACCOUNT_JSON`، وممنوع وضعه داخل Flutter أو Git.
- التوكنات غير الصالحة تُعطّل تلقائيًا.

## الهيكل

```text
lib/
├─ app/                 # App role and root widget
├─ core/                # config, DI, errors, services, theme, utils, widgets
├─ features/
│  ├─ auth/             # data / domain / presentation
│  ├─ catalog/          # data / domain / presentation
│  ├─ cart/             # domain / presentation
│  ├─ orders/           # data / domain / presentation
│  ├─ commission_wallet/
│  ├─ notifications/    # FCM token registration
│  ├─ customer/         # customer presentation shell and pages
│  ├─ restaurant/       # restaurant presentation shell and pages
│  └─ admin/            # admin domain + Flutter Web presentation
├─ main_customer.dart
├─ main_restaurant.dart
└─ main_admin.dart
```

## الفحص

```bash
dart format lib test
flutter analyze
flutter test
```

## الحالة الحالية

- هيكل المشروع والثيم والتنقل جاهز.
- رحلة العميل مربوطة بـ Supabase: تصفح كزائر → تسجيل دخول عند Checkout → طلب → محفظة → تتبع.
- رحلة المطعم مربوطة بـ Supabase: مراجعة تحويل → قبول → تجهيز → توصيل → تسليم، مع فتح/قفل المطعم وتوفر المنيو ورصيد عمولة وسجل حركات.
- داش بورد أدمن Flutter Web مربوطة بـ Supabase وبوابة دور `admin`.
- تم إنشاء Organization باسم `Endna` ومشروع Supabase المجاني `endna-dev` في Frankfurt.
- تم إنشاء مشروع Firebase المجاني `endna-dev` وتسجيل تطبيقي Android وتفعيل FCM API V1.
- تم تطبيق Schema + RLS + RPC على Supabase والتحقق منها.
- تم استبدال Demo Data Sources بتنفيذ Supabase وإضافة Auth والأدوار وبوابات التطبيقات.
- تم ربط FCM Tokens ونشر Edge Function لإرسال إشعارات الطلبات من Outbox مع Trigger وCron.
- تم إنشاء حساب أدمن وصاحب مطعم ومطعم «مشويات الحاج محمود» بمنيو 16 صنفًا ورصيد عمولة افتتاحي 200 جنيه؛ التفاصيل في `docs/pilot-data.md`.
- التالي: تعيين كلمات مرور الحسابات، تغيير رقم المحفظة التجريبي، واختبار طلب وإشعار على جهاز Android حقيقي.
