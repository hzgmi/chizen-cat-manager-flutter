import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/diag.dart';
import '../data/cat_cats.dart';
import '../data/cat_messages.dart';
import '../data/cat_service.dart';
import '../data/firebase_bootstrap.dart';
import '../data/models.dart';

enum CatStatus { booting, signedOut, loading, ready, failure, noCategory }

class WaResult {
  const WaResult({
    required this.opened,
    required this.url,
    required this.message,
    required this.copied,
  });

  final bool opened;
  final String url;
  final String message;
  final bool copied;
}

class CatOpResult {
  const CatOpResult({this.error, this.message, this.wa});

  factory CatOpResult.ok({String? message, WaResult? wa}) =>
      CatOpResult(message: message, wa: wa);

  factory CatOpResult.fail(String error) => CatOpResult(error: error);

  final String? error;
  final String? message;
  final WaResult? wa;

  bool get isOk => error == null;
}

class SupplierGroup {
  SupplierGroup({required this.supplier});

  SupplierIdentity supplier;
  final Map<String, List<Map<String, dynamic>>> orderItems =
      <String, List<Map<String, dynamic>>>{};

  List<Map<String, dynamic>> get items => <Map<String, dynamic>>[
        for (final list in orderItems.values) ...list,
      ];

  int get itemCount =>
      orderItems.values.fold<int>(0, (sum, list) => sum + list.length);

  String get key => supplier.key;
}

class CatController extends ChangeNotifier {
  CatService? _service;
  StreamSubscription<User?>? _authSub;
  User? _sessionUser;
  StreamSubscription<List<OrderRecord>>? _ordersSub;
  StreamSubscription<List<ProductRecord>>? _productsSub;
  StreamSubscription<List<Map<String, dynamic>>>? _notifSub;
  bool _disposed = false;
  int _authSeq = 0;
  String? _pendingAuthError;

  CatStatus status = CatStatus.booting;
  String? bootstrapError;
  String? authError;
  String? dataError;

  CatProfile? me;
  String myCat = '';
  bool signingIn = false;
  bool refreshing = false;
  bool loadingMoreOrders = false;
  bool hasMoreOrders = false;
  DocumentSnapshot<Map<String, dynamic>>? _lastOrderDoc;

  List<OrderRecord> orders = <OrderRecord>[];
  List<ProductRecord> products = <ProductRecord>[];
  List<Map<String, dynamic>> suppliers = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> notifications = <Map<String, dynamic>>[];
  ExchangeRates rates = const ExchangeRates();
  Map<String, String> categoryNames = <String, String>{};

  final Set<String> localReadNotifications = <String>{};
  final Set<String> _busy = <String>{};

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  String get uid => me?.uid ?? '';
  bool get isSuper => me?.isSuper ?? false;
  String get catName => catNameOf(myCat);
  bool get hasCategory => myCat.trim().isNotEmpty;

  bool isBusy(String key) => _busy.contains(key);

  String catNameOf(String cat) => catDisplayName(cat, categoryNames);

  Map<String, Map<String, dynamic>> get productsById =>
      productsByIdOf(products);

  Map<String, Map<String, dynamic>>? _pByIdCache;

  Map<String, Map<String, dynamic>> get _pById {
    final cached = _pByIdCache;
    if (cached != null) return cached;
    final m = productsById;
    _pByIdCache = m;
    return m;
  }

  List<ProductRecord> get myProducts {
    final list = products.where((p) => productMatchesCategory(p.data, myCat)).toList();
    list.sort((a, b) {
      final da = a.createdAt?.millisecondsSinceEpoch ?? 0;
      final db = b.createdAt?.millisecondsSinceEpoch ?? 0;
      return db.compareTo(da);
    });
    return list;
  }

  OrderRecord? orderById(String id) {
    for (final o in orders) {
      if (o.id == id) return o;
    }
    return null;
  }

  List<CatItemRef> orderItemsOf(OrderRecord o) =>
      catOrderItems(o.data, myCat, _pById);

  CatOrderCardView cardOf(OrderRecord o) => orderCardView(o.data, myCat);

  List<OrderRecord> get pendingOrders =>
      orders.where((o) => cardOf(o).card == 'pending').toList(growable: false);

  // ───────────────────────── lifecycle ─────────────────────────

