import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'cat_cats.dart';
import 'firebase_bootstrap.dart';
import 'models.dart';

String friendlyError(Object e) {
  var s = e.toString();
  if (s.contains('permission-denied') || s.contains('PERMISSION_DENIED')) {
    return 'ليس لديك صلاحية للقيام بهذا الإجراء (تحقق من الصلاحيات)';
  }
  if (s.contains('unavailable') ||
      s.contains('network') ||
      s.contains('SocketException') ||
      s.contains('TimeoutException') ||
      s.contains('ClientException')) {
    return 'تعذر الاتصال — تحقق من الإنترنت';
  }
  const prefixes = [
    'Exception: ',
    'StateError: ',
    'FirebaseException: ',
    'FirebaseAuthException: ',
    'FirebaseError: ',
  ];
  for (final p in prefixes) {
    if (s.startsWith(p)) {
      s = s.substring(p.length);
      break;
    }
  }
  if (s.contains('] ')) {
    final idx = s.indexOf('] ');
    final tail = s.substring(idx + 2).trim();
    if (tail.isNotEmpty) return tail;
  }
  return s;
}

String mapAuthError(FirebaseAuthException e) {
  switch (e.code) {
    case 'invalid-email':
      return 'البريد الإلكتروني غير صحيح';
    case 'user-not-found':
    case 'wrong-password':
    case 'invalid-credential':
    case 'INVALID_LOGIN_CREDENTIALS':
      return 'البريد الإلكتروني أو كلمة السر غير صحيحة';
    case 'user-disabled':
      return 'هذا الحساب موقوف';
    case 'too-many-requests':
      return 'محاولات كثيرة — حاول بعد قليل';
    case 'network-request-failed':
      return 'تعذر الاتصال بالإنترنت';
    case 'missing-password':
      return 'كلمة السر مطلوبة';
    default:
      return 'تعذر تسجيل الدخول — تحقق من البيانات';
  }
}

class CatProfile {
  const CatProfile({
    required this.uid,
    required this.email,
    required this.name,
    required this.phone,
    required this.role,
    required this.category,
    this.notifOrders = true,
    this.isSuper = false,
  });

  final String uid;
  final String email;
  final String name;
  final String phone;
  final String role;
  final String? category;
  final bool notifOrders;

  /// المدير العام (super_admin / superadmin): يدخل التطبيق كمدير عام
  /// ويختار القسم الذي يريد إدارته من داخل التطبيق (زر اختيار القسم).
  final bool isSuper;

  bool get hasCategory => (category ?? '').trim().isNotEmpty;

  CatProfile copyWith({
    String? name,
    String? phone,
    bool? notifOrders,
    String? category,
  }) =>
      CatProfile(
        uid: uid,
        email: email,
        name: name ?? this.name,
        phone: phone ?? this.phone,
        role: role,
        category: category ?? this.category,
        notifOrders: notifOrders ?? this.notifOrders,
        isSuper: isSuper,
      );
}

class CatResolution {
  const CatResolution({
    this.profile,
    this.isCatManager = false,
    this.role = '',
    this.reason = '',
  });

  final CatProfile? profile;
  final bool isCatManager;
  final String role;
  final String reason;
}

class CatDataBundle {
  const CatDataBundle({
    required this.orders,
    required this.lastOrderDoc,
    required this.hasMoreOrders,
    required this.products,
    required this.suppliers,
    required this.notifications,
    required this.rates,
    required this.categoryNames,
    required this.failedQueries,
  });

  final List<OrderRecord> orders;
  final DocumentSnapshot<Map<String, dynamic>>? lastOrderDoc;
  final bool hasMoreOrders;
  final List<ProductRecord> products;
  final List<Map<String, dynamic>> suppliers;
  final List<Map<String, dynamic>> notifications;
  final ExchangeRates rates;
  final Map<String, String> categoryNames;
  final int failedQueries;
}

class OrderPage {
  const OrderPage({
    required this.orders,
    required this.lastDoc,
    required this.hasMore,
  });

  final List<OrderRecord> orders;
  final DocumentSnapshot<Map<String, dynamic>>? lastDoc;
  final bool hasMore;
}

class CatService {
  CatService(this.db, this.auth);

