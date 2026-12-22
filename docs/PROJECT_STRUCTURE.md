# Project structure

الهيكل المستهدف لتطبيق Noor. تُنشأ ملفات التنفيذ في المراحل المحددة، وتُستخدم ملفات `.gitkeep` فقط للحفاظ على المجلدات الفارغة في Git.

```text
.
├── .github/
│   └── workflows/
│       └── build.yml
├── android/
│   └── app/src/main/
│       └── .gitkeep
├── ios/
│   └── Runner/
│       └── .gitkeep
├── assets/
│   ├── fonts/
│   ├── images/
│   ├── patterns/
│   ├── audio/
│   └── data/
├── docs/
│   └── PROJECT_STRUCTURE.md
├── lib/
│   ├── core/
│   │   ├── constants/
│   │   ├── errors/
│   │   ├── l10n/
│   │   ├── routing/
│   │   ├── storage/
│   │   ├── theme/
│   │   ├── utils/
│   │   └── widgets/
│   ├── features/
│   │   ├── home_adhan/
│   │   │   ├── data/
│   │   │   ├── domain/
│   │   │   └── presentation/
│   │   ├── quran/
│   │   │   ├── data/
│   │   │   ├── domain/
│   │   │   └── presentation/
│   │   ├── adhkar/
│   │   │   ├── data/
│   │   │   ├── domain/
│   │   │   └── presentation/
│   │   ├── hadith/
│   │   │   ├── data/
│   │   │   ├── domain/
│   │   │   └── presentation/
│   │   └── settings/
│   │       ├── data/
│   │       ├── domain/
│   │       └── presentation/
│   └── main.dart
├── test/
│   ├── core/
│   └── features/
├── .gitignore
├── NOTICE.md
└── README.md
```

## تنظيم كل Feature

- `data/`: مصادر البيانات، DTOs، ومستودعات التنفيذ.
- `domain/`: الكيانات، عقود المستودعات، وحالات الاستخدام.
- `presentation/`: الشاشات، المكونات، والحالة/المتحكمات الخاصة بالواجهة.

## قواعد الاعتماد

- تعتمد الميزات على عقود `core` وطبقة `domain`، ولا تستورد تفاصيل واجهة ميزة أخرى.
- تبقى تفاصيل قواعد البيانات والشبكات في `data`.
- تُحقن الاعتماديات من نقطة تركيب مركزية.
- لا تُضمّن أسرار أو بيانات شخصية أو أصولاً غير موثقة الترخيص.