  Future<void> start() async {
    status = CatStatus.booting;
    bootstrapError = null;
    _notify();
    Diag.log('controller.start: begin');
    var ok = FirebaseBootstrap.ready;
    if (!ok) ok = await FirebaseBootstrap.init();
    if (_disposed) return;
    if (!ok) {
      status = CatStatus.failure;
      dataError = FirebaseBootstrap.error ?? 'تعذر تهيئة Firebase';
      bootstrapError = dataError;
      Diag.log('controller.start: bootstrap failure -> $dataError');
      _notify();
      return;
    }
    _service ??= CatService(FirebaseFirestore.instance, FirebaseAuth.instance);
    Diag.log('controller.start: service ready, noEventChannels='
        '${FirebaseBootstrap.noEventChannels}');
    if (FirebaseBootstrap.noEventChannels) {
      // ويندوز: لا نستمع لقناة auth-state الأصلية (تسبب انهياراً أصلياً).
      // تبدأ الجلسة دائماً من شاشة الدخول، وبعد الدخول نشغّل المسار يدوياً.
      status = CatStatus.signedOut;
      _notify();
      Diag.log('controller.start: signedOut (manual session mode)');
      return;
    }
    _authSub ??= FirebaseAuth.instance.authStateChanges().listen(
          _onAuthChanged,
          onError: (Object _) {},
        );
    Diag.log('controller.start: listening to authStateChanges');
  }

  void _cancelLive() {
    _ordersSub?.cancel();
    _ordersSub = null;
    _productsSub?.cancel();
    _productsSub = null;
    _notifSub?.cancel();
    _notifSub = null;
  }

  Future<void> _onAuthChanged(User? user) async {
    final seq = ++_authSeq;
    _cancelLive();
    signingIn = false;
    final prevUid = me?.uid ?? '';
    final prevCat = myCat;
    final service = _service;
    Diag.log('auth: changed seq=$seq user=${user?.uid ?? 'null'}');
    if (service == null) return;

    if (user == null) {
      me = null;
      myCat = '';
      orders = [];
      products = [];
      suppliers = [];
      notifications = [];
      localReadNotifications.clear();
      _busy.clear();
      _pByIdCache = null;
      _lastOrderDoc = null;
      hasMoreOrders = false;
      loadingMoreOrders = false;
      refreshing = false;
      status = CatStatus.signedOut;
      final pending = _pendingAuthError;
      _pendingAuthError = null;
      authError = pending;
      _notify();
      return;
    }

    me = null;
    myCat = '';
    status = CatStatus.loading;
    dataError = null;
    authError = null;
    _notify();

    late CatResolution resolution;
    try {
      Diag.log('auth: resolveManager start');
      resolution = await service.resolveManager(user);
      Diag.log('auth: resolveManager ok role=${resolution.role} '
          'catManager=${resolution.isCatManager} '
          'cat=${resolution.profile?.category ?? ''} '
          'super=${resolution.profile?.isSuper ?? false}');
    } catch (e) {
      if (seq != _authSeq || _disposed) return;
      Diag.log('auth: resolveManager FAILED $e');
      dataError = friendlyError(e);
      status = CatStatus.failure;
      _notify();
      return;
    }
    if (seq != _authSeq || _disposed) return;

    var profile = resolution.profile;
    if (!resolution.isCatManager || profile == null) {
      _pendingAuthError = resolution.reason.isEmpty
          ? 'هذا الحساب ليس حساب مدير قسم.'
          : resolution.reason;
      try {
        await service.signOut();
      } catch (_) {}
      if (seq != _authSeq || _disposed) return;
      me = null;
      myCat = '';
      status = CatStatus.signedOut;
      authError = resolution.reason.isEmpty
          ? 'هذا الحساب ليس حساب مدير قسم.'
          : resolution.reason;
      _pendingAuthError = null;
      _notify();
      return;
    }

    // المدير العام: إن اختار قسماً في نفس الجلسة نُبقيه عند إعادة المحاولة/التحديث.
    if (profile.isSuper &&
        !profile.hasCategory &&
        prevCat.trim().isNotEmpty &&
        prevUid == profile.uid) {
      profile = profile.copyWith(category: prevCat.trim());
    }

    if (!profile.hasCategory) {
      if (profile.isSuper) {
        // المدير العام يدخل إلى شاشة التطبيق ويظهر له زر اختيار القسم.
        me = profile;
        myCat = '';
        orders = [];
        products = [];
        suppliers = [];
        notifications = [];
        _pByIdCache = null;
        _lastOrderDoc = null;
        hasMoreOrders = false;
        dataError = null;
        status = CatStatus.ready;
        _notify();
        return;
      }
      me = profile;
      myCat = '';
      status = CatStatus.noCategory;
      _notify();
      return;
    }

    me = profile;
    myCat = (profile.category ?? '').trim();
    _notify();

    try {
      Diag.log('auth: loadAll start cat=$myCat');
      final bundle = await service.loadAll();
      if (seq != _authSeq || _disposed) return;
      Diag.log('auth: loadAll ok orders=${bundle.orders.length} '
          'products=${bundle.products.length} '
          'failed=${bundle.failedQueries}');
      _applyBundle(bundle);
      status = CatStatus.ready;
      _notify();
      Diag.log('auth: ready');
      _startLive();
    } catch (e) {
      if (seq != _authSeq || _disposed) return;
      Diag.log('auth: loadAll FAILED $e');
      dataError = friendlyError(e);
      status = CatStatus.failure;
      _notify();
    }
  }