  final FirebaseFirestore db;
  final FirebaseAuth auth;

  String get currentUid => auth.currentUser?.uid ?? '';

  // ───────────────────────── auth ─────────────────────────

  Future<User> signIn(String email, String password) async {
    final cred = await auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final user = cred.user;
    if (user == null) {
      throw StateError('تعذر قراءة بيانات الحساب بعد تسجيل الدخول');
    }
    return user;
  }

  Future<void> signOut() async {
    await auth.signOut();
  }

  Future<void> sendPasswordReset(String email) async {
    await auth.sendPasswordResetEmail(email: email.trim());
  }

  Future<T?> _safe<T>(Future<T> Function() fn) async {
    try {
      return await fn();
    } catch (_) {
      return null;
    }
  }

  /// فحص صلاحية الدخول للتطبيق:
  /// - مدير قسم: users/{uid}.role == cat_manager أو admins/{uid}.role == cat_manager
  /// - المدير العام (super_admin / superadmin): مسموح له أيضاً، ويختار القسم
  ///   الذي يريد إدارته من داخل التطبيق (زر اختيار القسم).
  /// - القسم: users/{uid}.assignedCategory إن وُجد المستند والقيمة != null،
  ///   وإلا admins/{uid}.assignedCategory.
  Future<CatResolution> resolveManager(User user) async {
    final adminSnap = await _safe(() => db.collection('admins').doc(user.uid).get());
    final userSnap = await _safe(() => db.collection('users').doc(user.uid).get());
    final adminExists = adminSnap != null && adminSnap.exists;
    final userExists = userSnap != null && userSnap.exists;
    if (adminSnap == null && userSnap == null) {
      return const CatResolution(
        role: '',
        reason: 'تعذر التحقق من الصلاحيات — تحقق من الاتصال بالإنترنت',
      );
    }
    final adminData = adminExists
        ? (adminSnap.data() ?? const <String, dynamic>{})
        : const <String, dynamic>{};
    final userData = userExists
        ? (userSnap.data() ?? const <String, dynamic>{})
        : const <String, dynamic>{};

    final adminRole = asString(adminData['role']).trim();
    final userRole = asString(userData['role']).trim();
    final isCat = adminRole == 'cat_manager' || userRole == 'cat_manager';
    final isSuper = adminRole == 'super_admin' ||
        adminRole == 'superadmin' ||
        userRole == 'super_admin' ||
        userRole == 'superadmin';
    final roleLabel = adminRole.isNotEmpty ? adminRole : userRole;

    if (!isCat && !isSuper) {
      final reason = roleLabel.isEmpty
          ? 'هذا الحساب ليس حساب مدير قسم.'
          : 'هذا الحساب ($roleLabel) ليس حساب مدير قسم.';
      return CatResolution(isCatManager: false, role: roleLabel, reason: reason);
    }

    // نفس أولوية myCat() في القواعد تماماً.
    String? assigned;
    final uCat = userData['assignedCategory'];
    final aCat = adminData['assignedCategory'];
    if (userExists && uCat != null) {
      assigned = asString(uCat).trim();
    } else if (adminExists && aCat != null) {
      assigned = asString(aCat).trim();
    }
    if (assigned == null || assigned.isEmpty) assigned = null;

    var name = asString(userData['name']).trim();
    if (name.isEmpty) name = asString(userData['displayName']).trim();
    if (name.isEmpty) name = asString(adminData['name']).trim();
    if (name.isEmpty) name = (user.displayName ?? '').trim();
    final email = (user.email ?? asString(userData['email'])).trim();
    if (name.isEmpty) name = email.isNotEmpty ? email : 'مدير القسم';
    var phone = asString(userData['phone']).trim();
    if (phone.isEmpty) phone = asString(adminData['phone']).trim();

    return CatResolution(
      isCatManager: true,
      role: roleLabel.isNotEmpty ? roleLabel : 'cat_manager',
      profile: CatProfile(
        uid: user.uid,
        email: email,
        name: name,
        phone: phone,
        role: roleLabel.isNotEmpty ? roleLabel : 'cat_manager',
        category: assigned,
        notifOrders: userData['notifOrders'] != false,
        isSuper: isSuper,
      ),
    );
  }

  // ───────────────────────── loading ─────────────────────────

