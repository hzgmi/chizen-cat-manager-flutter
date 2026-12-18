import 'models.dart';

/// ───────────────────────── الأقسام والمرادفات ─────────────────────────
///
/// المرادفات هنا مطابقة تماماً لدالة catAliases في chizen-app/firestore.rules:
/// - kids_sports | kids | sports | games | toys
/// - home | tools | furniture
/// - clothing | clothes
/// - shoes_bags | shoes
/// - beauty | perfume | cosmetics
/// - supermarket | food | groceries | school
/// - أي قيمة أخرى: نفسها فقط (مثل fashion و accessories)

/// خيارات الأقسام الأساسية الثمانية (نفس مفاتيح لوحة الإدارة) — تُستخدم
/// لاختيار المدير العام للقسم الذي يريد إدارته من داخل التطبيق.
class CatChoice {
  const CatChoice(this.key, this.label, this.emoji);

  final String key;
  final String label;
  final String emoji;
}

const List<CatChoice> kCatChoices = [
  CatChoice('electronics', 'الإلكترونيات والهواتف', '📱'),
  CatChoice('fashion', 'الأزياء والموضة', '👜'),
  CatChoice('clothing', 'الملابس والإكسسوارات', '👕'),
  CatChoice('shoes_bags', 'الأحذية والحقائب', '👟'),
  CatChoice('beauty', 'الجمال والعطور', '💄'),
  CatChoice('kids_sports', 'الأطفال والرياضة', '🧸'),
  CatChoice('home', 'المنزل والأثاث', '🏠'),
  CatChoice('supermarket', 'السوبر ماركت', '🛒'),
];

const Map<String, String> kCatDisplayNames = {
  'electronics': 'الإلكترونيات',
  'fashion': 'الأزياء',
  'clothing': 'الملابس',
  'clothes': 'الملابس',
  'shoes_bags': 'الأحذية والحقائب',
  'shoes': 'الأحذية والحقائب',
  'beauty': 'التجميل والعطور',
  'perfume': 'العطور',
  'cosmetics': 'مستحضرات التجميل',
  'kids_sports': 'الأطفال والرياضة',
  'kids': 'الأطفال',
  'sports': 'الرياضة',
  'games': 'الألعاب',
  'toys': 'الألعاب',
  'home': 'المنزل والأثاث',
  'tools': 'الأدوات',
  'furniture': 'الأثاث',
  'supermarket': 'السوبرماركت',
  'food': 'الأغذية',
  'groceries': 'البقالة',
  'school': 'المدرسية',
  'accessories': 'الإكسسوارات',
};

/// مفاتيح الكتابة المفضّلة (نفس خريطة اللوحة القديمة) — مع حماية:
/// لا نكتب مفتاحاً غير موجود في catAliases(myCat) حتى لا ترفضه القواعد.
const Map<String, String> kPreferredWriteKeys = {
  'shoes': 'shoes_bags',
  'perfume': 'beauty',
  'cosmetics': 'beauty',
  'accessories': 'clothing',
  'kids': 'kids_sports',
  'sports': 'kids_sports',
  'games': 'kids_sports',
  'toys': 'kids_sports',
  'clothes': 'clothing',
  'tools': 'home',
  'furniture': 'home',
  'food': 'supermarket',
  'groceries': 'supermarket',
  'school': 'supermarket',
};

List<String> catAliases(String? cat) {
  final c = (cat ?? '').trim();
  if (c.isEmpty) return const <String>[];
  if (const {'kids_sports', 'kids', 'sports', 'games', 'toys'}.contains(c)) {
    return const ['kids_sports', 'kids', 'sports', 'games', 'toys'];
  }
  if (const {'home', 'tools', 'furniture'}.contains(c)) {
    return const ['home', 'tools', 'furniture'];
  }
  if (const {'clothing', 'clothes'}.contains(c)) {
    return const ['clothing', 'clothes'];
  }
  if (const {'shoes_bags', 'shoes'}.contains(c)) {
    return const ['shoes_bags', 'shoes'];
  }
  if (const {'beauty', 'perfume', 'cosmetics'}.contains(c)) {
    return const ['beauty', 'perfume', 'cosmetics'];
  }
  if (const {'supermarket', 'food', 'groceries', 'school'}.contains(c)) {
    return const ['supermarket', 'food', 'groceries', 'school'];
  }
  return <String>[c];
}