  void _applyBundle(CatDataBundle b) {
    rates = b.rates;
    categoryNames = b.categoryNames;
    suppliers = b.suppliers;
    notifications = b.notifications.where((n) => isDeptNotification(n, myCat)).toList();
    _setRawProducts(b.products);
    _setRawOrders(b.orders);
    _lastOrderDoc = b.lastOrderDoc;
    hasMoreOrders = b.hasMoreOrders;
  }

  void _setRawProducts(List<ProductRecord> raw) {
    _pByIdCache = null;
    products = raw.where((p) => productMatchesCategory(p.data, myCat)).toList();
  }

  void _setRawOrders(List<OrderRecord> raw) {
    final filtered =
        raw.where((o) => catOrderMatches(o.data, myCat, _pById)).toList();
    filtered.sort((a, b) {
      final da = a.createdAt?.millisecondsSinceEpoch ?? 0;
      final db = b.createdAt?.millisecondsSinceEpoch ?? 0;
      return db.compareTo(da);
    });
    orders = filtered;
  }

  void _startLive() {
    final service = _service;
    if (service == null) return;
    Diag.log('live: start (polling=${FirebaseBootstrap.noEventChannels})');
    _ordersSub?.cancel();
    _ordersSub = service.watchOrders().listen(
      (list) {
        if (_disposed || status != CatStatus.ready) return;
        _setRawOrders(list);
        _notify();
      },
      onError: (Object e) {
        Diag.log('live: orders error $e');
      },
    );
    _productsSub?.cancel();
    _productsSub = service.watchProducts().listen(
      (list) {
        if (_disposed || status != CatStatus.ready) return;
        _setRawProducts(list);
        _notify();
      },
      onError: (Object e) {
        Diag.log('live: products error $e');
      },
    );
    _notifSub?.cancel();
    _notifSub = service.watchNotifications().listen(
      (list) {
        if (_disposed || status != CatStatus.ready) return;
        notifications =
            list.where((n) => isDeptNotification(n, myCat)).toList();
        _notify();
      },
      onError: (Object e) {
        Diag.log('live: notifications error $e');
      },
    );
  }

  // ───────────────────────── auth actions ─────────────────────────

  Future<String?> signIn(String email, String password) async {
    if (signingIn) return null;
    signingIn = true;
    authError = null;
    _notify();
    try {
      final service = _service;
      if (service == null) return 'التطبيق غير جاهز بعد';
      Diag.log('signIn: firebase call start');
      final user = await service.signIn(email, password);
      Diag.log('signIn: firebase ok uid=${user.uid}');
      if (FirebaseBootstrap.noEventChannels) {
        // لا توجد قناة auth-state على ويندوز، لذا نشغّل المسار يدوياً.
        _sessionUser = user;
        signingIn = false;
        _notify();
        await _onAuthChanged(user);
      }
      return null;
    } on FirebaseAuthException catch (e) {
      Diag.log('signIn: auth error ${e.code}');
      authError = mapAuthError(e);
      return authError;
    } catch (e) {
      Diag.log('signIn: error $e');
      authError = friendlyError(e);
      return authError;
    } finally {
      signingIn = false;
      _notify();
    }
  }

  Future<void> signOut() async {
    _pendingAuthError = null;
    final service = _service;
    if (service == null) return;
    Diag.log('signOut: start');
    try {
      await service.signOut();
    } catch (_) {}
    _sessionUser = null;
    if (FirebaseBootstrap.noEventChannels) {
      await _onAuthChanged(null);
    }
    Diag.log('signOut: done');
  }

  Future<String?> sendPasswordReset(String email) async {
    try {
      final service = _service;
      if (service == null) return 'التطبيق غير جاهز بعد';
      await service.sendPasswordReset(email);
      return null;
    } on FirebaseAuthException catch (e) {
      return mapAuthError(e);
    } catch (e) {
      return friendlyError(e);
    }
  }

  // ───────────────────────── reload / paging ─────────────────────────

