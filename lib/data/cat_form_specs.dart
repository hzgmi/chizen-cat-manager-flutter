import 'cat_cats.dart';

/// ───────────────────────── مخطط حقول نموذج المنتج حسب القسم ─────────────────────────
///
/// كل قسم له حقوله الخاصة فقط (عزل الأقسام):
/// - الإلكترونيات: خصائص الجهاز + الرام والتخزين + الألوان
/// - الأزياء/الملابس: المقاسات والخامة والموسم... + الألوان
/// - الأحذية والحقائط: مقاسات الأحذية والتفاصيل + الألوان
/// - الجمال والعطور: الحجم ونوع البشرة والعطر... + الألوان (درجات المكياج)
/// - الأطفال والرياضة: الفئة العمرية والنشاط والسلامة + المقاسات والألوان
/// - المنزل والأثاث: الأبعاد والقدرة والتركيب... + الألوان
/// - السوبر ماركت: وحدة البيع والوزن بالجرام/الكيلو وتاريخ الانتهاء... + أوزان البيع بالجرام
///
/// القيم تُحفظ في `attributes` (إضافي وآمن) وتُنسخ أيضاً إلى `specs` لتظهر
/// في الموقع الحالي دون أي تعديل على مخطط الموقع.

enum CatFieldKind { text, number, choice, multiline, date }

class CatFieldDef {
  const CatFieldDef({
    required this.key,
    required this.label,
    this.hint = '',
    this.kind = CatFieldKind.text,
    this.choices = const <String>[],
    this.unit = '',
    this.note = '',
  });

  /// مفتاح ثابت للتخزين داخل attributes.
  final String key;

  /// الاسم العربي الذي يظهر في النموذج وكعنوان للمواصفة في الموقع.
  final String label;
  final String hint;
  final CatFieldKind kind;
  final List<String> choices;

  /// وحدة تُضاف عند العرض في المواصفات (مثل: بوصة، مليمتر، مل).
  final String unit;
  final String note;

  bool get isChoice => kind == CatFieldKind.choice && choices.isNotEmpty;
  bool get isMultiline => kind == CatFieldKind.multiline;
  bool get isNumber => kind == CatFieldKind.number;
  bool get isDate => kind == CatFieldKind.date;
}

class CatFieldGroup {
  const CatFieldGroup({
    required this.title,
    this.note = '',
    required this.fields,
  });

  final String title;
  final String note;
  final List<CatFieldDef> fields;
}

class CatFormProfile {
  const CatFormProfile({
    required this.category,
    required this.title,
    required this.nameHint,
    this.featuresHint = 'اكتب أبرز المميزات — كل ميزة في سطر',
    this.groups = const <CatFieldGroup>[],
    this.showSizes = false,
    this.showKidSizes = false,
    this.showShoeSizes = false,
    this.showRamStorage = false,
    this.showWeightOptions = false,
    this.showColors = false,
    this.showBaseWeight = false,
    this.showAddons = true,
    this.showPackaging = true,
  });

  final String category;

  /// عنوان قسم خصائص القسم.
  final String title;
  final String nameHint;
  final String featuresHint;
  final List<CatFieldGroup> groups;

  final bool showSizes;
  final bool showKidSizes;
  final bool showShoeSizes;
  final bool showRamStorage;
  final bool showWeightOptions;
  final bool showColors;

  /// حقل الوزن الأساسي (كجم) في بطاقة المخزون.
  final bool showBaseWeight;
  final bool showAddons;
  final bool showPackaging;

  bool get hasFields => groups.isNotEmpty;
  bool get hasSizes => showSizes || showKidSizes || showShoeSizes;

  List<CatFieldDef> get allFields {
    final out = <CatFieldDef>[];
    for (final g in groups) {
      out.addAll(g.fields);
    }
    return out;
  }

  CatFieldDef? fieldByKey(String key) {
    for (final g in groups) {
      for (final f in g.fields) {
        if (f.key == key) return f;
      }
    }
    return null;
  }
}

/// أوزان البيع الجاهزة للسوبر ماركت (جرام + كجم).
class CatWeightPreset {
  const CatWeightPreset(this.kgKey, this.label, this.grams);

  /// المفتاح العشري بالكيلوجرام (يُخزن في weightOptions.kg).
  final String kgKey;
  final String label;
  final int grams;
}

