# ترجم لي (TARJIM LI) — تطبيق ترجمة ألعاب PS5 الفورية لنظام iOS (iPhone 15)

<p align="center">
  <img src="App/Assets.xcassets/AppIcon.appiconset/AppIcon.png" width="128" alt="شعار تطبيق ترجم لي TARJIM LI">
</p>

**«ترجم لي» (TARJIM LI)** هو تطبيق iOS أصلي متكامل (مكتوب بـ Swift وSwiftUI وC/Metal/VideoToolbox) مخصص لجهاز **iPhone 15**، يدمج بث **PS5 Remote Play** داخل التطبيق نفسه مع محرك قراءة النصوص المحلي (**Apple Vision OCR**) ومحرك الترجمة العربية السياقية الفورية (**بدون أي اشتراكات أو مفاتيح API مدفوعة**)، ومصمم خصيصاً ليعمل بسيناريو **الحساب الثانوي على الآيفون والحساب الأساسي على PS5 مع بقاء يد DualSense متصلة بالسوني مباشرة**.

- **اسم التطبيق:** ترجم لي (`TARJIM LI`)
- **المطور:** **فـهـد**
- **المنصة:** iOS 17.0+ / iOS 18.0+ (مستهدف لجهاز iPhone 15)
- **اللغة والاتجاه:** العربية بالكامل (`RTL`) بتصميم أسود أنيق
- **الترخيص:** `GNU AGPL-3.0-only` (التزاماً بنواة `chiaki-ng` / `ChiakiKit`)

> **إخلاء مسؤولية:** هذا التطبيق غير رسمي، وليس تابعاً لشركة Sony أو Apple أو Rockstar.

---

## هيكل المشروع الكامل

| المسار | المحتوى والوظيفة |
| :--- | :--- |
| [`TarjimLi.xcodeproj`](TarjimLi.xcodeproj/project.pbxproj) و [`project.yml`](project.yml) | ملف مشروع Xcode الجاهز للفتح والبناء مباشرة |
| [`App/TarjimLiApp.swift`](App/TarjimLiApp.swift) | نقطة الدخول الرئيسية، فرض الوضع العادي افتراضياً، وإنهاء الجلسة فور الخروج أو قفل الشاشة |
| [`App/Core/KeychainService.swift`](App/Core/KeychainService.swift) | حفظ حساب PSN الثانوي ومفاتيح جهاز PS5 الوحيد بتشفير Apple Keychain دون تخزين كلمات مرور |
| [`App/Core/BiometricAuthService.swift`](App/Core/BiometricAuthService.swift) | حماية وقفل قوالب الترجمة باستخدام بصمة الوجه `Face ID` |
| [`App/RemotePlay/PSNAuthService.swift`](App/RemotePlay/PSNAuthService.swift) | تسجيل الدخول الرسمي عبر بوابة Sony OAuth2 واستخراج معرف الحساب الثانوي |
| [`App/RemotePlay/PS5ProtocolEngine.swift`](App/RemotePlay/PS5ProtocolEngine.swift) | محرك الاتصال بجهاز PS5، الاستكشاف `UDP 9302`، الإيقاظ من `Rest Mode`، اختبار الاتصال قبل اللعب، وإعادة الاتصال التلقائي |
| [`App/RemotePlay/VideoStreamRenderer.swift`](App/RemotePlay/VideoStreamRenderer.swift) | فك ترميز الفيديو العتادي `VideoToolbox` وعرض الصورة بنسبة أبعاد `16:9` أصلية وحواف سوداء |
| [`App/OCR/OCRService.swift`](App/OCR/OCRService.swift) | محرك `Apple Vision OCR` للغة الإنجليزية مع بوابات كشف شاشات التحميل السوداء والمشاهد السينمائية وتقسيم المتحدثين |
| [`App/Translation/TranslationEngine.swift`](App/Translation/TranslationEngine.swift) | محرك الترجمة العربية السياقية، التمييز بين معاني `Right` الأربعة، تخفيف البذاءة، وإعادة ترجمة آخر جملة عند تغير السياق |
| [`App/Glossary/GlossaryManager.swift`](App/Glossary/GlossaryManager.swift) | قاموس الأسماء والمصطلحات المخصص، القواعد الخمس، النقحرة الصوتية التلقائية، والاستيراد/التصدير مع السؤال قبل الاستبدال |
| [`App/Templates/SubtitleTemplateManager.swift`](App/Templates/SubtitleTemplateManager.swift) | إدارة أوضاع العرض الثلاثة المستقلة، القوالب الجاهزة والمخصصة، التراجع والإعادة، واستيراد الخطوط العربية |
| [`App/Models/ModelDownloadManager.swift`](App/Models/ModelDownloadManager.swift) | إدارة تنزيل وتحديث النماذج المحلية (أقل من `2GB`، بدون إنترنت، مع دعم الرجوع للنسخة السابقة `Rollback`) |
| [`App/Views/StreamDisplayModesView.swift`](App/Views/StreamDisplayModesView.swift) | شاشة اللعب وأوضاع العرض الثلاثة وشريط الحوارات السينمائي والضغط على الاسم لتعديله أثناء اللعب |
| [`App/Views/TemplateEditorView.swift`](App/Views/TemplateEditorView.swift) | محرر مظهر الترجمة والقوالب المتقدم بالمعاينة الحية والسحب باليد وتصدير `PNG` |
| [`App/Views/GlossaryView.swift`](App/Views/GlossaryView.swift) | واجهة قاموس الأسماء والمصطلحات (بدون شريط بحث كما طُلب) |
| [`App/Views/TranslationSettingsView.swift`](App/Views/TranslationSettingsView.swift) | صفحة إعدادات الترجمة المستقلة وخيارات فئات النصوص غير الحوارية |
| [`App/Views/GeneralSettingsAndAboutView.swift`](App/Views/GeneralSettingsAndAboutView.swift) | الإعدادات العامة، إدارة النماذج، الخصوصية، وصفحة «حول التطبيق» باسم المطور **فـهـد** |
| [`App/Views/HomeDashboardView.swift`](App/Views/HomeDashboardView.swift) | الصفحة الرئيسية والشرح المصور باللغة العربية لأول عملية ربط |
| [`ChiakiKit/`](ChiakiKit/CMakeLists.txt) | الجسر البرمجي بلغة C فوق نواة `chiaki-ng` مع ترقيعات `Takion v20` وتنعيم الشبكة |
| [`Tests/TarjimLiTests.swift`](Tests/TarjimLiTests.swift) | اختبارات الوحدة والتكامل الشاملة لجميع محركات التطبيق |

---

## الوثائق التقنية وأدلة التسليم

1. [**توثيق إثبات المرحلتين الأولى والثانية (Remote Play + OCR + الترجمة المحلية)**](docs/PHASE1_PHASE2_PROOF.md)
2. [**الدليل العربي المبسط لبناء وتوقيع وتثبيت ملف IPA على iPhone 15**](docs/INSTALL_AND_IPA_GUIDE_AR.md)
3. [**جدول إصدارات المكتبات والتبعيات وتوثيق رخص المصادر المفتوحة والخطوط**](docs/DEPENDENCIES_AND_LICENSES.md)
4. [**تقرير الاختبارات الشامل ومعايير القبول**](docs/TESTING_AND_ACCEPTANCE_REPORT.md)