  Future<String?> refresh() async {
    if (refreshing || status != CatStatus.ready) return null;
    if (isSuper && myCat.trim().isEmpty) return null;
    final service = _service;
    if (service == null) return null;
    refreshing = true;
    _notify();
    try {
      final bundle = await service.loadAll();
      if (_disposed) return null;
      _applyBundle(bundle);
      dataError = null;
      return null;
    } catch (e) {
      return friendlyError(e);
    } finally {
      refreshing = false;
      _notify();
    }
  }

  Future<String?> retry() async {
    final user = FirebaseBootstrap.noEventChannels
        ? _sessionUser
        : FirebaseAuth.instance.currentUser;
    if (user == null) {
      status = CatStatus.signedOut;
      _notify();
      return null;
    }
    dataError = null;
    await _onAuthChanged(user);
    return null;
  }

  /// المدير العام فقط: يختار القسم الذي يريد إدارته (طلباته ومنتجاته وتقاريره)
  /// داخل الجلسة الحالية دون تعديل أي بيانات في Firestore.
  Future<String?> selectCategory(String cat) async {
    final profile = me;
    final service = _service;
    final chosen = cat.trim();
    if (profile == null || !profile.isSuper) {
      return 'اختيار القسم متاح للمدير العام فقط';
    }
    if (chosen.isEmpty) return 'اختر قسماً';
    if (service == null) return 'التطبيق غير جاهز';
    final seq = ++_authSeq;
    _cancelLive();
    me = profile.copyWith(category: chosen);
    myCat = chosen;
    orders = [];
    products = [];
    notifications = [];
    _pByIdCache = null;
    _lastOrderDoc = null;
    hasMoreOrders = false;
    loadingMoreOrders = false;
    dataError = null;
    status = CatStatus.loading;
    _notify();
    try {
      final bundle = await service.loadAll();
      if (_disposed || seq != _authSeq) return null;
      _applyBundle(bundle);
      status = CatStatus.ready;
      _notify();
      _startLive();
      return null;
    } catch (e) {
      if (_disposed || seq != _authSeq) return null;
      dataError = friendlyError(e);
      status = CatStatus.failure;
      _notify();
      return dataError;
    }
  }

  Future<String?> loadMoreOrders() async {
    if (loadingMoreOrders || !hasMoreOrders) return null;
    final service = _service;
    final last = _lastOrderDoc;
    if (service == null || last == null) return null;
    loadingMoreOrders = true;
    _notify();
    try {
      final page = await service.loadMoreOrders(last);
      if (_disposed) return null;
      final existing = orders.map((o) => o.id).toSet();
      final extra = page.orders
          .where((o) =>
              catOrderMatches(o.data, myCat, _pById) && !existing.contains(o.id))
          .toList();
      orders = <OrderRecord>[...orders, ...extra];
      _lastOrderDoc = page.lastDoc;
      hasMoreOrders = page.hasMore;
      return null;
    } catch (e) {
      return friendlyError(e);
    } finally {
      loadingMoreOrders = false;
      _notify();
    }
  }

  // ───────────────────────── helpers ─────────────────────────

  Future<WaResult> openWhatsApp(String phone, String message) async {
    final url =
        'https://wa.me/${normalizeWaPhone(phone)}?text=${Uri.encodeComponent(message)}';
    var opened = false;
    try {
      opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      opened = false;
    }
    var copied = false;
    if (!opened) {
      try {
        await Clipboard.setData(ClipboardData(text: message));
        copied = true;
      } catch (_) {}
    }
    return WaResult(
      opened: opened,
      url: url,
      message: message,
      copied: copied,
    );
  }

  Future<void> _log(String title, String text, {String type = 'info'}) async {
    final service = _service;
    final profile = me;
    if (service == null || profile == null) return;
    await service.addNotification(<String, dynamic>{
      'userId': profile.uid,
      'type': type,
      'title': title,
      'text': text,
      'event': 'cat_internal',
      'audience': 'staff',
      'category': myCat,
      'read': false,
    });
  }

  Future<void> _reloadOrder(String id) async {
    final service = _service;
    if (service == null) return;
    final fresh = await service.fetchOrder(id);
    if (_disposed || fresh == null) return;
    final idx = orders.indexWhere((o) => o.id == id);
    if (!catOrderMatches(fresh.data, myCat, _pById)) {
      if (idx >= 0) orders.removeAt(idx);
    } else if (idx >= 0) {
      orders[idx] = fresh;
    } else {
      orders.insert(0, fresh);
    }
    _notify();
  }

  // ───────────────────────── orders actions ─────────────────────────

