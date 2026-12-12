# متصفح قوي بمميزات عديدة (Flutter)

متصفح كامل بالعربي، سريع وسلس.

## المميزات
- تبويبات متعددة + مبدّل تبويبات، وروابط النوافذ الجديدة بتفتح في تبويب جديد
- شريط عنوان ذكي: يفرّق بين الرابط والبحث، مع اقتراحات من السجل والمفضلة
- مفضلة وسجل تصفح محفوظين على الجهاز
- وضع تصفح خفي Incognito (مش بيتسجل في السجل)
- حاجب إعلانات مدمج (قوائم نطاقات إعلانات وتتبع مشهورة) قابل للإيقاف
- وضع سطح المكتب (Desktop mode)
- بحث في الصفحة مع تنقل بين النتائج
- وضع ليلي للصفحات
- سحب للتحديث + شريط تقدم التحميل
- محركات بحث: Google / DuckDuckGo / Bing
- صفحة بداية فيها اختصارات ومفضلتك
- نسخ الرابط، ومسح بيانات التصفح (سجل وكوكيز وكاش) من الإعدادات
- واجهة عربي RTL بالكامل

## إزاي تطلع الـ APK

### الطريقة الأولى: GitHub Actions (من غير ما تثبت حاجة)
1. اعمل مستودع جديد على GitHub وارفع ملفات المشروع دي فيه.
2. ادخل تبويب **Actions** وشغّل **Build APK** (أو ادفع أي تعديل على main).
3. لما يخلص، نزّل ملف **browser-pro-APK** من الـ Artifacts، جواه الـ APK جاهز للتثبيت.

### الطريقة التانية: على جهازك
لازم يكون عندك Flutter SDK مثبت. في فولدر المشروع:
```
flutter create --platforms=android --org com.abdelrahman --project-name browser_pro .
flutter pub get
flutter build apk --release
```
وبعد `flutter create` افتح `android/app/src/main/AndroidManifest.xml` واتأكد إن فيه سطر إذن الإنترنت قبل وسم `<application>`:
```xml
<uses-permission android:name="android.permission.INTERNET"/>
```
الـ APK هيطلع في `build/app/outputs/flutter-apk/app-release.apk`.

## ملحوظات
- المشروع جاي من غير فولدر `android/` جاهز، لأنه بيتولد تلقائيًا بأمر `flutter create` (ونفس الكلام في GitHub Actions، والـ workflow بيضيف إذن الإنترنت لوحده).
- الكود: `lib/main.dart` بداية التطبيق، `lib/browser.dart` واجهة المتصفح والتبويبات، `lib/store.dart` حفظ المفضلة والسجل والإعدادات.