  Future<QuerySnapshot<Map<String, dynamic>>?> _ordersQuery() async {
    final snap = await _safe(
      () => db
          .collection('orders')
          .orderBy('createdAt', descending: true)
          .limit(200)
          .get(),
    );
    if (snap != null) return snap;
    return _safe(() => db.collection('orders').limit(200).get());
  }

  Future<QuerySnapshot<Map<String, dynamic>>?> _notificationsQuery() async {
    final snap = await _safe(
      () => db
          .collection('notifications')
          .orderBy('createdAt', descending: true)
          .limit(200)
          .get(),
    );
    if (snap != null) return snap;
    return _safe(() => db.collection('notifications').limit(200).get());
  }

  Future<CatDataBundle> loadAll() async {
    final ordersF = _ordersQuery();
    final productsF = _safe(() => db.collection('products').limit(1000).get());
    final notificationsF = _notificationsQuery();
    final suppliersF = _safe(loadSuppliers);
    final settingsF = _safe(() => fetchConfig('settings'));
    final catsF = _safe(() => fetchConfig('categories'));

    final ordersSnap = await ordersF;
    final productsSnap = await productsF;
    final notificationsSnap = await notificationsF;
    final suppliers = await suppliersF ?? const <Map<String, dynamic>>[];
    final settings = await settingsF;
    final cats = await catsF;

    var failed = 0;
    if (ordersSnap == null) failed++;
    if (productsSnap == null) failed++;
    if (notificationsSnap == null) failed++;
    if (settings == null) failed++;
    if (cats == null) failed++;
    if (failed >= 4) {
      throw Exception('فشل تحميل البيانات — تحقق من الاتصال وقواعد Firestore');
    }

    final orders = ordersSnap == null
        ? <OrderRecord>[]
        : ordersSnap.docs
            .map((d) => OrderRecord(id: d.id, data: d.data()))
            .toList();
    final products = productsSnap == null
        ? <ProductRecord>[]
        : productsSnap.docs
            .map((d) => ProductRecord(id: d.id, data: d.data()))
            .toList();
    final notifications = notificationsSnap == null
        ? <Map<String, dynamic>>[]
        : notificationsSnap.docs.map((d) {
            final m = Map<String, dynamic>.from(d.data());
            m['id'] = d.id;
            return m;
          }).toList();

    final lastDoc = ordersSnap != null && ordersSnap.docs.isNotEmpty
        ? ordersSnap.docs.last
        : null;
    final hasMore = ordersSnap != null && ordersSnap.docs.length == 200;

    return CatDataBundle(
      orders: orders,
      lastOrderDoc: lastDoc,
      hasMoreOrders: hasMore,
      products: products,
      suppliers: suppliers,
      notifications: notifications,
      rates: ratesFromSettings(settings ?? const <String, dynamic>{}),
      categoryNames: categoryNamesFromConfig(cats ?? const <String, dynamic>{}),
      failedQueries: failed,
    );
  }

  Future<OrderPage> loadMoreOrders(DocumentSnapshot<Map<String, dynamic>> last) async {
    QuerySnapshot<Map<String, dynamic>> snap;
    try {
      snap = await db
          .collection('orders')
          .orderBy('createdAt', descending: true)
          .startAfterDocument(last)
          .limit(30)
          .get();
    } catch (_) {
      return OrderPage(orders: const [], lastDoc: last, hasMore: false);
    }
    final list = snap.docs
        .map((d) => OrderRecord(id: d.id, data: d.data()))
        .toList();
    return OrderPage(
      orders: list,
      lastDoc: snap.docs.isNotEmpty ? snap.docs.last : last,
      hasMore: snap.docs.length == 30,
    );
  }

  Future<OrderRecord?> fetchOrder(String id) async {
    final snap = await _safe(() => db.collection('orders').doc(id).get());
    if (snap == null || !snap.exists) return null;
    return OrderRecord(id: snap.id, data: snap.data() ?? const <String, dynamic>{});
  }

  // ───────────────────────── live data ─────────────────────────
  //
  // على ويندوز لا نستخدم `snapshots()` إطلاقاً: إضافة cloud_firestore ترسل
  // أحداثها من خيط عامل (worker thread) وليس خيط المنصة، وهذا يسبب انهياراً
  // أصلياً (native) لا يمكن التقاطه من Dart. البديل: قراءة دورية بـ get().

