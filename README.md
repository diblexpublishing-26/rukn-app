# رُكن (Rukn App v2.5.1 — نسخة المختبر التجريبية بـ 11 وضع تحديد)

نسخة اختبارية مخففة ومخصّصة لأجهزة أندرويد بمعمارية **ARM64** (Redmi Note 14 · Android 15 · HyperOS 2) تحتوي على **١١ وضعاً منفصلاً ومستقلاً** لحل مشكلة التحديد وقفز المؤشر العربي مع مبدّل مباشر في الإعدادات.

## الأوضاع الـ ١١ المضمّنة
1. **أندرويد الأصيل الكامل (مثل TextPad)** عبر `PlatformViewLink` + `EditText`.
2. **أندرويد الأصيل الخفيف** عبر `AndroidView` + `includeFontPadding=false`.
3. **فلاتر: التثبيت قبل المسافة** + قفل `١٦٠ms` ضد رجوع الكيبورد.
4. **فلاتر: حساب السطر الهندسي (`dy`)** ومقارنة ارتفاع النقر الحقيقي.
5. **فلاتر: تعطيل توقعات الكيبورد (`No-Composing`)** + `TextAlign.start`.
6. **فلاتر: محرك `EditableText` المباشر** بدون `InputDecorator` أو `expands`.
7. **فلاتر: التظليل الكامل + `StrutStyle`** (`BoxWidthStyle.max` + `forceStrutHeight`).
8. **فلاتر: مدّ ذيل التظليل (`0.14em`)** مع حجز `upstream`.
9. **فلاتر: طبقة `SelectionArea` + مكبّر النظام**.
10. **فلاتر: التحديد المرن + شريط أزرار ضبط المؤشر الدقيق**.
11. **فلاتر: تصحيح بعد الإطار (`addPostFrameCallback` + `kTouchSlop`) + `BoxHeightStyle.max` و`Tight` + قراءة بدون تعارض `onDoubleTap`**.

## مواصفات التخفيف
- **ثيم واحد:** الليلي الماسي فقط.
- **5 خطوط:** `Tajawal`، `Segoe UI`، `Arial`، `Droid Arabic Naskh`، `Droid Arabic Kufi`.
- **البناء:** `flutter build apk --release --target-platform android-arm64 --tree-shake-icons` (`versionCode 31`، `2.5.1`).