const List<CatWeightPreset> kCatWeightPresets = <CatWeightPreset>[
  CatWeightPreset('0.05', '50 جم', 50),
  CatWeightPreset('0.1', '100 جم', 100),
  CatWeightPreset('0.25', '250 جم', 250),
  CatWeightPreset('0.5', '500 جم', 500),
  CatWeightPreset('0.75', '750 جم', 750),
  CatWeightPreset('1', '1 كجم', 1000),
  CatWeightPreset('1.5', '1.5 كجم', 1500),
  CatWeightPreset('2', '2 كجم', 2000),
  CatWeightPreset('3', '3 كجم', 3000),
  CatWeightPreset('5', '5 كجم', 5000),
  CatWeightPreset('10', '10 كجم', 10000),
  CatWeightPreset('25', '25 كجم', 25000),
  CatWeightPreset('50', '50 كجم', 50000),
];

String _trimNumber(double v) {
  if (v == v.roundToDouble()) return v.toInt().toString();
  var s = v.toStringAsFixed(3);
  s = s.replaceFirst(RegExp(r'0+$'), '');
  s = s.replaceFirst(RegExp(r'\.$'), '');
  return s;
}

String formatWeightKeyKg(double kg) => _trimNumber(kg);
String formatWeightNumber(double v) => _trimNumber(v);

int? weightGramsForKey(String key) {
  final kg = double.tryParse(key.trim());
  if (kg == null || kg <= 0) return null;
  return (kg * 1000).round();
}

String weightLabelForKey(String key, {String label = ''}) {
  final trimmed = label.trim();
  if (trimmed.isNotEmpty) return trimmed;
  for (final p in kCatWeightPresets) {
    if (p.kgKey == key) return p.label;
  }
  final kg = double.tryParse(key.trim());
  if (kg == null) return key;
  final grams = (kg * 1000).round();
  if (grams > 0 && grams < 1000) return '$grams جم';
  return '${_trimNumber(kg)} كجم';
}

// ───────────────────────── 1) الإلكترونيات والهواتف ─────────────────────────

const CatFormProfile _electronicsProfile = CatFormProfile(
  category: 'electronics',
  title: '📱 خصائص الإلكترونيات والهواتف',
  nameHint: 'مثال: آيفون 16 برو ماكس 256GB',
  featuresHint: 'شاشة Super Retina XDR\nبطارية تدوم طوال اليوم\nكاميرا 48MP',
  showRamStorage: true,
  showColors: true,
  groups: <CatFieldGroup>[
    CatFieldGroup(
      title: 'بيانات الجهاز',
      fields: <CatFieldDef>[
        CatFieldDef(
          key: 'condition',
          label: 'الحالة',
          kind: CatFieldKind.choice,
          choices: <String>['جديد', 'مستعمل', 'مجدد'],
        ),
        CatFieldDef(
          key: 'model',
          label: 'الموديل',
          hint: 'مثال: 15 Pro Max',
        ),
        CatFieldDef(
          key: 'warranty',
          label: 'الضمان',
          kind: CatFieldKind.choice,
          choices: <String>['بدون ضمان', 'أسبوع', 'شهر', '3 أشهر', '6 أشهر', 'سنة'],
        ),
        CatFieldDef(
          key: 'os',
          label: 'نظام التشغيل',
          kind: CatFieldKind.choice,
          choices: <String>['Android', 'iOS', 'Windows', 'macOS', 'Linux', 'أخرى'],
        ),
      ],
    ),
    CatFieldGroup(
      title: 'الاتصال والمواصفات الفنية',
      fields: <CatFieldDef>[
        CatFieldDef(
          key: 'network',
          label: 'الشبكة والاتصال',
          kind: CatFieldKind.choice,
          choices: <String>['5G', '4G LTE', '3G', 'Wi-Fi فقط', 'بدون اتصال'],
        ),
        CatFieldDef(
          key: 'simType',
          label: 'نوع الشريحة',
          kind: CatFieldKind.choice,
          choices: <String>['شريحة واحدة', 'شريحتان', 'eSIM', 'شريحة + eSIM', 'لا ينطبق'],
        ),
        CatFieldDef(
          key: 'screenSize',
          label: 'مقاس الشاشة',
          kind: CatFieldKind.number,
          unit: 'بوصة',
          hint: 'مثال: 6.7',
        ),
        CatFieldDef(
          key: 'batteryMah',
          label: 'سعة البطارية',
          kind: CatFieldKind.number,
          unit: 'mAh',
          hint: 'مثال: 5000',
        ),
        CatFieldDef(
          key: 'camera',
          label: 'الكاميرا',
          hint: 'مثال: 50MP + 12MP',
        ),
        CatFieldDef(
          key: 'charging',
          label: 'الشاحن السريع',
          hint: 'مثال: 67W سريع',
        ),
        CatFieldDef(
          key: 'ports',
          label: 'المنافذ',
          hint: 'مثال: USB-C، سماعة 3.5mm',
        ),
        CatFieldDef(
          key: 'processor',
          label: 'المعالج',
          hint: 'مثال: Snapdragon 8 Gen 3',
        ),
        CatFieldDef(
          key: 'resolution',
          label: 'دقة الشاشة',
          hint: 'مثال: 2796 × 1290',
        ),
        CatFieldDef(
          key: 'connectivity',
          label: 'اتصالات إضافية',
          hint: 'مثال: Wi-Fi 6، Bluetooth 5.3، NFC',
        ),
        CatFieldDef(
          key: 'waterResistance',
          label: 'مقاومة الماء',
          kind: CatFieldKind.choice,
          choices: <String>['لا يوجد', 'IPX4', 'IP67', 'IP68', 'IP69K'],
        ),
        CatFieldDef(
          key: 'countryOfOrigin',
          label: 'بلد المنشأ',
          hint: 'مثال: الصين',
        ),
      ],
    ),
  ],
);

