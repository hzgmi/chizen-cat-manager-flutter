import 'cat_cats.dart';
import 'models.dart';

/// ───────────────────────── كتالوج نماذج الإضافة (مطابق للموقع) ─────────────────────────
///
/// نفس قوائم الماركات والأقسام الفرعية والمقاسات والقيم المستخدمة في
/// chizen-admin-panel/cat-manager-final.html حتى يُحفظ المنتج بنفس الحقول
/// التي يتوقعها المتجر ولوحة الإدارة.

class CatBrand {
  const CatBrand(this.en, this.ar);

  final String en;
  final String ar;
}

const List<CatBrand> kBrandsFashion = [
  CatBrand('Nike', 'نايك'),
  CatBrand('Adidas', 'أديداس'),
  CatBrand('Zara', 'زارا'),
  CatBrand('H&M', 'إتش آند إم'),
  CatBrand('Uniqlo', 'يونيكلو'),
  CatBrand("Levi's", 'ليفايس'),
  CatBrand('Puma', 'بوما'),
  CatBrand('Gucci', 'غوتشي'),
];

const List<CatBrand> kBrandsShoes = [
  CatBrand('Nike', 'نايك'),
  CatBrand('Adidas', 'أديداس'),
  CatBrand('Puma', 'بوما'),
  CatBrand('New Balance', 'نيو بالانس'),
  CatBrand('Converse', 'كونفرس'),
  CatBrand('Vans', 'فانز'),
  CatBrand('Reebok', 'ريبوك'),
];

const List<CatBrand> kBrandsAccessories = [
  CatBrand('Rolex', 'رولكس'),
  CatBrand('Cartier', 'كارتييه'),
  CatBrand('Ray-Ban', 'راي بان'),
];

const List<CatBrand> kBrandsElectronics = [
  CatBrand('Apple', 'آبل'),
  CatBrand('Samsung', 'سامسونج'),
  CatBrand('Sony', 'سوني'),
  CatBrand('Huawei', 'هواوي'),
  CatBrand('Xiaomi', 'شاومي'),
  CatBrand('LG', 'إل جي'),
];

const List<CatBrand> kBrandsKids = [
  CatBrand('Disney', 'ديزني'),
  CatBrand('Barbie', 'باربي'),
];

const List<CatBrand> kBrandsSupermarket = [
  CatBrand('Almarai', 'المراعي'),
  CatBrand('Nadec', 'نادك'),
  CatBrand('Nestlé', 'نستله'),
  CatBrand('Unilever', 'يونيليفر'),
];

const List<CatBrand> kBrandsHome = [
  CatBrand('IKEA', 'ايكيا'),
  CatBrand('Philips', 'فيليبس'),
  CatBrand('Tefal', 'تيفال'),
  CatBrand('Moulinex', 'مولينكس'),
  CatBrand('Bosch', 'بوش'),
];

const List<CatBrand> kBrandsBeauty = [
  CatBrand("L'Oréal", 'لوريال'),
  CatBrand('Nivea', 'نيفيا'),
  CatBrand('Chanel', 'شانيل'),
  CatBrand('Dior', 'ديور'),
  CatBrand('Maybelline', 'ميبيلين'),
];

/// نفس خريطة getCategoryBrands في الموقع (بعد توحيد مرادفات الأقسام).
List<CatBrand> categoryBrands(String? cat) {
  switch (preferredWriteCategory((cat ?? '').trim())) {
    case 'electronics':
      return kBrandsElectronics;
    case 'fashion':
      return kBrandsFashion;
    case 'clothing':
      return kBrandsAccessories;
    case 'shoes_bags':
      return kBrandsShoes;
    case 'beauty':
      return kBrandsBeauty;
    case 'kids_sports':
      return kBrandsKids;
    case 'home':
      return kBrandsHome;
    case 'supermarket':
      return kBrandsSupermarket;
    default:
      return const <CatBrand>[];
  }
}

/// الأقسام الفرعية الافتراضية لكل قسم (نفس DEFAULT_SUBS في الموقع).
const Map<String, List<Map<String, String>>> kDefaultSubcats = {
  'electronics': [
    {'key': 'phones', 'name': 'الهواتف'},
    {'key': 'phone_accessories', 'name': 'إكسسوارات الهواتف'},
    {'key': 'computers', 'name': 'كمبيوتر ولابتوب'},
    {'key': 'tablets', 'name': 'تابلت'},
    {'key': 'audio', 'name': 'سماعات وصوتيات'},
    {'key': 'gaming', 'name': 'ألعاب'},
    {'key': 'cameras', 'name': 'كاميرات'},
    {'key': 'smart_watches', 'name': 'ساعات ذكية'},
  ],
  'fashion': [
    {'key': 'men_fashion', 'name': 'أزياء رجالية'},
    {'key': 'women_fashion', 'name': 'أزياء نسائية'},
    {'key': 'bags', 'name': 'شنط'},
    {'key': 'watches', 'name': 'ساعات'},
    {'key': 'sunglasses', 'name': 'نظارات'},
    {'key': 'jewelry', 'name': 'مجوهرات'},
  ],
  'clothing': [
    {'key': 'men_clothing', 'name': 'ملابس رجالية'},
    {'key': 'women_clothing', 'name': 'ملابس نسائية'},
    {'key': 'kids_clothing', 'name': 'ملابس أطفال'},
    {'key': 'accessories', 'name': 'إكسسوارات'},
  ],
  'shoes_bags': [
    {'key': 'men_shoes', 'name': 'أحذية رجالية'},
    {'key': 'women_shoes', 'name': 'أحذية نسائية'},
    {'key': 'sports_shoes', 'name': 'أحذية رياضية'},
    {'key': 'bags', 'name': 'شنط'},
    {'key': 'wallets', 'name': 'محافظ'},
  ],
  'beauty': [
    {'key': 'perfumes', 'name': 'عطور'},
    {'key': 'makeup', 'name': 'مكياج'},
    {'key': 'skincare', 'name': 'العناية بالبشرة'},
    {'key': 'hair_care', 'name': 'العناية بالشعر'},
  ],
  'kids_sports': [
    {'key': 'kids_toys', 'name': 'ألعاب أطفال'},
    {'key': 'kids_clothing', 'name': 'ملابس أطفال'},
    {'key': 'sports_tools', 'name': 'أدوات رياضية'},
    {'key': 'fitness', 'name': 'لياقة بدنية'},
  ],
  'home': [
    {'key': 'home_tools', 'name': 'أدوات منزلية'},
    {'key': 'home_kitchen', 'name': 'أدوات مطبخية'},
    {'key': 'furniture', 'name': 'أثاث'},
    {'key': 'decor', 'name': 'ديكور'},
    {'key': 'bedding', 'name': 'مفروشات'},
  ],
  'supermarket': [
    {'key': 'food', 'name': 'مواد غذائية'},
    {'key': 'drinks', 'name': 'مشروبات'},
    {'key': 'cleaning', 'name': 'مواد تنظيف'},
    {'key': 'personal_care', 'name': 'عناية شخصية'},
  ],
};