  Future<CatOpResult> approveOrder(String id) async {
    final service = _service;
    final profile = me;
    final order = orderById(id);
    if (service == null || profile == null) {
      return CatOpResult.fail('التطبيق غير جاهز');
    }
    if (order == null) return CatOpResult.fail('الطلب غير موجود');

    final d = order.data;
    final allKeys = allCategoryKeys(d);
    final isLegacy = allKeys.isEmpty;
    final derived = isLegacy ? derivedCategoryGroups(d, _pById) : null;
    final derivedKeys =
        derived == null ? const <String>[] : derived.keys.toList();
    var mine = myCategoryKeys(d, myCat);
    if (mine.isEmpty && derivedKeys.isNotEmpty) {
      mine = derivedKeys.where((k) => sameCatGroup(k, myCat)).toList();
    }
    if (mine.isEmpty) {
      return CatOpResult.fail('⚠️ لا توجد منتجات لقسمك في هذا الطلب');
    }
    final mineLabel = mine.map(catNameOf).join('، ');

    final now = FieldValue.serverTimestamp();
    final updates = <String, dynamic>{'updatedAt': now};
    final states = <String, String>{};
    for (final k in allKeys) {
      states[k] = categoryState(d, k);
    }

    if (derived != null && derivedKeys.isNotEmpty) {
      final rawCats = d['categories'];
      final catsMap = rawCats is Map ? asMap(rawCats) : const <String, dynamic>{};
      for (final k in derivedKeys) {
        final isMine = mine.contains(k);
        final wasConfirmed = categoryConfirmed(d, k);
        final confirmed = isMine || wasConfirmed;
        final existingGroup = asMap(catsMap[k]);
        states[k] = confirmed ? 'confirmed' : 'pending';
        final exItems = existingGroup['items'];
        if (exItems is! List || exItems.isEmpty) {
          updates['categories.$k.items'] = derived[k]!.items;
          updates['categories.$k.subtotal'] = derived[k]!.subtotal;
          updates['categories.$k.note'] = '';
        }
        updates['categories.$k.status'] = confirmed ? 'confirmed' : 'pending';
        updates['categories.$k.confirmedBy'] =
            confirmed ? (isMine ? profile.uid : existingGroup['confirmedBy']) : null;
        updates['categories.$k.confirmedAt'] =
            confirmed ? (isMine ? now : existingGroup['confirmedAt']) : null;
        updates['categoryStatus.$k'] = confirmed ? 'confirmed' : 'pending';
      }
    } else if (!isLegacy) {
      for (final k in mine) {
        states[k] = 'confirmed';
        updates['categories.$k.status'] = 'confirmed';
        updates['categories.$k.confirmedBy'] = profile.uid;
        updates['categories.$k.confirmedAt'] = now;
        updates['categoryStatus.$k'] = 'confirmed';
      }
    }

    final remaining =
        states.keys.where((k) => states[k] != 'confirmed').toList();
    final allDone = remaining.isEmpty;
    final canFulfill = paymentVerifiedForFulfillment(d);

    if (allDone && canFulfill) {
      updates['status'] = 'approved';
      updates['workflowStatus'] = 'ready_for_pickup';
      updates['fulfillmentStage'] = 'ready_for_pickup';
      updates['confirmedAt'] = now;
      updates['catManagerId'] = profile.uid;
      updates['catManagerEmail'] = profile.email;
    } else if (!allDone && canFulfill) {
      updates['status'] = 'payment_verified';
      updates['workflowStatus'] = 'awaiting_categories';
      updates['fulfillmentStage'] = 'awaiting_categories';
    }

    final err = await service.updateOrder(id, updates);
    if (err != null) return CatOpResult.fail(err);
    await _reloadOrder(id);
    await _log(
      allDone ? 'اكتمل تأكيد الأقسام' : 'تم تأكيد قسمك',
      '$id — $mineLabel',
      type: 'success',
    );
    return CatOpResult.ok(
      message: allDone ? '✅ تم تأكيد قسمك' : '✅ تم تأكيد منتجات قسمك',
    );
  }

