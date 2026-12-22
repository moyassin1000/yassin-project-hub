# Noor | نور

تطبيق إسلامي شامل بواجهة هادئة وعصرية، مبني باستخدام Flutter وفق Feature-First Clean Architecture، مع دعم العربية والإنجليزية، والعمل دون اتصال قدر الإمكان، وبناء APK تلقائياً عبر GitHub Actions.

> **حالة المشروع:** تم تجهيز مستودع GitHub والهيكل الأولي وملفات التوثيق وسير عمل البناء. سيتم تنفيذ التطبيق على مراحل؛ لا تُعد الشاشات والميزات المذكورة في الخطة مكتملة حتى تُنفذ وتُختبر فعلياً.

## الرؤية والميزات المخطط لها

- مواقيت الصلاة والتنبيهات وبوصلة القبلة.
- القرآن الكريم: الفهرس والقراءة والتفسير والتلاوة والحفظ والختمة.
- الأذكار والمسبحة والإحصائيات اليومية.
- مكتبة أحاديث مصنفة وقابلة للبحث.
- إعدادات اللغة والمظهر والصلاحيات والنسخ الاحتياطي المحلي.
- واجهة RTL للعربية وLTR للإنجليزية، مع الوضع الفاتح والداكن والورقي.

## التقنية والمعمارية

يعتمد المشروع بنية Feature-First Clean Architecture:

```text
lib/
  core/                 # الثيم، التوطين، التخزين، الخدمات المشتركة
  features/
    home_adhan/         # الصلاة والقبلة
    quran/              # القراءة والتفسير والحفظ
    adhkar/             # الأذكار والمسبحة
    hadith/             # الأحاديث
    settings/           # الإعدادات
  main.dart
test/
  core/
  features/
android/
ios/
.github/workflows/
```

التفصيل الكامل للهيكل موجود في [docs/PROJECT_STRUCTURE.md](docs/PROJECT_STRUCTURE.md).

## المتطلبات

- Flutter SDK على قناة stable.
- Android SDK وJava 17 لبناء APK.
- Xcode عند بناء نسخة iOS على macOS.

تحقق من البيئة:

```bash
flutter doctor -v
flutter --version
```

## إعداد المشروع محلياً

بعد استنساخ المستودع وإضافة ملفات تطبيق Flutter الأساسية:

```bash
git clone https://github.com/moyassin1000/yassin-project-hub.git
cd yassin-project-hub
flutter create . --project-name noor
flutter pub get
flutter test
flutter run
```

> إذا أنشأت ملفات منصة Flutter محلياً، راجعها وادمجها مع ملفات Android وiOS المخصصة قبل الالتزام بها؛ لا تستبدل إعدادات المنصات التي ستضاف في المراحل اللاحقة دون مراجعة.

## الحزم المقترحة

استخدم أوامر `flutter pub add` التالية ليحل Flutter أحدث الإصدارات المتوافقة مع نسخة SDK المحلية. لا تثبّت أرقام إصدارات يدوية قد تصبح قديمة.

### حزم التشغيل

```bash
flutter pub add flutter_riverpod riverpod_annotation
flutter pub add go_router
flutter pub add drift sqlite3_flutter_libs path_provider path
flutter pub add shared_preferences
flutter pub add geolocator geocoding adhan flutter_compass sensors_plus
flutter pub add intl
flutter pub add just_audio audio_service flutter_local_notifications timezone
flutter pub add permission_handler vibration
flutter pub add google_fonts flutter_svg
flutter pub add audioplayers
flutter pub add share_plus file_picker image
flutter pub add connectivity_plus uuid collection
```

### حزم التطوير والاختبار

```bash
flutter pub add --dev build_runner drift_dev riverpod_generator
flutter pub add --dev flutter_lints mocktail
```

ملاحظات:
- أضف `flutter_localizations` من Flutter SDK داخل `pubspec.yaml` تحت `dependencies` مع تفعيل `generate: true`، ولا تضفه من pub.dev.
- راجع توافق الحزم وإعدادات Android/iOS ومتطلبات الأذونات عند تثبيتها.
- لا تُضمّن نصوصاً قرآنية أو أحاديث أو تفاسير أو صوتيات من مصدر قبل التحقق من ترخيص إعادة الاستخدام والتوزيع.

