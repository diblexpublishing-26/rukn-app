# رُكن (Rukn App v2.5.1 — نسخة الاختبار الخفيفة ARM64)

نسخة اختبارية مخففة ومخصّصة لأجهزة أندرويد بمعمارية **ARM64** (مثل Redmi Note 14 · Android 15 · HyperOS 2) للتحقق الفعلي من إصلاح المؤشر العربي وتجربة الخطوط الخمسة.

## أبرز ما تتضمنه هذه النسخة
- **إصلاح قفز المؤشر العربي (`RTL Soft-Wrap Fix`):** عبر `RuknRtlTextController` و`Listener` و`DefaultTextHeightBehavior(TextLeadingDistribution.even)` داخل `TextField` لوضع المؤشر في نهاية السطر نفسه (`TextAffinity.upstream`) مع حفظ المسافة عند إكمال الكتابة.
- **ثيم واحد فقط:** **الليلي الماسي** (لحجم أصغر وأبسط).
- **5 خطوط فقط:** `Tajawal` (الافتراضي) + 4 خطوط تجريبية (`Segoe UI`، `Arial`، `Droid Arabic Naskh`، `Droid Arabic Kufi`) مع بدائل مفتوحة المصدر مطابقة ومفحوصة تلقائياً في مسار البناء.
- **بناء ARM64 فقط:** `flutter build apk --release --target-platform android-arm64 --tree-shake-icons` (`versionCode 29`، `2.5.1`).
