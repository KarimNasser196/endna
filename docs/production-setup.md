# إعداد إنتاج عندنا

## Google Login

الكود جاهز لزر Google في تطبيق العميل فقط. قبل اختباره يجب إعداد OAuth خارج الكود:

1. في Google Cloud Console أنشئ OAuth Consent Screen باسم «عندنا».
2. أنشئ OAuth Client من نوع Web application.
3. أضف Redirect URI الخاص بـ Supabase:
   `https://brnajspwtchkxnksugcx.supabase.co/auth/v1/callback`
4. في Supabase Dashboard افتح Authentication → Providers → Google، فعّله وضع Client ID وClient Secret من Google Cloud. لا تضع Client Secret في Flutter أو GitHub.
5. في Supabase Authentication → URL Configuration أضف:
   - `com.endna.app://login-callback`
   - رابط Flutter Web Admin عند نشره.
   - `http://localhost:3000` للتطوير المحلي.
6. حساب Google الجديد ينشأ بدور Customer فقط. حسابات المطعم والأدمن لا تترقى تلقائيًا.

## استعادة كلمة المرور

- الزر موجود في تطبيقات العميل والمطعم والأدمن.
- Redirect يستخدم `com.endna.app://login-callback` في Android وأصل موقع Flutter Web في المتصفح.
- حد إيميلات Supabase المجاني قد يؤخر الرسائل؛ لا تكرر الطلب بسرعة.
- للإنتاج الأكبر يفضل Custom SMTP موثوق.

## GPS والخرائط

- Android يطلب Fine/Coarse Location عند استخدام زر GPS فقط.
- الخريطة داخل التطبيق OpenStreetMap، ويجب إبقاء Attribution ظاهرًا.
- المطعم يفتح إحداثيات الطلب في Google Maps خارجيًا.

## توقيع Release

أنشئ Keystore خارج Git، ثم ضع `android/key.properties` محليًا فقط:

```properties
storePassword=...
keyPassword=...
keyAlias=endna
storeFile=/absolute/path/endna-release.jks
```

الملف و`*.jks` و`*.keystore` مستبعدة من Git. من دون الملف يستخدم البناء Debug Signing للتطوير فقط، ولا يصلح للنشر النهائي.

## قبل Google Play

- Privacy Policy وTerms بروابط عامة.
- Data Safety: الاسم والهاتف والعنوان والموقع والطلبات وFCM Token وصور الإيصالات.
- حسابات مراجعة للعميل والمطعم.
- أيقونات وصور ووصف منفصل لكل تطبيق.
- بناء AAB لكل Flavor واختباره على جهاز حقيقي.
- تغيير رقم محفظة المطعم التجريبي قبل أي تحويل حقيقي.