// ───────────────────────── 2) الأزياء والموضة ─────────────────────────

const CatFormProfile _fashionProfile = CatFormProfile(
  category: 'fashion',
  title: '👜 خصائص الأزياء والموضة',
  nameHint: 'مثال: حقيبة جلدية نسائية',
  featuresHint: 'خامة فاخرة\nتصميم أنيق\nمناسب لجميع المناسبات',
  showSizes: true,
  showColors: true,
  groups: <CatFieldGroup>[
    CatFieldGroup(
      title: 'تفاصيل المنتج',
      fields: <CatFieldDef>[
        CatFieldDef(
          key: 'gender',
          label: 'الفئة',
          kind: CatFieldKind.choice,
          choices: <String>['رجالي', 'نسائي', 'أطفال', 'للجنسين'],
        ),
        CatFieldDef(
          key: 'material',
          label: 'الخامة',
          kind: CatFieldKind.choice,
          choices: <String>[
            'قطن',
            'كتان',
            'جلد طبيعي',
            'جلد صناعي',
            'بوليستر',
            'حرير',
            'صوف',
            'دنيم',
            'شيفون',
            'معدن',
            'أخرى',
          ],
        ),
        CatFieldDef(
          key: 'season',
          label: 'الموسم',
          kind: CatFieldKind.choice,
          choices: <String>['صيفي', 'شتوي', 'ربيعي / خريفي', 'جميع المواسم'],
        ),
        CatFieldDef(
          key: 'fit',
          label: 'القصة',
          kind: CatFieldKind.choice,
          choices: <String>['ضيق', 'عادي', 'واسع', 'Oversize', 'غير محدد'],
        ),
        CatFieldDef(
          key: 'sizeSystem',
          label: 'نظام المقاسات',
          kind: CatFieldKind.choice,
          choices: <String>[
            'XS - XXL',
            'أرقام أوروبية (36-52)',
            'أرقام أمريكية',
            'مقاس موحد',
            'مقاسات الأطفال',
          ],
        ),
        CatFieldDef(
          key: 'pattern',
          label: 'النقشة / التصميم',
          kind: CatFieldKind.choice,
          choices: <String>['سادة', 'مقلم', 'منقط', 'مطبوع', 'مطرز', 'أخرى'],
        ),
        CatFieldDef(
          key: 'occasion',
          label: 'المناسبة',
          kind: CatFieldKind.choice,
          choices: <String>['يومي', 'عمل', 'رسمي', 'رياضي', 'مناسبات', 'جميع المناسبات'],
        ),
        CatFieldDef(
          key: 'dimensions',
          label: 'الأبعاد',
          hint: 'مثال: 30 × 20 × 10 سم',
        ),
        CatFieldDef(
          key: 'warranty',
          label: 'الضمان',
          kind: CatFieldKind.choice,
          choices: <String>['بدون ضمان', 'أسبوع', 'شهر', '3 أشهر', '6 أشهر', 'سنة'],
        ),
        CatFieldDef(
          key: 'countryOfOrigin',
          label: 'بلد المنشأ',
          hint: 'مثال: تركيا',
        ),
        CatFieldDef(
          key: 'care',
          label: 'إرشادات العناية',
          kind: CatFieldKind.multiline,
          hint: 'مثال: غسيل بارد، لا يُستخدم المجفف',
        ),
      ],
    ),
  ],
);

