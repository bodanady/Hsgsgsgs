# آلة حاسبة علمية احترافية (Flutter)

آلة حاسبة علمية بالعربي، سريعة وسلسة وفيها أنيميشن.

## المميزات
- العمليات الأساسية + نسبة مئوية ومضروب (!)
- وضع علمي: sin / cos / tan / ln / log / جذر √ / أس ^ / π / e / أقواس
- تبديل درجات DEG وراديان RAD
- معاينة النتيجة مباشرة وانت بتكتب
- سجل عمليات، دوس على أي عملية عشان تستخدم نتيجتها تاني
- أنيميشن ناعم في الأزرار والنتيجة، وواجهة عربي RTL بالكامل
- ضرب ضمني ذكي: 2π و 2(3+4) بيتحسبوا صح

## إزاي تطلع الـ APK

### الطريقة الأولى: GitHub Actions (من غير ما تثبت حاجة)
1. اعمل مستودع جديد على GitHub وارفع ملفات المشروع دي فيه.
2. ادخل تبويب **Actions** وشغّل **Build APK** (أو ادفع أي تعديل على main).
3. لما يخلص، نزّل ملف **calculator-pro-APK** من الـ Artifacts، جواه الـ APK جاهز للتثبيت.

### الطريقة التانية: على جهازك
لازم يكون عندك Flutter SDK مثبت. في فولدر المشروع:
```
flutter create --platforms=android --org com.abdelrahman --project-name calculator_pro .
flutter pub get
flutter build apk --release
```
الـ APK هيطلع في `build/app/outputs/flutter-apk/app-release.apk`.

## ملحوظة
المشروع جاي من غير فولدر `android/` جاهز، لأنه بيتولد تلقائيًا بأمر `flutter create` اللي في الخطوات فوق (ونفس الكلام في GitHub Actions). الكود كله في `lib/main.dart`.