bool sameCatGroup(String? a, String? b) {
  final target = (b ?? '').trim();
  if (target.isEmpty) return false;
  final value = (a ?? '').trim();
  if (value.isEmpty) return false;
  return catAliases(target).contains(value);
}

String preferredWriteCategory(String myCat) {
  final c = myCat.trim();
  if (c.isEmpty) return '';
  final candidate = kPreferredWriteKeys[c] ?? c;
  return catAliases(c).contains(candidate) ? candidate : c;
}

String catDisplayName(String? cat, [Map<String, String> names = const {}]) {
  final raw = (cat ?? '').trim();
  if (raw.isEmpty) return '';
  final exact = (names[raw] ?? '').trim();
  if (exact.isNotEmpty) return exact;
  final pref = preferredWriteCategory(raw);
  final prefName = (names[pref] ?? '').trim();
  if (prefName.isNotEmpty) return prefName;
  for (final k in catAliases(raw)) {
    final n = (names[k] ?? '').trim();
    if (n.isNotEmpty) return n;
  }
  return kCatDisplayNames[pref] ?? kCatDisplayNames[raw] ?? raw;
}

/// ───────────────────────── حالات الطلب والقسم ─────────────────────────

class CatOrderCardView {
  const CatOrderCardView({
    required this.label,
    required this.tone,
    required this.card,
  });

  final String label;
  final String tone;
  final String card; // pending | approved | rejected
}

String orderRawStatus(Map<String, dynamic> d) {
  final s = asString(d['status']).trim();
  if (s.isNotEmpty) return s.toLowerCase();
  final w = asString(d['workflowStatus']).trim();
  if (w.isNotEmpty) return w.toLowerCase();
  return 'pending';
}

List<String> allCategoryKeys(Map<String, dynamic> d) {
  final cats = d['categories'];
  if (cats is Map) {
    return cats.keys.map((k) => k.toString()).toList(growable: false);
  }
  return const <String>[];
}

List<String> myCategoryKeys(Map<String, dynamic> d, String myCat) {
  final out = <String>[];
  void push(dynamic k) {
    final key = asString(k).trim();
    if (key.isNotEmpty && sameCatGroup(key, myCat) && !out.contains(key)) {
      out.add(key);
    }
  }

  final cats = d['categories'];
  if (cats is Map) cats.keys.forEach(push);
  final st = d['categoryStatus'];
  if (st is Map) st.keys.forEach(push);
  return out;
}

String categoryState(Map<String, dynamic> d, String key) {
  final st = d['categoryStatus'];
  if (st is Map) {
    final v = asString(st[key]).trim();
    if (v.isNotEmpty) return v;
  }
  final cats = d['categories'];
  if (cats is Map) {
    final g = asMap(cats[key]);
    final v = asString(g['status']).trim();
    if (v.isNotEmpty) return v;
  }
  return 'pending';
}

bool categoryConfirmed(Map<String, dynamic> d, String key) {
  final s = categoryState(d, key);
  return s == 'confirmed' || s == 'ready' || s == 'approved';
}

bool paymentVerifiedForFulfillment(Map<String, dynamic> d) {
  final p = asMap(d['payment']);
  final ps = asString(p['status']).trim().toLowerCase();
  final s = asString(d['status']).trim().toLowerCase();
  final w = asString(d['workflowStatus']).trim().toLowerCase();
  final payStatus = asString(d['paymentStatus']).trim().toLowerCase();
  final method = asString(d['paymentMethod']).trim().toLowerCase();
  final pm = asString(p['method']).trim().toLowerCase();
  return ps == 'verified' ||
      ps == 'cod' ||
      payStatus == 'verified' ||
      payStatus == 'paid' ||
      method == 'cod' ||
      pm == 'cod' ||
      s == 'payment_verified' ||
      s == 'confirmed' ||
      s == 'approved' ||
      w == 'awaiting_categories' ||
      w == 'ready_for_pickup';
}