  Future<CatOpResult> resetOrder(String id) async {
    final service = _service;
    final order = orderById(id);
    if (service == null) return CatOpResult.fail('التطبيق غير جاهز');
    if (order == null) return CatOpResult.fail('الطلب غير موجود');
    final d = order.data;
    var mine = myCategoryKeys(d, myCat);
    if (mine.isEmpty) mine = <String>[myCat];
    final mineLabel = mine.map(catNameOf).join('، ');
    final now = FieldValue.serverTimestamp();
    final updates = <String, dynamic>{'updatedAt': now};
    for (final k in mine) {
      updates['categories.$k.status'] = 'pending';
      updates['categories.$k.confirmedBy'] = null;
      updates['categories.$k.confirmedAt'] = null;
      updates['categoryStatus.$k'] = 'pending';
    }
    if (paymentVerifiedForFulfillment(d)) {
      updates['status'] = 'payment_verified';
      updates['workflowStatus'] = 'awaiting_categories';
      updates['fulfillmentStage'] = 'awaiting_categories';
    }
    final err = await service.updateOrder(id, updates);
    if (err != null) return CatOpResult.fail(err);
    await _reloadOrder(id);
    await _log('تم إرجاع قسمك للانتظار', '$id — $mineLabel');
    return CatOpResult.ok(message: '🔄 تم إرجاع منتجات قسمك للانتظار');
  }

