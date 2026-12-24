# تشغيل وبناء عندنا من VS Code

المشروع كود Flutter واحد، وفيه 3 مداخل تشغيل:

- تطبيق العميل: `lib/main_customer.dart` مع flavor `customer`
- تطبيق المطعم: `lib/main_restaurant.dart` مع flavor `restaurant`
- داش بورد الأدمن Flutter Web: `lib/main_admin.dart`

ملف `android/app/google-services.json` موجود داخل النسخة المضغوطة حتى يعمل Firebase/FCM مباشرة. إعدادات Supabase العامة الافتراضية موجودة في `lib/core/config/app_config.dart`، ويمكن تغييرها بـ `--dart-define`.

## أول مرة

افتح مجلد المشروع في VS Code، ثم من Terminal:

```powershell
flutter --version
flutter pub get
flutter analyze
flutter test
```

المشروع تم بناؤه بـ Flutter 3.50.3 وDart 3.14.3. لو إصدار Flutter عندك أقدم وظهر خطأ في SDK constraint، حدّث Flutter أولًا:

```powershell
flutter upgrade
flutter pub get
```

## تشغيل تطبيق العميل على موبايل أو Emulator

```powershell
flutter devices
flutter run --flavor customer -t lib/main_customer.dart
```

## تشغيل تطبيق المطعم

```powershell
flutter run --flavor restaurant -t lib/main_restaurant.dart
```

## تشغيل داش بورد الأدمن في Chrome

```powershell
flutter run -d chrome -t lib/main_admin.dart
```

يمكن أيضًا استخدام Run and Debug في VS Code؛ توجد إعدادات جاهزة باسم:

- Endna Customer
- Endna Restaurant
- Endna Admin Web

## بناء APK للعميل

```powershell
flutter build apk --release --flavor customer -t lib/main_customer.dart
```

الناتج:

```text
build/app/outputs/flutter-apk/app-customer-release.apk
```

## بناء APK للمطعم

```powershell
flutter build apk --release --flavor restaurant -t lib/main_restaurant.dart
```

الناتج:

```text
build/app/outputs/flutter-apk/app-restaurant-release.apk
```

## بناء موقع داش بورد الأدمن

```powershell
flutter build web --release -t lib/main_admin.dart
```

الناتج الجاهز للرفع على أي Static Hosting:

```text
build/web
```

ارفع محتويات مجلد `build/web` نفسه، وليس المجلد الأب. لو الموقع سيعمل داخل مسار فرعي مثل `example.com/admin/`، ابنِ بهذا الشكل:

```powershell
flutter build web --release -t lib/main_admin.dart --base-href /admin/
```

## بناء الثلاثة مرة واحدة في PowerShell

```powershell
powershell -ExecutionPolicy Bypass -File tool/build_all.ps1
```

## ملاحظة التوقيع

نسخة Android الحالية تستخدم Debug Signing حتى تعمل التجربة مباشرة. قبل النشر على Google Play أو توزيع رسمي، يجب إنشاء Release Keystore وربطه في `android/app/build.gradle.kts` وعدم مشاركة ملف الـ Keystore أو كلمات مروره.