  static const Duration pollInterval = Duration(seconds: 12);

  Future<List<OrderRecord>> fetchOrdersOnce() async {
    final snap = await db
        .collection('orders')
        .orderBy('createdAt', descending: true)
        .limit(200)
        .get();
    return snap.docs
        .map((d) => OrderRecord(id: d.id, data: d.data()))
        .toList();
  }

  Future<List<ProductRecord>> fetchProductsOnce() async {
    final snap = await db.collection('products').limit(1000).get();
    return snap.docs
        .map((d) => ProductRecord(id: d.id, data: d.data()))
        .toList();
  }

  Future<List<Map<String, dynamic>>> fetchNotificationsOnce() async {
    final snap = await db
        .collection('notifications')
        .orderBy('createdAt', descending: true)
        .limit(200)
        .get();
    return snap.docs.map((d) {
      final m = Map<String, dynamic>.from(d.data());
      m['id'] = d.id;
      return m;
    }).toList();
  }

  Stream<List<T>> _poll<T>(Future<List<T>> Function() once) async* {
    try {
      yield await once();
    } catch (_) {
      // أول قراءة قد تفشل مؤقتاً — نكمل الاستقصاء بدل إسقاط الشاشة.
    }
    await for (final _ in Stream<void>.periodic(pollInterval)) {
      try {
        yield await once();
      } catch (_) {
        // تجاهل أخطاء القراءة المؤقتة أثناء الاستقصاء.
      }
    }
  }