CatOrderCardView orderCardView(Map<String, dynamic> d, String myCat) {
  final rawStatus = orderRawStatus(d);
  if (rawStatus == 'rejected' ||
      rawStatus == 'payment_rejected' ||
      rawStatus == 'category_rejected') {
    return const CatOrderCardView(label: '❌ مرفوضة', tone: 'red', card: 'rejected');
  }
  final mine = myCategoryKeys(d, myCat);
  final mineOk = mine.isNotEmpty && mine.every((k) => categoryConfirmed(d, k));
  if (mineOk) {
    final all = allCategoryKeys(d);
    final allOk = all.isNotEmpty && all.every((k) => categoryConfirmed(d, k));
    if (!allOk) {
      return const CatOrderCardView(
        label: '✅ تم تأكيد قسمك',
        tone: 'green',
        card: 'approved',
      );
    }
  }
  final s = orderRawStatus(d);
  if (s == 'pending' || s == 'awaiting_verification' || s == 'payment_verified') {
    return const CatOrderCardView(label: '⏳ انتظار', tone: 'amber', card: 'pending');
  }
  if (s == 'approved') {
    return const CatOrderCardView(label: '✅ مقبولة', tone: 'green', card: 'approved');
  }
  if (s == 'confirmed' || s == 'awaiting_categories') {
    return const CatOrderCardView(
      label: '💳 تم الدفع — بانتظار التأكيد',
      tone: 'blue',
      card: 'pending',
    );
  }
  if (s == 'ready_for_pickup' || s == 'preparing') {
    return const CatOrderCardView(label: '✅ مقبولة', tone: 'green', card: 'approved');
  }
  if (s == 'rejected' || s == 'payment_rejected' || s == 'category_rejected') {
    return const CatOrderCardView(label: '❌ مرفوضة', tone: 'red', card: 'rejected');
  }
  return CatOrderCardView(label: s, tone: 'violet', card: 'pending');
}

String orderCustomerName(Map<String, dynamic> d) {
  final v = _firstNonEmpty([
    asString(d['customerName']),
    asString(d['name']),
    asString(d['customer']),
    asString(d['userName']),
  ]);
  return v.isEmpty ? 'عميل' : v;
}

String orderPhoneNumber(Map<String, dynamic> d) {
  return _firstNonEmpty([
    asString(d['phone']),
    asString(d['customerPhone']),
    asString(d['userPhone']),
  ]);
}

double orderTotalValue(Map<String, dynamic> d) {
  final t = asDouble(d['total']);
  if (t != 0) return t;
  return asDouble(d['subtotal']);
}

DateTime orderDateValue(Map<String, dynamic> d) {
  return firstDate([d['createdAt'], d['date'], d['updatedAt']]) ??
      DateTime.fromMillisecondsSinceEpoch(0);
}

bool catTruthy(dynamic v) {
  if (v == null) return false;
  if (v is bool) return v;
  if (v is num) return v != 0;
  final s = v.toString().trim().toLowerCase();
  return s == 'true' || s == '1' || s == 'yes' || s == 'on';
}

bool isPendingForBulk(Map<String, dynamic> d) {
  final s = orderRawStatus(d);
  return s == 'pending' ||
      s == 'awaiting_verification' ||
      s == 'payment_verified';
}

/// ───────────────────────── أصناف الطلب ضمن قسم المدير ─────────────────────────

String itemStatus(Map<String, dynamic> item) {
  final s = asString(item['status']).trim();
  return s.isEmpty ? 'pending' : s;
}

String nextItemStatus(String current) {
  if (current == 'pending') return 'ok';
  if (current == 'ok') return 'no';
  return 'pending';
}

String itemSpecsText(Map<String, dynamic> item) {
  final parts = <String>[];
  final size = asString(item['size']).trim();
  if (size.isNotEmpty) parts.add('📏 $size');
  final color = item['color'];
  if (color != null) {
    if (color is Map) {
      final n = asString(color['name'] ?? color['hex']).trim();
      if (n.isNotEmpty) parts.add('🎨 $n');
    } else {
      final c = asString(color).trim();
      if (c.isNotEmpty) parts.add('🎨 $c');
    }
  }
  final ram = asString(item['ram']).trim();
  if (ram.isNotEmpty) parts.add('🧠 $ram');
  final storage = asString(item['storage']).trim();
  if (storage.isNotEmpty) parts.add('💾 $storage');
  final weight = asString(item['weight']).trim();
  if (weight.isNotEmpty) parts.add('⚖️ $weight');
  return parts.join(' • ');
}