// ───────────────────────── 3) الملابس والإكسسوارات ─────────────────────────

const CatFormProfile _clothingProfile = CatFormProfile(
  category: 'clothing',
  title: '👕 خصائص الملابس والإكسسوارات',
  nameHint: 'مثال: قميص قطني رجالي',
  featuresHint: 'قطن 100%\nمقاس مريح\nثابت اللون بعد الغسيل',
  showSizes: true,
  showKidSizes: true,
  showColors: true,
  groups: <CatFieldGroup>[
    CatFieldGroup(
      title: 'تفاصيل الملابس',
      fields: <CatFieldDef>[
        CatFieldDef(
          key: 'gender',
          label: 'الفئة',
          kind: CatFieldKind.choice,
          choices: <String>['رجالي', 'نسائي', 'أطفال', 'للجنسين'],
        ),
        CatFieldDef(
          key: 'material',
          label: 'الخامة',
          kind: CatFieldKind.choice,
          choices: <String>[
            'قطن',
            'كتان',
            'بوليستر',
            'حرير',
            'صوف',
            'دنيم',
            'شيفون',
            'مخلوط',
            'أخرى',
          ],
        ),
        CatFieldDef(
          key: 'season',
          label: 'الموسم',
          kind: CatFieldKind.choice,
          choices: <String>['صيفي', 'شتوي', 'ربيعي / خريفي', 'جميع المواسم'],
        ),
        CatFieldDef(
          key: 'fit',
          label: 'القصة',
          kind: CatFieldKind.choice,
          choices: <String>['ضيق', 'عادي', 'واسع', 'Oversize', 'غير محدد'],
        ),
        CatFieldDef(
          key: 'sleeve',
          label: 'نوع الكم',
          kind: CatFieldKind.choice,
          choices: <String>['بدون أكمام', 'قصير', 'طويل', '3/4', 'غير محدد'],
        ),
        CatFieldDef(
          key: 'sizeSystem',
          label: 'نظام المقاسات',
          kind: CatFieldKind.choice,
          choices: <String>[
            'XS - XXL',
            'أرقام أوروبية (36-52)',
            'أرقام أمريكية',
            'مقاس موحد',
            'مقاسات الأطفال',
          ],
        ),
        CatFieldDef(
          key: 'pattern',
          label: 'النقشة / التصميم',
          kind: CatFieldKind.choice,
          choices: <String>['سادة', 'مقلم', 'منقط', 'مطبوع', 'مطرز', 'أخرى'],
        ),
        CatFieldDef(
          key: 'neckline',
          label: 'فتحة الرقبة',
          kind: CatFieldKind.choice,
          choices: <String>['دائرية', 'V', 'قارب', 'بولو', 'بدون ياقة', 'أخرى'],
        ),
        CatFieldDef(
          key: 'occasion',
          label: 'المناسبة',
          kind: CatFieldKind.choice,
          choices: <String>['يومي', 'عمل', 'رسمي', 'رياضي', 'مناسبات', 'جميع المناسبات'],
        ),
        CatFieldDef(
          key: 'countryOfOrigin',
          label: 'بلد المنشأ',
          hint: 'مثال: الصين',
        ),
        CatFieldDef(
          key: 'care',
          label: 'إرشادات العناية',
          kind: CatFieldKind.multiline,
          hint: 'مثال: غسيل بارد، كي على حرارة منخفضة',
        ),
      ],
    ),
  ],
);

// ───────────────────────── 4) الأحذية والحقائب ─────────────────────────