  Stream<List<OrderRecord>> watchOrders() {
    if (FirebaseBootstrap.noEventChannels) {
      return _poll<OrderRecord>(fetchOrdersOnce);
    }
    return db
        .collection('orders')
        .orderBy('createdAt', descending: true)
        .limit(200)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => OrderRecord(id: d.id, data: d.data()))
            .toList());
  }

  Stream<List<ProductRecord>> watchProducts() {
    if (FirebaseBootstrap.noEventChannels) {
      return _poll<ProductRecord>(fetchProductsOnce);
    }
    return db.collection('products').limit(1000).snapshots().map((snap) => snap.docs
        .map((d) => ProductRecord(id: d.id, data: d.data()))
        .toList());
  }

  Stream<List<Map<String, dynamic>>> watchNotifications() {
    if (FirebaseBootstrap.noEventChannels) {
      return _poll<Map<String, dynamic>>(fetchNotificationsOnce);
    }
    return db
        .collection('notifications')
        .orderBy('createdAt', descending: true)
        .limit(200)
        .snapshots()
        .map((snap) => snap.docs.map((d) {
              final m = Map<String, dynamic>.from(d.data());
              m['id'] = d.id;
              return m;
            }).toList());
  }

  // ───────────────────────── config / rates / suppliers ─────────────────────────

  Future<Map<String, dynamic>> fetchConfig(String docName) async {
    try {
      final snap = await db.collection('config').doc(docName).get();
      if (!snap.exists) return <String, dynamic>{};
      return Map<String, dynamic>.from(snap.data() ?? const <String, dynamic>{});
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  static ExchangeRates ratesFromSettings(Map<String, dynamic> d) {
    final r = asMap(d['rates']);
    final sar = firstNonZero([d['sarRate'], r['sarSouth'], 135]);
    final usd = firstNonZero([d['usdRate'], r['usdSouth'], 505]);
    return ExchangeRates(sar: sar > 0 ? sar : 135, usd: usd > 0 ? usd : 505);
  }

  static Map<String, String> categoryNamesFromConfig(Map<String, dynamic> d) {
    final out = <String, String>{};
    void add(dynamic raw) {
      if (raw is! Map) return;
      final m = asMap(raw);
      final key = asString(m['key']).trim();
      final name = asString(m['name']).trim();
      if (key.isNotEmpty && name.isNotEmpty) out[key] = name;
    }

    final raw = d['list'] ?? d['categories'];
    if (raw is List) {
      for (final x in raw) {
        add(x);
      }
    } else if (raw is Map) {
      raw.forEach((k, v) {
        if (v is Map) {
          final m = Map<String, dynamic>.from(asMap(v));
          if (asString(m['key']).trim().isEmpty) m['key'] = k.toString();
          add(m);
        }
      });
    }
    return out;
  }

  Future<ExchangeRates> fetchRates() async {
    final d = await fetchConfig('settings');
    return ratesFromSettings(d);
  }

  Future<List<Map<String, dynamic>>> loadSuppliers() async {
    final out = <Map<String, dynamic>>[];
    final seen = <String>{};

    String sigOf(Map<String, dynamic> s) {
      final id = asString(s['id']).trim();
      if (id.isNotEmpty) return 'id:$id';
      final phone = asString(s['phone']).trim();
      if (phone.isNotEmpty) return 'ph:$phone';
      return 'nm:${asString(s['name']).trim()}';
    }

    void add(Map<String, dynamic> s, {String docId = ''}) {
      if (asString(s['name']).isEmpty && asString(s['phone']).isEmpty) return;
      final sig = sigOf(s);
      if (!seen.add(sig)) return;
      out.add(s);
    }

    final cfg = await fetchConfig('suppliers');
    final raw = cfg['list'] ?? cfg['items'];
    if (raw is List) {
      for (final x in raw) {
        if (x is Map) add(normalizeSupplierMap(x));
      }
    } else if (raw is Map) {
      raw.forEach((k, v) {
        if (v is Map) add(normalizeSupplierMap(v, docId: k.toString()));
      });
    }

    try {
      final snap = await db.collection('suppliers').get();
      for (final d in snap.docs) {
        add(normalizeSupplierMap(d.data(), docId: d.id));
      }
    } catch (_) {}

    return out;
  }

  // ───────────────────────── orders ─────────────────────────

  Future<String?> updateOrder(String id, Map<String, dynamic> data) async {
    try {
      await db.collection('orders').doc(id).update(data);
      return null;
    } catch (e) {
      return 'فشل تحديث الطلب: ${friendlyError(e)}';
    }
  }

  // ───────────────────────── notifications ─────────────────────────

  Future<String?> addNotification(Map<String, dynamic> data) async {
    try {
      await db.collection('notifications').add(<String, dynamic>{
        ...data,
        'createdAt': FieldValue.serverTimestamp(),
      });
      return null;
    } catch (e) {
      return 'فشل حفظ الإشعار: ${friendlyError(e)}';
    }
  }

  Future<String?> addPushQueue(Map<String, dynamic> data) async {
    try {
      await db.collection('push_queue').add(<String, dynamic>{
        ...data,
        'createdAt': FieldValue.serverTimestamp(),
      });
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<String?> markNotificationRead(String id) async {
    try {
      await db.collection('notifications').doc(id).update(<String, dynamic>{
        'read': true,
      });
      return null;
    } catch (e) {
      return friendlyError(e);
    }
  }

  // ───────────────────────── products ─────────────────────────

  Future<String?> saveProduct({String? id, required Map<String, dynamic> data}) async {
    try {
      if (id != null && id.isNotEmpty) {
        await db.collection('products').doc(id).update(data);
      } else {
        await db.collection('products').add(data);
      }
      return null;
    } catch (e) {
      return 'فشل حفظ المنتج: ${friendlyError(e)}';
    }
  }

  Future<String?> deleteProduct(String id) async {
    try {
      await db.collection('products').doc(id).delete();
      return null;
    } catch (e) {
      return 'فشل حذف المنتج: ${friendlyError(e)}';
    }
  }

  Future<String?> setProductActive(String id, bool active) async {
    try {
      await db.collection('products').doc(id).update(<String, dynamic>{
        'active': active,
        'isActive': active,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return null;
    } catch (e) {
      return 'فشل تحديث حالة المنتج: ${friendlyError(e)}';
    }
  }

  // ───────────────────────── profile ─────────────────────────

  Future<String?> saveProfile({
    required String uid,
    required String name,
    required String phone,
    required bool notifOrders,
  }) async {
    try {
      await db.collection('users').doc(uid).update(<String, dynamic>{
        'name': name,
        'phone': phone,
        'notifOrders': notifOrders,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return null;
    } catch (e) {
      return 'فشل حفظ البيانات: ${friendlyError(e)}';
    }
  }
}