String? itemCategoryRaw(
  Map<String, dynamic> item,
  Map<String, Map<String, dynamic>> productsById,
) {
  final direct = asString(item['category']).trim();
  if (direct.isNotEmpty) return direct;
  final cat = asString(item['cat']).trim();
  if (cat.isNotEmpty) return cat;
  final cats = item['categories'];
  if (cats is List && cats.isNotEmpty) {
    final c = asString(cats.first).trim();
    if (c.isNotEmpty) return c;
  }
  final pid1 = asString(item['productId']).trim();
  final pid2 = asString(item['id']).trim();
  final p = (pid1.isNotEmpty ? productsById[pid1] : null) ??
      (pid2.isNotEmpty ? productsById[pid2] : null);
  if (p != null) {
    final pc = asString(p['category']).trim();
    if (pc.isNotEmpty) return pc;
  }
  return null;
}

class CatItemRef {
  const CatItemRef({
    required this.categoryKey,
    required this.index,
    required this.raw,
    required this.orderItem,
  });

  /// مفتاح القسم داخل order.categories، أو null للطلبات القديمة (order.items).
  final String? categoryKey;
  final int index;
  final Map<String, dynamic> raw;
  final OrderItem orderItem;

  String get status => itemStatus(raw);
  String get productId => orderItem.productId;
}

List<CatItemRef> catOrderItems(
  Map<String, dynamic> d,
  String myCat,
  Map<String, Map<String, dynamic>> productsById,
) {
  final out = <CatItemRef>[];
  final cats = d['categories'];
  if (cats is Map) {
    for (final k in myCategoryKeys(d, myCat)) {
      final group = asMap(cats[k]);
      final items = asList(group['items']);
      for (var i = 0; i < items.length; i++) {
        final it = items[i];
        if (it is Map) {
          final raw = asMap(it);
          out.add(CatItemRef(
            categoryKey: k,
            index: i,
            raw: raw,
            orderItem: OrderItem(raw),
          ));
        }
      }
    }
  }
  if (out.isNotEmpty) return out;

  // احتياطي للطلبات القديمة: فلترة items حسب قسم المنتج
  final items = asList(d['items']);
  for (var i = 0; i < items.length; i++) {
    final it = items[i];
    if (it is! Map) continue;
    final raw = asMap(it);
    final c = itemCategoryRaw(raw, productsById);
    if (c != null && sameCatGroup(c, myCat)) {
      out.add(CatItemRef(
        categoryKey: null,
        index: i,
        raw: raw,
        orderItem: OrderItem(raw),
      ));
    }
  }
  return out;
}

class DerivedCategoryGroup {
  DerivedCategoryGroup();
  final List<Map<String, dynamic>> items = [];
  double subtotal = 0;
}

Map<String, DerivedCategoryGroup> derivedCategoryGroups(
  Map<String, dynamic> d,
  Map<String, Map<String, dynamic>> productsById,
) {
  final groups = <String, DerivedCategoryGroup>{};
  for (final raw in asList(d['items'])) {
    if (raw is! Map) continue;
    final item = asMap(raw);
    final c = itemCategoryRaw(item, productsById);
    if (c == null || c.isEmpty) continue;
    final g = groups.putIfAbsent(c, DerivedCategoryGroup.new);
    g.items.add(item);
    final price = asDouble(item['price']);
    final qtyRaw = asDouble(item['qty'] ?? item['quantity']);
    final qty = qtyRaw <= 0 ? 1.0 : qtyRaw;
    g.subtotal += price * qty;
  }
  return groups;
}

bool catOrderMatches(
  Map<String, dynamic> d,
  String myCat,
  Map<String, Map<String, dynamic>> productsById,
) {
  final cat = asString(d['category']).trim();
  if (cat.isNotEmpty && sameCatGroup(cat, myCat)) return true;

  final cats = d['categories'];
  if (cats is Map) {
    for (final k in cats.keys) {
      if (sameCatGroup(k.toString(), myCat)) return true;
    }
  }
  if (cats is List) {
    for (final c in cats) {
      if (sameCatGroup(asString(c), myCat)) return true;
    }
  }

  final st = d['categoryStatus'];
  if (st is Map) {
    for (final k in st.keys) {
      if (sameCatGroup(k.toString(), myCat)) return true;
    }
  }

  for (final raw in asList(d['items'])) {
    if (raw is! Map) continue;
    final item = asMap(raw);
    final ic = itemCategoryRaw(item, productsById);
    if (ic != null && sameCatGroup(ic, myCat)) return true;
  }
  return false;
}