const CatFormProfile _shoesBagsProfile = CatFormProfile(
  category: 'shoes_bags',
  title: '👟 خصائص الأحذية والحقائب',
  nameHint: 'مثال: حذاء رياضي رجالي',
  featuresHint: 'خفيف ومريح\nنعل مضاد للانزلاق\nخامة متينة',
  showShoeSizes: true,
  showColors: true,
  groups: <CatFieldGroup>[
    CatFieldGroup(
      title: 'تفاصيل الحذاء / الحقيبة',
      fields: <CatFieldDef>[
        CatFieldDef(
          key: 'productType',
          label: 'نوع المنتج',
          kind: CatFieldKind.choice,
          choices: <String>[
            'حذاء رجالي',
            'حذاء نسائي',
            'حذاء رياضي',
            'حذاء أطفال',
            'حقيبة',
            'حقيبة ظهر',
            'محفظة',
            'أخرى',
          ],
        ),
        CatFieldDef(
          key: 'gender',
          label: 'الفئة',
          kind: CatFieldKind.choice,
          choices: <String>['رجالي', 'نسائي', 'أطفال', 'للجنسين'],
        ),
        CatFieldDef(
          key: 'material',
          label: 'الخامة',
          kind: CatFieldKind.choice,
          choices: <String>[
            'جلد طبيعي',
            'جلد صناعي',
            'قماش',
            'شبك',
            'بلاستيك',
            'معدن',
            'أخرى',
          ],
        ),
        CatFieldDef(
          key: 'season',
          label: 'الموسم',
          kind: CatFieldKind.choice,
          choices: <String>['صيفي', 'شتوي', 'ربيعي / خريفي', 'جميع المواسم'],
        ),
        CatFieldDef(
          key: 'closure',
          label: 'نوع الإغلاق',
          kind: CatFieldKind.choice,
          choices: <String>['أربطة', 'سحاب', 'فيلكرو', 'زر', 'مغناطيس', 'بدون إغلاق'],
        ),
        CatFieldDef(
          key: 'heelHeight',
          label: 'ارتفاع الكعب',
          kind: CatFieldKind.number,
          unit: 'سم',
          hint: 'مثال: 3',
        ),
        CatFieldDef(
          key: 'dimensions',
          label: 'الأبعاد',
          hint: 'مثال: 30 × 20 × 10 سم',
        ),
        CatFieldDef(
          key: 'capacityL',
          label: 'السعة',
          kind: CatFieldKind.number,
          unit: 'لتر',
          hint: 'اختياري',
        ),
        CatFieldDef(
          key: 'countryOfOrigin',
          label: 'بلد المنشأ',
          hint: 'مثال: إيطاليا',
        ),
        CatFieldDef(
          key: 'care',
          label: 'إرشادات العناية',
          kind: CatFieldKind.multiline,
          hint: 'مثال: يُنظف بقطعة قماش مبللة',
        ),
      ],
    ),
  ],
);

// ───────────────────────── 5) الجمال والعطور ─────────────────────────