  Future<CatOpResult> rejectOrder(String id, {String reason = ''}) async {
    final service = _service;
    final profile = me;
    final order = orderById(id);
    if (service == null || profile == null) {
      return CatOpResult.fail('التطبيق غير جاهز');
    }
    if (order == null) return CatOpResult.fail('الطلب غير موجود');
    final updates = <String, dynamic>{
      'status': 'rejected',
      'rejectedBy': profile.uid,
      'rejectedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
    final r = reason.trim();
    if (r.isNotEmpty) updates['rejectReason'] = r;
    final err = await service.updateOrder(id, updates);
    if (err != null) return CatOpResult.fail(err);
    await _reloadOrder(id);
    await _log(
      'تم رفض الطلب',
      '$id من ${orderCustomerName(order.data)}',
      type: 'danger',
    );
    return CatOpResult.ok(message: '❌ تم رفض الطلب');
  }

  Future<CatOpResult> toggleItemStatus(String orderId, CatItemRef ref) async {
    final service = _service;
    final order = orderById(orderId);
    if (service == null) return CatOpResult.fail('التطبيق غير جاهز');
    if (order == null) return CatOpResult.fail('الطلب غير موجود');
    final d = order.data;
    final next = nextItemStatus(ref.status);
    final updates = <String, dynamic>{};

    List<Map<String, dynamic>> cloneItems(dynamic raw) {
      final out = <Map<String, dynamic>>[];
      for (final x in asList(raw)) {
        out.add(x is Map ? Map<String, dynamic>.from(asMap(x)) : <String, dynamic>{});
      }
      return out;
    }

    final key = ref.categoryKey;
    if (key != null) {
      final cats = d['categories'];
      final group = cats is Map ? asMap(asMap(cats)[key]) : const <String, dynamic>{};
      final items = cloneItems(group['items']);
      if (ref.index >= 0 && ref.index < items.length) {
        items[ref.index]['status'] = next;
        updates['categories.$key.items'] = items;
      }
    }
    if (updates.isEmpty && key == null) {
      final items = cloneItems(d['items']);
      if (ref.index >= 0 && ref.index < items.length) {
        items[ref.index]['status'] = next;
        updates['items'] = items;
      }
    }
    if (updates.isEmpty) {
      return CatOpResult.fail('⚠️ تعذر العثور على الصنف');
    }
    updates['updatedAt'] = FieldValue.serverTimestamp();
    final err = await service.updateOrder(orderId, updates);
    if (err != null) return CatOpResult.fail(err);
    await _reloadOrder(orderId);
    return CatOpResult.ok();
  }

  // ───────────────────────── customer notification ─────────────────────────

  Future<CatOpResult> notifyCustomerUnavailable(String orderId) async {
    final service = _service;
    final order = orderById(orderId);
    if (service == null) return CatOpResult.fail('التطبيق غير جاهز');
    if (order == null) return CatOpResult.fail('الطلب غير موجود');

    final refs = orderItemsOf(order);
    final okItems = refs
        .where((r) => r.status == 'ok')
        .map((r) => r.raw)
        .toList();
    final noItems = refs
        .where((r) => r.status == 'no')
        .map((r) => r.raw)
        .toList();
    if (noItems.isEmpty) {
      return CatOpResult.fail('⚠️ لا أصناف غير متوفرة في هذا الطلب');
    }

    final phone = orderPhoneNumber(order.data);
    if (phone.trim().isEmpty) {
      return CatOpResult.fail('⚠️ لا يوجد رقم هاتف للعميل');
    }
    final customerName = orderCustomerName(order.data);
    final total = orderTotalValue(order.data);
    final msg = buildUnavailableMessage(
      customerName: customerName,
      orderId: order.id,
      okItems: okItems,
      noItems: noItems,
      total: total,
    );

    final d = order.data;
    var cid = asString(d['customerId']).trim();
    if (cid.isEmpty) cid = asString(d['userId']).trim();
    if (cid.isNotEmpty) {
      final body = customerUnavailableBody(order.id, noItems);
      const title = '⚠️ بعض أصناف طلبك غير متوفرة';
      await service.addNotification(<String, dynamic>{
        'userId': cid,
        'title': title,
        'body': body,
        'type': 'order',
        'event': 'items_unavailable',
        'icon': '⚠️',
        'important': true,
        'deepLink': 'orders/${order.id}',
        'read': false,
      });
      await service.addPushQueue(<String, dynamic>{
        'userId': cid,
        'title': title,
        'body': body,
        'type': 'order',
        'event': 'items_unavailable',
        'important': true,
        'deepLink': 'orders/${order.id}',
        'orderId': order.id,
        'status': 'pending',
      });
    }

    final wa = await openWhatsApp(phone, msg);
    return CatOpResult.ok(
      message: '📱 تم فتح واتساب لإبلاغ $customerName',
      wa: wa,
    );
  }

  // ───────────────────────── suppliers ─────────────────────────

  List<SupplierGroup> supplierGroupsOf(OrderRecord o) {
    final pById = _pById;
    final groups = <String, SupplierGroup>{};
    for (final ref in orderItemsOf(o)) {
      final p = pById[ref.productId];
      final identity = resolveItemSupplier(ref.raw, p, suppliers);
      final g = groups.putIfAbsent(
        identity.key,
        () => SupplierGroup(supplier: identity),
      );
      if (g.supplier.phone.trim().isEmpty && identity.phone.trim().isNotEmpty) {
        g.supplier = identity;
      }
      g.orderItems.putIfAbsent(o.id, () => <Map<String, dynamic>>[]).add(ref.raw);
    }
    return groups.values.toList();
  }

  List<SupplierGroup> bulkSupplierGroups() {
    final groups = <String, SupplierGroup>{};
    for (final o in orders) {
      if (!isPendingForBulk(o.data)) continue;
      for (final g in supplierGroupsOf(o)) {
        final target = groups.putIfAbsent(
          g.key,
          () => SupplierGroup(supplier: g.supplier),
        );
        if (target.supplier.phone.trim().isEmpty &&
            g.supplier.phone.trim().isNotEmpty) {
          target.supplier = g.supplier;
        }
        g.orderItems.forEach((oid, items) {
          target.orderItems.putIfAbsent(oid, () => <Map<String, dynamic>>[]).addAll(items);
        });
      }
    }
    return groups.values.toList();
  }

  Future<CatOpResult> sendToSupplier(String orderId, String supplierKey) async {
    final service = _service;
    final order = orderById(orderId);
    if (service == null) return CatOpResult.fail('التطبيق غير جاهز');
    if (order == null) return CatOpResult.fail('الطلب غير موجود');
    SupplierGroup? group;
    for (final g in supplierGroupsOf(order)) {
      if (g.key == supplierKey) group = g;
    }
    if (group == null || group.items.isEmpty) {
      return CatOpResult.fail('⚠️ لا أصناف لهذا المورد');
    }
    final phone = group.supplier.phone.trim();
    if (phone.isEmpty) {
      return CatOpResult.fail('⚠️ لا يوجد رقم واتساب لهذا المورد');
    }
    final msg = buildSupplierOrderMessage(orderId: order.id, items: group.items);
    final wa = await openWhatsApp(phone, msg);
    await _log(
      'إرسال للمورد',
      'تم إرسال طلب ${order.id} إلى ${group.supplier.displayName}',
      type: 'success',
    );
    return CatOpResult.ok(
      message: '📱 تم فتح واتساب لـ ${group.supplier.displayName}',
      wa: wa,
    );
  }

  Future<CatOpResult> sendBulkToSupplier(String supplierKey) async {
    final service = _service;
    if (service == null) return CatOpResult.fail('التطبيق غير جاهز');
    SupplierGroup? group;
    for (final g in bulkSupplierGroups()) {
      if (g.key == supplierKey) group = g;
    }
    if (group == null || group.orderItems.isEmpty) {
      return CatOpResult.fail('⚠️ لا طلبات لهذا المورد');
    }
    final phone = group.supplier.phone.trim();
    if (phone.isEmpty) {
      return CatOpResult.fail('⚠️ لا يوجد رقم واتساب لهذا المورد');
    }
    final entries = <BulkSupplierOrderEntry>[
      for (final e in group.orderItems.entries)
        BulkSupplierOrderEntry(orderId: e.key, items: e.value),
    ];
    final msg = buildBulkSupplierMessage(entries);
    final wa = await openWhatsApp(phone, msg);
    await _log(
      'إرسال جماعي',
      'تم إرسال ${entries.length} طلب إلى ${group.supplier.displayName}',
      type: 'success',
    );
    return CatOpResult.ok(
      message:
          '📱 تم فتح واتساب لـ ${group.supplier.displayName} (${entries.length} طلب)',
      wa: wa,
    );
  }

  // ───────────────────────── notifications ─────────────────────────

  bool isNotificationRead(Map<String, dynamic> n) {
    if (catTruthy(n['read'])) return true;
    final id = asString(n['id']);
    return id.isNotEmpty && localReadNotifications.contains(id);
  }

  int get unreadNotifications =>
      notifications.where((n) => !isNotificationRead(n)).length;

  Future<void> markNotificationRead(Map<String, dynamic> n) async {
    final id = asString(n['id']).trim();
    if (id.isEmpty) return;
    if (isNotificationRead(n)) return;
    final owner = asString(n['userId']).trim();
    if (owner.isNotEmpty && owner == uid) {
      final service = _service;
      if (service != null) {
        await service.markNotificationRead(id);
      }
    }
    localReadNotifications.add(id);
    _notify();
  }

  /// قراءة مستند من config (مثل ai / categories) بنفس صلاحيات التطبيق.
  Future<Map<String, dynamic>> fetchConfig(String docName) async {
    final service = _service;
    if (service == null) return <String, dynamic>{};
    return service.fetchConfig(docName);
  }

  // ───────────────────────── products ─────────────────────────

  Future<String?> saveProduct({
    String? id,
    required Map<String, dynamic> data,
  }) async {
    final service = _service;
    if (service == null) return 'التطبيق غير جاهز';
    if (!hasCategory) return 'لم يتم تعيين قسم لحسابك';
    final aliases = catAliases(myCat);
    final cat = asString(data['category']).trim();
    if (cat.isEmpty || !aliases.contains(cat)) {
      return 'القسم "$cat" غير مسموح لحسابك';
    }
    data['category'] = cat;
    data['categories'] = <String>[cat];
    if (id != null && id.isNotEmpty) {
      final existing = products.where((p) => p.id == id).toList();
      if (existing.isEmpty) return 'المنتج غير موجود في قائمتك';
      if (!productMatchesCategory(existing.first.data, myCat)) {
        return 'هذا المنتج لا يتبع قسمك';
      }
    }
    return service.saveProduct(id: id, data: data);
  }

  Future<String?> deleteProduct(String id) async {
    final service = _service;
    if (service == null) return 'التطبيق غير جاهز';
    final p = products.where((x) => x.id == id).toList();
    if (p.isEmpty) return 'المنتج غير موجود';
    if (!productMatchesCategory(p.first.data, myCat)) {
      return 'هذا المنتج لا يتبع قسمك';
    }
    return service.deleteProduct(id);
  }

  Future<String?> toggleProductActive(ProductRecord p) async {
    final service = _service;
    if (service == null) return 'التطبيق غير جاهز';
    if (!productMatchesCategory(p.data, myCat)) {
      return 'هذا المنتج لا يتبع قسمك';
    }
    final active = !(p.data['active'] != false);
    final err = await service.setProductActive(p.id, active);
    if (err == null) {
      await _log(
        active ? 'إظهار منتج' : 'إخفاء منتج',
        '${active ? 'إظهار' : 'إخفاء'} "${p.name}"',
      );
    }
    return err;
  }

  // ───────────────────────── settings ─────────────────────────

  Future<String?> saveProfile({
    required String name,
    required String phone,
    required bool notifOrders,
  }) async {
    final service = _service;
    final profile = me;
    if (service == null || profile == null) return 'التطبيق غير جاهز';
    final err = await service.saveProfile(
      uid: profile.uid,
      name: name,
      phone: phone,
      notifOrders: notifOrders,
    );
    if (err == null && !_disposed) {
      me = profile.copyWith(name: name, phone: phone, notifOrders: notifOrders);
      _notify();
    }
    return err;
  }

  @override
  void dispose() {
    _disposed = true;
    _authSub?.cancel();
    _cancelLive();
    super.dispose();
  }
}

class CatScope extends InheritedNotifier<CatController> {
  const CatScope({
    super.key,
    required CatController controller,
    required super.child,
  }) : super(notifier: controller);

  static CatController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<CatScope>();
    return scope!.notifier!;
  }

  static CatController read(BuildContext context) {
    final element =
        context.getElementForInheritedWidgetOfExactType<CatScope>();
    final widget = element?.widget as CatScope?;
    return widget!.notifier!;
  }
}