bool productMatchesCategory(Map<String, dynamic> p, String myCat) {
  final aliases = catAliases(myCat);
  if (aliases.isEmpty) return false;
  bool inCat(dynamic v) {
    final s = asString(v).trim();
    return s.isNotEmpty && aliases.contains(s);
  }

  if (inCat(p['category'])) return true;
  final cats = p['categories'];
  if (cats is List && cats.any(inCat)) return true;
  if (cats is Map && cats.keys.any(inCat)) return true;
  return false;
}

/// ───────────────────────── الموردون ─────────────────────────

String _supVal(dynamic v) {
  if (v == null) return '';
  if (v is Map) {
    return asString(v['id'] ?? v['supplierId'] ?? v['name'] ?? v['phone']).trim();
  }
  return asString(v).trim();
}

String _firstNonEmpty(List<dynamic> values) {
  for (final v in values) {
    final s = asString(v).trim();
    if (s.isNotEmpty) return s;
  }
  return '';
}

String _digitsOnly(String s) => s.replaceAll(RegExp(r'[^0-9]'), '');

bool _matchesText(String a, String b) {
  final x = a.trim();
  final y = b.trim();
  if (x.isEmpty || y.isEmpty) return false;
  return x == y || x.toLowerCase() == y.toLowerCase();
}

bool _matchesPhone(String a, String b) {
  final x = _digitsOnly(a);
  final y = _digitsOnly(b);
  if (x.isEmpty || y.isEmpty) return false;
  if (x == y) return true;
  final xs = x.length > 9 ? x.substring(x.length - 9) : x;
  final ys = y.length > 9 ? y.substring(y.length - 9) : y;
  return xs == ys;
}

class SupplierIdentity {
  const SupplierIdentity({
    required this.id,
    required this.name,
    required this.phone,
  });

  final String id;
  final String name;
  final String phone;

  String get key => id.trim().isNotEmpty ? id.trim() : 'name:${name.trim()}';
  String get displayName => name.trim().isNotEmpty ? name.trim() : 'مورد';
}

SupplierIdentity resolveItemSupplier(
  Map<String, dynamic> item,
  Map<String, dynamic>? product,
  List<Map<String, dynamic>> suppliers,
) {
  final rawId = _firstNonEmpty([
    _supVal(item['supplierId']),
    _supVal(item['supplier']),
    _supVal(product?['supplierId']),
    _supVal(product?['supplier']),
  ]);
  final rawName = _firstNonEmpty([
    asString(item['supplierName']),
    asString(product?['supplierName']),
  ]);
  final rawPhone = _firstNonEmpty([
    asString(item['supplierPhone']),
    asString(product?['supplierPhone']),
  ]);

  for (final s in suppliers) {
    final sid = _firstNonEmpty([
      asString(s['id']),
      asString(s['supplierId']),
      asString(s['phone']),
    ]);
    final sname = asString(s['name']).trim();
    final sphone = asString(s['phone']).trim();
    final hit = _matchesText(rawId, sid) ||
        _matchesText(rawId, sphone) ||
        _matchesText(rawName, sname) ||
        _matchesPhone(rawPhone, sphone);
    if (hit) {
      return SupplierIdentity(
        id: _firstNonEmpty([
          asString(s['id']),
          asString(s['supplierId']),
          asString(s['phone']),
          rawId,
        ]),
        name: _firstNonEmpty([sname, rawName, asString(s['id'])]).isEmpty
            ? 'مورد'
            : _firstNonEmpty([sname, rawName, asString(s['id'])]),
        phone: _firstNonEmpty([sphone, rawPhone]),
      );
    }
  }

  // غير موجود في قائمة الموردين: نستخدم ما هو مخزّن في الصنف/المنتج.
  final id = rawId.isNotEmpty ? rawId : (rawPhone.isNotEmpty ? rawPhone : rawName);
  final name = rawName.isNotEmpty ? rawName : (rawId.isNotEmpty ? rawId : 'مورد');
  return SupplierIdentity(id: id, name: name, phone: rawPhone);
}