const CatFormProfile _beautyProfile = CatFormProfile(
  category: 'beauty',
  title: '💄 خصائص الجمال والعطور',
  nameHint: 'مثال: عطر نسائي 100 مل',
  featuresHint: 'ثبات يدوم طويلاً\nمناسب لجميع أنواع البشرة\nخالٍ من الكحول',
  showColors: true,
  groups: <CatFieldGroup>[
    CatFieldGroup(
      title: 'تفاصيل المنتج',
      fields: <CatFieldDef>[
        CatFieldDef(
          key: 'productType',
          label: 'نوع المنتج',
          kind: CatFieldKind.choice,
          choices: <String>[
            'عطر',
            'مكياج',
            'عناية بالبشرة',
            'عناية بالشعر',
            'عناية شخصية',
            'أخرى',
          ],
        ),
        CatFieldDef(
          key: 'gender',
          label: 'الفئة',
          kind: CatFieldKind.choice,
          choices: <String>['نسائي', 'رجالي', 'للجنسين', 'أطفال'],
        ),
        CatFieldDef(
          key: 'volumeMl',
          label: 'الحجم',
          kind: CatFieldKind.number,
          unit: 'مل',
          hint: 'مثال: 100',
        ),
        CatFieldDef(
          key: 'concentration',
          label: 'تركيز العطر',
          kind: CatFieldKind.choice,
          choices: <String>[
            'Parfum',
            'Eau de Parfum',
            'Eau de Toilette',
            'Eau de Cologne',
            'غير محدد',
          ],
        ),
        CatFieldDef(
          key: 'scentFamily',
          label: 'عائلة العطر',
          kind: CatFieldKind.choice,
          choices: <String>['زهري', 'خشبي', 'حمضي', 'شرقي', 'منعش', 'جلدي', 'غير محدد'],
        ),
        CatFieldDef(
          key: 'skinType',
          label: 'نوع البشرة',
          kind: CatFieldKind.choice,
          choices: <String>[
            'جميع أنواع البشرة',
            'دهنية',
            'جافة',
            'مختلطة',
            'حساسة',
          ],
        ),
        CatFieldDef(
          key: 'hairType',
          label: 'نوع الشعر',
          kind: CatFieldKind.choice,
          choices: <String>[
            'جميع أنواع الشعر',
            'جاف',
            'دهني',
            'عادي',
            'مصبوغ',
            'تالف',
          ],
        ),
        CatFieldDef(
          key: 'expiryDate',
          label: 'تاريخ الانتهاء',
          kind: CatFieldKind.date,
          hint: 'YYYY-MM-DD',
        ),
        CatFieldDef(
          key: 'countryOfOrigin',
          label: 'بلد المنشأ',
          hint: 'مثال: فرنسا',
        ),
        CatFieldDef(
          key: 'usage',
          label: 'طريقة الاستخدام',
          kind: CatFieldKind.multiline,
          hint: 'مثال: يُرش على مناطق النبض',
        ),
        CatFieldDef(
          key: 'ingredients',
          label: 'المكونات',
          kind: CatFieldKind.multiline,
          hint: 'المكونات الرئيسية',
        ),
      ],
    ),
  ],
);

// ───────────────────────── 6) الأطفال والرياضة ─────────────────────────

const CatFormProfile _kidsSportsProfile = CatFormProfile(
  category: 'kids_sports',
  title: '🧸 خصائص الأطفال والرياضة',
  nameHint: 'مثال: كرة قدم أو لعبة تعليمية',
  featuresHint: 'آمن للأطفال\nمواد غير سامة\nتعليمي وممتع',
  showSizes: true,
  showKidSizes: true,
  showColors: true,
  groups: <CatFieldGroup>[
    CatFieldGroup(
      title: 'تفاصيل المنتج',
      fields: <CatFieldDef>[
        CatFieldDef(
          key: 'productType',
          label: 'نوع المنتج',
          kind: CatFieldKind.choice,
          choices: <String>[
            'لعبة أطفال',
            'ملابس أطفال',
            'أدوات رياضية',
            'أجهزة لياقة',
            'دراجة / سكوتر',
            'أخرى',
          ],
        ),
        CatFieldDef(
          key: 'ageGroup',
          label: 'الفئة العمرية',
          kind: CatFieldKind.choice,
          choices: <String>[
            'حديثي الولادة',
            '0-2 سنة',
            '3-5 سنوات',
            '6-8 سنوات',
            '9-12 سنة',
            '13 سنة فأكثر',
            'للكبار',
          ],
        ),
        CatFieldDef(
          key: 'gender',
          label: 'الفئة',
          kind: CatFieldKind.choice,
          choices: <String>['أطفال', 'رجالي', 'نسائي', 'للجنسين'],
        ),
        CatFieldDef(
          key: 'material',
          label: 'الخامة',
          kind: CatFieldKind.choice,
          choices: <String>[
            'بلاستيك',
            'خشب',
            'قماش',
            'معدن',
            'مطاط',
            'ورق / كرتون',
            'أخرى',
          ],
        ),
        CatFieldDef(
          key: 'activity',
          label: 'النشاط / الاستخدام',
          hint: 'مثال: كرة قدم، ألعاب تعليمية',
        ),
        CatFieldDef(
          key: 'dimensions',
          label: 'الأبعاد',
          hint: 'مثال: 60 × 40 × 30 سم',
        ),
        CatFieldDef(
          key: 'maxLoad',
          label: 'أقصى وزن يتحمله',
          kind: CatFieldKind.number,
          unit: 'كجم',
          hint: 'مثال: 30',
        ),
        CatFieldDef(
          key: 'safetyNote',
          label: 'ملاحظات السلامة',
          hint: 'مثال: مناسب لعمر 3 سنوات فأكثر',
        ),
        CatFieldDef(
          key: 'countryOfOrigin',
          label: 'بلد المنشأ',
          hint: 'مثال: الصين',
        ),
        CatFieldDef(
          key: 'care',
          label: 'إرشادات العناية / الاستخدام',
          kind: CatFieldKind.multiline,
          hint: 'طريقة العناية أو الاستخدام',
        ),
      ],
    ),
  ],
);