## الاختبارات

شغّل الاختبارات محلياً:

```bash
flutter test
```

ستغطي الاختبارات المستهدفة حساب اتجاه القبلة، والعد التنازلي لموعد الصلاة، ومقارنة نص الحفظ في الوضعين الدقيق والمتساهل.

## بناء APK

بناء محلي:

```bash
flutter build apk --release
```

المسار الناتج:

```text
build/app/outputs/flutter-apk/app-release.apk
```

### البناء التلقائي عبر GitHub Actions

يعمل سير العمل `.github/workflows/build.yml` عند الدفع إلى `main` أو عند فتح Pull Request، كما يمكن تشغيله يدوياً من تبويب Actions. ينفذ:
1. إعداد Java 17 وFlutter stable.
2. `flutter pub get`.
3. `flutter test`.
4. `flutter build apk --release`.
5. رفع ملف APK كـ Artifact باسم `noor-release-apk`.

بعد نجاح التشغيل، افتح **Actions → Build Android APK → أحدث تشغيل → Artifacts** لتنزيل الملف. يتطلب البناء وجود ملفات مشروع Flutter المكتملة؛ سير العمل لا ينشئ تطبيقاً وظيفياً من الهيكل وحده.

### توقيع APK لاحقاً

لا تضع ملف keystore أو كلمات المرور داخل المستودع. عند إعداد التوقيع:
- أنشئ keystore محلياً واحتفظ بنسخة آمنة منه خارج Git.
- أضف بياناته إلى GitHub Actions Secrets، مثلاً: `ANDROID_KEYSTORE_BASE64` و`ANDROID_KEY_ALIAS` و`ANDROID_KEY_PASSWORD` و`ANDROID_STORE_PASSWORD`.
- فك ترميز keystore أثناء workflow إلى ملف مؤقت، وأنشئ إعدادات signing للـ release باستخدام متغيرات البيئة/الأسرار.
- أضف مسارات keystore وملفات الأسرار إلى `.gitignore`.
- لا تنشر APK موقّعاً بمفتاح debug على أنه إصدار إنتاجي.

## الخصوصية والصلاحيات

تُخزن بيانات المستخدم الشخصية محلياً قدر الإمكان. اطلب أذونات الموقع والإشعارات والمنبه الدقيق عند الحاجة وبشرح واضح، وتعامل مع الرفض دون تعطيل بقية التطبيق. راجع سياسة الخصوصية قبل أي تكامل شبكي أو تحليلات.

## البيانات والأصول والتراخيص

راجع [NOTICE.md](NOTICE.md) قبل إضافة أي خط أو نص أو صورة أو ملف صوتي أو قاعدة بيانات. يجب توثيق المصدر والترخيص وإشعارات النسبة المطلوبة لكل أصل. لا يعني ذكر مصدر محتمل أن محتواه قد أُدرج أو أن ترخيصه قد تم التحقق منه.

## خطة التنفيذ

1. الهيكل وملفات GitHub.
2. نظام التصميم والأساسيات والتخزين والتوطين.
3. الشاشة الرئيسية ومواقيت الصلاة وبوصلة القبلة.
4. القرآن والقراءة والتفسير واستوديو الحفظ والختمة.
5. الأذكار والمسبحة.
6. الأحاديث.
7. الإعدادات والاختبارات.

## المساهمة

استخدم فروعاً قصيرة العمر وPull Requests واضحة. شغّل `flutter format` و`flutter analyze` و`flutter test` قبل الدمج. لا ترفع بيانات شخصية أو أسراراً أو أصولاً غير مرخصة.

## الترخيص

لم يُحدد ترخيص برمجي للمستودع بعد. لا تفترض أن الكود أو الأصول مرخصة لإعادة الاستخدام قبل إضافة ملف ترخيص معتمد ومراجعة حقوق كل مكوّن.