/// تطبيع رقم واتساب: إزالة الرموز، وإضافة 967 عند الحاجة (أرقام يمنية).
String normalizeWaPhone(String phone) {
  var d = _digitsOnly(phone);
  if (d.isEmpty) return '';
  if (d.startsWith('00')) d = d.substring(2);
  if (d.startsWith('0')) return '967${d.substring(1)}';
  if (d.length == 9) return '967$d';
  return d;
}

Map<String, dynamic> normalizeSupplierMap(dynamic raw, {String docId = ''}) {
  final o = Map<String, dynamic>.from(asMap(raw));
  final catsRaw = o['categories'];
  final cats = <String>[];
  if (catsRaw is List) {
    for (final x in catsRaw) {
      final s = asString(x).trim();
      if (s.isNotEmpty) cats.add(s);
    }
  } else {
    final c = asString(o['category']).trim();
    if (c.isNotEmpty) cats.add(c);
  }
  final id = _firstNonEmpty([
    asString(o['id']),
    asString(o['supplierId']),
    asString(o['phone']),
    docId,
    asString(o['name']),
  ]);
  return <String, dynamic>{
    ...o,
    'id': id.replaceAll(RegExp(r'\s+'), '_'),
    'name': asString(o['name']).trim(),
    'phone': asString(o['phone']).trim(),
    'categories': cats,
    'products': o['products'] is List ? List<dynamic>.from(o['products'] as List) : <dynamic>[],
  };
}

Map<String, Map<String, dynamic>> productsByIdOf(Iterable<ProductRecord> products) {
  final out = <String, Map<String, dynamic>>{};
  for (final p in products) {
    out[p.id] = p.data;
  }
  return out;
}

/// ───────────────────────── فلترة الإشعارات ─────────────────────────

final RegExp _customerEventRe = RegExp(
  r'^(order|booking|points|account|listing|welcome|returning|cart|favorite|payment|review|ai|cat_confirmed|cat_rejected)([._-]|$)',
);
final RegExp _staffEventRe = RegExp(
  r'^(cat_internal|cat_order_pending|cat_stock|cat_task|cat_note|staff|dept|department|supplier)([._-]|$)',
);

/// نفس isDeptNotification في اللوحة القديمة — مع عزل القسم بالمرادفات الرسمية.
bool isDeptNotification(Map<String, dynamic> n, String myCat) {
  final ev = asString(n['event']).trim().toLowerCase();
  final aud = _firstNonEmpty([
    asString(n['audience']),
    asString(n['targetAudience']),
    asString(n['userRole']),
  ]).toLowerCase();

  // 1) إشعارات العميل صراحةً — مرفوضة
  if (aud == 'customer' || aud == 'client' || aud == 'user' || aud == 'buyer') {
    return false;
  }

  // 2) أحداث العميل المعروفة — مرفوضة
  if (ev.isNotEmpty && _customerEventRe.hasMatch(ev)) return false;

  // 3) العزل حسب القسم: لا يُقبل إشعار قسم آخر
  final ncat = _firstNonEmpty([
    asString(n['category']),
    asString(n['cat']),
    asString(n['categoryGroup']),
    asString(n['department']),
    asString(n['dept']),
  ]);
  if (ncat.isNotEmpty && myCat.isNotEmpty && !sameCatGroup(ncat, myCat)) {
    return false;
  }

  // 4) إشعارات الطاقم/القسم المعتمدة
  if (aud == 'staff' ||
      aud == 'department' ||
      aud == 'dept' ||
      aud == 'cat_manager' ||
      aud == 'manager') {
    return true;
  }
  if (ev.isNotEmpty && _staffEventRe.hasMatch(ev)) return true;

  // 5) الإشعارات الداخلية القديمة (addNotif): بلا حدث/جمهور وتستخدم text بدل body
  final text = n['text'];
  final body = n['body'];
  if (ev.isEmpty &&
      aud.isEmpty &&
      text != null &&
      text.toString().isNotEmpty &&
      (body == null || body.toString().isEmpty)) {
    return true;
  }
  return false;
}