// ───────────────────────── 7) المنزل والأثاث ─────────────────────────

const CatFormProfile _homeProfile = CatFormProfile(
  category: 'home',
  title: '🏠 خصائص المنزل والأثاث',
  nameHint: 'مثال: طقم أواني طبخ 12 قطعة',
  featuresHint: 'خامة متينة\nتصميم عصري\nسهل التنظيف',
  showColors: true,
  showBaseWeight: true,
  groups: <CatFieldGroup>[
    CatFieldGroup(
      title: 'تفاصيل المنتج المنزلي',
      fields: <CatFieldDef>[
        CatFieldDef(
          key: 'productType',
          label: 'نوع المنتج',
          kind: CatFieldKind.choice,
          choices: <String>[
            'أدوات منزلية',
            'أدوات مطبخية',
            'أثاث',
            'ديكور',
            'مفروشات',
            'أجهزة كهربائية',
            'أخرى',
          ],
        ),
        CatFieldDef(
          key: 'room',
          label: 'الغرفة / الاستخدام',
          kind: CatFieldKind.choice,
          choices: <String>[
            'المطبخ',
            'غرفة النوم',
            'الصالة',
            'غرفة الطعام',
            'الحمام',
            'الحديقة',
            'المكتب',
            'جميع الغرف',
          ],
        ),
        CatFieldDef(
          key: 'material',
          label: 'الخامة',
          kind: CatFieldKind.choice,
          choices: <String>[
            'خشب',
            'معدن',
            'زجاج',
            'بلاستيك',
            'قماش',
            'سيراميك',
            'رخام',
            'أخرى',
          ],
        ),
        CatFieldDef(
          key: 'dimensions',
          label: 'الأبعاد',
          hint: 'مثال: 120 × 60 × 75 سم',
        ),
        CatFieldDef(
          key: 'capacityL',
          label: 'السعة',
          kind: CatFieldKind.number,
          unit: 'لتر',
          hint: 'اختياري',
        ),
        CatFieldDef(
          key: 'powerWatt',
          label: 'القدرة الكهربائية',
          kind: CatFieldKind.number,
          unit: 'واط',
          hint: 'مثال: 1500',
        ),
        CatFieldDef(
          key: 'voltage',
          label: 'الجهد الكهربائي',
          kind: CatFieldKind.choice,
          choices: <String>['110V', '220V', '220-240V', 'لا ينطبق'],
        ),
        CatFieldDef(
          key: 'pieces',
          label: 'عدد القطع',
          kind: CatFieldKind.number,
          hint: 'مثال: 12',
        ),
        CatFieldDef(
          key: 'assembly',
          label: 'التركيب',
          kind: CatFieldKind.choice,
          choices: <String>['لا يحتاج تركيب', 'تركيب بسيط', 'يحتاج فني'],
        ),
        CatFieldDef(
          key: 'warranty',
          label: 'الضمان',
          kind: CatFieldKind.choice,
          choices: <String>['بدون ضمان', 'أسبوع', 'شهر', '3 أشهر', '6 أشهر', 'سنة'],
        ),
        CatFieldDef(
          key: 'countryOfOrigin',
          label: 'بلد المنشأ',
          hint: 'مثال: تركيا',
        ),
        CatFieldDef(
          key: 'care',
          label: 'إرشادات العناية / الاستخدام',
          kind: CatFieldKind.multiline,
          hint: 'طريقة التنظيف أو الاستخدام',
        ),
      ],
    ),
  ],
);

// ───────────────────────── 8) السوبر ماركت ─────────────────────────