/// مقاسات الملابس الأساسية (نفس شبكة الموقع).
const List<String> kClothingSizes = ['XS', 'S', 'M', 'L', 'XL', 'XXL'];

/// مقاسات الأطفال والرضّع (من أسبوع إلى 12 سنة) — نفس خيارات الموقع.
const List<String> kKidSizeOptions = [
  '0-4 أسابيع',
  '1-3 أشهر',
  '3-6 أشهر',
  '6-9 أشهر',
  '9-12 أشهر',
  '18 شهر',
  'سنتان',
  '3 سنوات',
  '4 سنوات',
  '5 سنوات',
  '6 سنوات',
  '7 سنوات',
  '8 سنوات',
  '9 سنوات',
  '10 سنوات',
  '11 سنة',
  '12 سنة',
];

/// مقاسات الأحذية (38 - 45).
const List<String> kShoeSizeOptions = [
  '38',
  '39',
  '40',
  '41',
  '42',
  '43',
  '44',
  '45',
];

const List<String> kRamValues = [
  '2GB',
  '3GB',
  '4GB',
  '6GB',
  '8GB',
  '12GB',
  '16GB',
];

const List<String> kStorageValues = [
  '32GB',
  '64GB',
  '128GB',
  '256GB',
  '512GB',
  '1TB',
];

/// أوزان السوبر ماركت (1 - 50 كجم) كنصوص.
final List<String> kWeightValues =
    List<String>.generate(50, (i) => '${i + 1}', growable: false);

const List<String> kColorPresets = [
  '#ef4444',
  '#f97316',
  '#f59e0b',
  '#84cc16',
  '#10b981',
  '#06b6d4',
  '#3b82f6',
  '#8b5cf6',
  '#ec4899',
  '#111827',
  '#9ca3af',
  '#ffffff',
];

/// ألوان جاهزة بأسمائها العربية (نفس قائمة PREDEFINED_COLORS في الموقع).
class CatColorPreset {
  const CatColorPreset(this.name, this.hex);

  final String name;
  final String hex;
}

const List<CatColorPreset> kNamedColorPresets = [
  CatColorPreset('أحمر', '#ef4444'),
  CatColorPreset('أزرق', '#3b82f6'),
  CatColorPreset('أخضر', '#10b981'),
  CatColorPreset('أسود', '#000000'),
  CatColorPreset('أبيض', '#ffffff'),
  CatColorPreset('رمادي', '#6b7280'),
  CatColorPreset('ذهبي', '#f59e0b'),
  CatColorPreset('فضي', '#cbd5e1'),
  CatColorPreset('بنفسجي', '#8b5cf6'),
  CatColorPreset('وردي', '#ec4899'),
  CatColorPreset('بني', '#92400e'),
  CatColorPreset('بيج', '#fcd34d'),
];

/// هل المنتج آيفون؟ (آيفون = تخزين فقط بدون رام) — نفس دالة الموقع.
bool isIphoneProduct(String? brand, String? name) {
  final b = (brand ?? '').toLowerCase();
  final n = (name ?? '').toLowerCase();
  return b.contains('apple') ||
      b.contains('أبل') ||
      b.contains('ابل') ||
      n.contains('iphone') ||
      n.contains('آيفون') ||
      n.contains('ايفون');
}

/// هل المورد يخدم قسم مدير القسم؟ (نفس منطق fillSuppliers في الموقع،
/// مع اعتبار المورد غير المرتبط بأقسام متاحاً للجميع للتوافق مع البيانات القديمة).
bool supplierMatchesCategory(Map<String, dynamic> s, String? myCat) {
  final cat = preferredWriteCategory((myCat ?? '').trim());
  if (cat.isEmpty) return true;

  final catsRaw = s['categories'];
  var hadList = false;
  if (catsRaw is List) {
    for (final x in catsRaw) {
      final c = asString(x).trim();
      if (c.isEmpty) continue;
      hadList = true;
      if (sameCatGroup(c, cat)) return true;
    }
  }
  if (hadList) return false;

  final c1 = asString(s['category']).trim();
  final c2 = asString(s['cat']).trim();
  if (c1.isNotEmpty || c2.isNotEmpty) {
    return (c1.isNotEmpty && sameCatGroup(c1, cat)) ||
        (c2.isNotEmpty && sameCatGroup(c2, cat));
  }
  // لا معلومة قسم → نعرضه (توافق مع القديم).
  return true;
}