const CatFormProfile _supermarketProfile = CatFormProfile(
  category: 'supermarket',
  title: '🛒 بيانات المنتج الغذائي',
  nameHint: 'مثال: أرز بسمتي 5 كجم',
  featuresHint: 'طازج\nجودة عالية\nبدون مواد حافظة',
  showWeightOptions: true,
  showAddons: false,
  showPackaging: true,
  groups: <CatFieldGroup>[
    CatFieldGroup(
      title: 'البيع والوزن',
      note: 'للبيع بالجرام اختر «جرام» أو «100 جرام» كوحدة بيع، وأضف أوزان البيع بالجرام من قسم أوزان البيع أدناه.',
      fields: <CatFieldDef>[
        CatFieldDef(
          key: 'unit',
          label: 'وحدة البيع',
          kind: CatFieldKind.choice,
          choices: <String>[
            'قطعة',
            'كجم',
            'جرام',
            '100 جرام',
            'لتر',
            'مل',
            'باكيت',
            'عبوة',
            'كرتون',
            'دستة',
          ],
        ),
        CatFieldDef(
          key: 'netWeight',
          label: 'الوزن / الحجم الصافي',
          kind: CatFieldKind.number,
          hint: 'مثال: 500',
        ),
        CatFieldDef(
          key: 'netWeightUnit',
          label: 'وحدة الوزن / الحجم',
          kind: CatFieldKind.choice,
          choices: <String>['جرام', 'كجم', 'مل', 'لتر', 'قطعة'],
          note: 'تُحوَّل الجرامات تلقائياً إلى كجم في حقل الوزن القياسي.',
        ),
        CatFieldDef(
          key: 'packageType',
          label: 'نوع العبوة',
          kind: CatFieldKind.choice,
          choices: <String>[
            'عبوة بلاستيك',
            'زجاج',
            'كرتون',
            'كيس',
            'علبة معدنية',
            'صندوق',
            'أخرى',
          ],
        ),
        CatFieldDef(
          key: 'shelfLife',
          label: 'مدة الصلاحية',
          hint: 'مثال: 6 أشهر',
        ),
        CatFieldDef(
          key: 'expiryDate',
          label: 'تاريخ الانتهاء',
          kind: CatFieldKind.date,
          hint: 'YYYY-MM-DD',
        ),
      ],
    ),
    CatFieldGroup(
      title: 'بيانات غذائية وإضافية',
      fields: <CatFieldDef>[
        CatFieldDef(
          key: 'storageMethod',
          label: 'شروط التخزين',
          kind: CatFieldKind.choice,
          choices: <String>[
            'درجة حرارة الغرفة',
            'مبرد (2-6°م)',
            'مجمد (-18°م)',
            'بعيداً عن الشمس',
            'مكان جاف',
          ],
        ),
        CatFieldDef(
          key: 'countryOfOrigin',
          label: 'بلد المنشأ',
          hint: 'مثال: الهند',
        ),
        CatFieldDef(
          key: 'calories',
          label: 'السعرات الحرارية',
          kind: CatFieldKind.number,
          unit: 'سعرة / 100 جم',
          hint: 'مثال: 120',
        ),
        CatFieldDef(
          key: 'allergens',
          label: 'مسببات الحساسية',
          hint: 'مثال: يحتوي على جلوتين / مكسرات',
        ),
        CatFieldDef(
          key: 'ingredients',
          label: 'المكونات',
          kind: CatFieldKind.multiline,
          hint: 'المكونات الرئيسية',
        ),
      ],
    ),
  ],
);

// ───────────────────────── احتياطي للأقسام غير المعروفة ─────────────────────────

const CatFormProfile _fallbackProfile = CatFormProfile(
  category: '',
  title: '📋 خصائص المنتج',
  nameHint: 'اسم المنتج',
  showSizes: true,
  showKidSizes: true,
  showShoeSizes: true,
  showRamStorage: true,
  showWeightOptions: true,
  showColors: true,
  showBaseWeight: true,
  showPackaging: true,
  showAddons: true,
);

/// يرجع ملف الحقول المناسب للقسم (مع توحيد المرادفات).
CatFormProfile catFormProfile(String? rawCategory) {
  var cat = preferredWriteCategory((rawCategory ?? '').trim());
  if (cat == 'accessories') cat = 'clothing';
  switch (cat) {
    case 'electronics':
      return _electronicsProfile;
    case 'fashion':
      return _fashionProfile;
    case 'clothing':
      return _clothingProfile;
    case 'shoes_bags':
      return _shoesBagsProfile;
    case 'beauty':
      return _beautyProfile;
    case 'kids_sports':
      return _kidsSportsProfile;
    case 'home':
      return _homeProfile;
    case 'supermarket':
      return _supermarketProfile;
    default:
      return _fallbackProfile;
  }
}
