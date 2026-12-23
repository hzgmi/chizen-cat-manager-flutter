import 'dart:async';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../app/theme.dart';
import '../../core/format.dart';
import '../../data/ai_service.dart';
import '../../data/cat_catalog.dart';
import '../../data/cat_cats.dart';
import '../../data/cat_form_specs.dart';
import '../../data/models.dart';
import '../../state/cat_controller.dart';
import '../../widgets/common.dart';
import '../more/more_widgets.dart';
import 'product_helpers.dart';
import 'product_preview.dart';

/// ───────────────────────── بيانات داخلية للنموذج ─────────────────────────

class _ImageColor {
  _ImageColor({required this.name, required this.hex});

  String name;
  String hex;
}

class _FormImage {
  _FormImage({
    this.url = '',
    this.bytes,
    this.name = '',
    this.color,
  });

  String url;
  Uint8List? bytes;
  String name;
  bool uploading = false;
  String? error;
  _ImageColor? color;

  bool get hasUrl => url.trim().isNotEmpty;
}

class _SpecRow {
  _SpecRow({String key = '', String value = ''})
      : key = TextEditingController(text: key),
        value = TextEditingController(text: value);

  final TextEditingController key;
  final TextEditingController value;

  void dispose() {
    key.dispose();
    value.dispose();
  }
}

class _AddonRow {
  _AddonRow({String name = '', String price = '', String stock = ''})
      : name = TextEditingController(text: name),
        price = TextEditingController(text: price),
        stock = TextEditingController(text: stock);

  final TextEditingController name;
  final TextEditingController price;
  final TextEditingController stock;

  void dispose() {
    name.dispose();
    price.dispose();
    stock.dispose();
  }
}

class _ColorPickResult {
  const _ColorPickResult.save(this.color) : remove = false;
  const _ColorPickResult.remove()
      : color = null,
        remove = true;

  final _ImageColor? color;
  final bool remove;
}

/// ───────────────────────── نموذج إضافة / تعديل المنتج ─────────────────────────

class ProductForm extends StatefulWidget {
  const ProductForm({
    super.key,
    this.existing,
    required this.rates,
    required this.suppliers,
    required this.myCat,
    this.categoryNames = const <String, String>{},
    this.onSaved,
  });

  final ProductRecord? existing;
  final ExchangeRates rates;
  final List<Map<String, dynamic>> suppliers;
  final String myCat;
  final Map<String, String> categoryNames;
  final VoidCallback? onSaved;

  @override
  State<ProductForm> createState() => _ProductFormState();
}

class _ProductFormState extends State<ProductForm> {
  late final TextEditingController _name;
  late final TextEditingController _sku;
  late final TextEditingController _desc;
  late final TextEditingController _features;
  late final TextEditingController _price;
  late final TextEditingController _oldPrice;
  late final TextEditingController _wholesale;
  late final TextEditingController _cost;
  late final TextEditingController _stock;
  late final TextEditingController _minOrder;
  late final TextEditingController _threshold;
  late final TextEditingController _weight;
  late final TextEditingController _boxes;
  late final TextEditingController _flashPrice;
  late final TextEditingController _flashStock;
  late final TextEditingController _flashEndsAt;
  late final TextEditingController _newSubcat;
  final TextEditingController _customWeight = TextEditingController();
  String _customWeightUnit = 'g';

  String _brand = '';
  String _currency = 'YER';
  String _supplierKey = '';
  String _subcatKey = '';
  String _saleType = 'box_only';

  bool _featured = false;
  bool _freeShip = false;
  bool _codEnabled = true;
  bool _active = true;
  bool _flashEnabled = false;
  bool _ramDisabled = false;
  bool _busy = false;
  bool _aiBusy = false;
  bool _aiStatusError = false;
  bool _aiStatusWarn = false;
  bool _loadingConfigs = true;

  String _aiStatus = 'ارفع صورة وسيبدأ التوليد تلقائياً.';

  final List<_FormImage> _images = <_FormImage>[];
  final List<_SpecRow> _specs = <_SpecRow>[];
  final List<_AddonRow> _addons = <_AddonRow>[];

  final Set<String> _sizes = <String>{};
  final Set<String> _kidSizes = <String>{};
  final Set<String> _shoeSizes = <String>{};
  final Set<String> _rams = <String>{};
  final Set<String> _storages = <String>{};
  final Set<String> _weights = <String>{};

  final Map<String, TextEditingController> _ramPrices =
      <String, TextEditingController>{};
  final Map<String, TextEditingController> _storagePrices =
      <String, TextEditingController>{};
  final Map<String, TextEditingController> _storageRam =
      <String, TextEditingController>{};
  final Map<String, TextEditingController> _weightPrices =
      <String, TextEditingController>{};
  final Map<String, String> _weightImages = <String, String>{};
  final Map<String, String> _weightLabels = <String, String>{};
  final Map<String, TextEditingController> _attrCtrls =
      <String, TextEditingController>{};

  List<Map<String, String>> _legacyColors = <Map<String, String>>[];
  List<Map<String, dynamic>> _supplierList = <Map<String, dynamic>>[];
  List<Map<String, String>> _subcats = <Map<String, String>>[];
  List<CatBrand> _brandOptions = <CatBrand>[];
  Map<String, dynamic>? _aiConfigCache;

  final GlobalKey _imagesKey = GlobalKey();
  final GlobalKey _basicKey = GlobalKey();
  final GlobalKey _categoryKey = GlobalKey();
  final GlobalKey _pricingKey = GlobalKey();
  final GlobalKey _stockKey = GlobalKey();
  final GlobalKey _sizesKey = GlobalKey();
  final GlobalKey _packagingKey = GlobalKey();
  final GlobalKey _variantsKey = GlobalKey();
  final GlobalKey _weightsKey = GlobalKey();
  final GlobalKey _colorsKey = GlobalKey();
  final GlobalKey _optionsKey = GlobalKey();
  final GlobalKey _addonsKey = GlobalKey();
  final GlobalKey _actionsKey = GlobalKey();

  bool get _isNew => widget.existing == null;

  CatFormProfile get _profile => catFormProfile(_writeCategory);

  String get _writeCategory {
    final existingCat = widget.existing == null
        ? ''
        : asString(widget.existing!.data['category']).trim();
    if (existingCat.isNotEmpty && sameCatGroup(existingCat, widget.myCat)) {
      return existingCat;
    }
    return preferredWriteCategory(widget.myCat);
  }

  @override
  void initState() {
    super.initState();
    final p = widget.existing;
    final d = p?.data ?? const <String, dynamic>{};

    _name = TextEditingController(text: p == null ? '' : moreText(d['name']).trim());
    _sku = TextEditingController(text: p == null ? '' : moreText(d['sku']).trim());
    _brand = p == null ? '' : normName(d['brand']).trim();
    final desc = p == null ? '' : moreText(d['description'] ?? d['desc']).trim();
    _desc = TextEditingController(text: desc);
    _features = TextEditingController(
      text: p == null ? '' : productFeatureList(d['features']).join('\n'),
    );
    _price = TextEditingController(
      text: p == null ? '' : _numText(d['price'] ?? d['basePrice']),
    );
    _oldPrice = TextEditingController(
      text: p == null ? '' : _numText(d['oldPrice'] ?? d['compareAtPrice']),
    );
    _wholesale = TextEditingController(
      text: p == null ? '' : _numText(d['wholesale']),
    );
    _cost = TextEditingController(
      text: p == null ? '' : _numText(d['cost'] ?? d['costPrice']),
    );
    _stock = TextEditingController(
      text: p == null ? '0' : _numText(d['stock']),
    );
    _minOrder = TextEditingController(
      text: p == null ? '1' : _numText(d['minOrder'] ?? 1),
    );
    _threshold = TextEditingController(
      text: p == null
          ? '5'
          : _numText(d['threshold'] ?? d['lowStockThreshold'] ?? 5),
    );
    _weight = TextEditingController(
      text: p == null ? '' : _numText(d['weight']),
    );
    _boxes = TextEditingController(
      text: p == null ? '1' : _numText(d['boxes'] ?? 1),
    );
    _flashPrice = TextEditingController(
      text: p == null ? '' : _numText(d['flashPrice']),
    );
    _flashStock = TextEditingController(
      text: p == null ? '' : _numText(d['flashStock']),
    );
    _flashEndsAt = TextEditingController(
      text: p == null ? '' : _fmtDateInput(parseProductDate(d['flashEndsAt'])),
    );
    _newSubcat = TextEditingController();

    _currency = _normalizeCurrency(
      p == null
          ? 'YER'
          : (moreText(d['currency']).trim().isEmpty
              ? (d['priceYER'] != null ? 'YER' : 'SAR')
              : moreText(d['currency'])),
    );
    _saleType = asString(d['saleType']).trim() == 'box_and_piece'
        ? 'box_and_piece'
        : 'box_only';
    _featured = moreTruthy(d['featured']);
    _freeShip = moreTruthy(d['freeShip']);
    _codEnabled = d['codEnabled'] == null ? true : moreTruthy(d['codEnabled']);
    _active = p == null ? true : d['active'] != false;
    _flashEnabled = moreTruthy(d['flashEnabled']);

    _brandOptions = categoryBrands(_writeCategory).toList(growable: true);
    _subcats = _defaultSubcats();
    _subcatKey = asString(d['subcat']).trim();
    if (_subcatKey.isEmpty) {
      final existingSubs = _stringList(d['subcats']);
      if (existingSubs.isNotEmpty) _subcatKey = existingSubs.first;
    }
    if (_subcatKey.isNotEmpty &&
        !_subcats.any((s) => s['key'] == _subcatKey)) {
      _subcats.add(<String, String>{'key': _subcatKey, 'name': _subcatKey});
    }

    _initSpecs(p);
    _initCategoryFields(p);
    _initAddons(p);
    _initImages(p);
    _initSizes(p);
    _initVariants(p);
    _initSuppliers();

    _price.addListener(_onMoneyChanged);
    _oldPrice.addListener(_onMoneyChanged);
    _cost.addListener(_onMoneyChanged);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadConfigs();
    });
  }

  void _initSpecs(ProductRecord? p) {
    final rows = p == null
        ? const <Map<String, String>>[]
        : productSpecList(p.data['specs']);
    for (final r in rows) {
      _specs.add(_SpecRow(key: r['key'] ?? '', value: r['value'] ?? ''));
    }
    if (_specs.isEmpty) _specs.add(_SpecRow());
  }

  void _initCategoryFields(ProductRecord? p) {
    final profile = _profile;
    for (final f in profile.allFields) {
      _attrCtrls[f.key] = TextEditingController();
    }
    if (p == null) return;
    final d = p.data;
    final attrs = asMap(d['attributes']);

    String topLevel(CatFieldDef f) {
      const keys = <String>{
        'unit',
        'netWeight',
        'netWeightUnit',
        'expiryDate',
        'countryOfOrigin',
        'packageType',
        'storageMethod',
      };
      if (!keys.contains(f.key)) return '';
      return f.isNumber
          ? _numText(d[f.key])
          : asString(d[f.key]).trim();
    }

    String specFallback(CatFieldDef f) {
      for (final row in _specs) {
        final k = row.key.text.trim();
        if (k == f.label || k == f.key) return row.value.text.trim();
      }
      return '';
    }

    String initialFor(CatFieldDef f) {
      var v = asString(attrs[f.key]).trim();
      if (v.isEmpty) v = topLevel(f);
      if (v.isEmpty) v = specFallback(f);
      if (v.isEmpty && profile.category == 'supermarket') {
        final w = moreNum(_weight.text);
        if (w > 0) {
          if (f.key == 'netWeight') v = _numText(w);
          if (f.key == 'netWeightUnit') v = 'كجم';
        }
      }
      return v;
    }

    for (final f in profile.allFields) {
      _attrCtrls[f.key]!.text = initialFor(f);
    }

    // ننقل المواصفات القديمة المطابقة لحقول القسم إلى الحقول المخصصة
    // حتى لا تظهر مرتين في المحرر.
    final labels = <String>{};
    for (final f in profile.allFields) {
      labels.add(f.label);
      labels.add(f.key);
    }
    final kept = <_SpecRow>[];
    for (final row in _specs) {
      final k = row.key.text.trim();
      if (labels.contains(k)) {
        row.dispose();
        continue;
      }
      kept.add(row);
    }
    _specs
      ..clear()
      ..addAll(kept);
    if (_specs.isEmpty) _specs.add(_SpecRow());
  }

  void _initAddons(ProductRecord? p) {
    if (p == null) return;
    for (final a in productAddonList(p.data['addons'])) {
      _addons.add(
        _AddonRow(
          name: asString(a['name']),
          price: _numText(a['price']),
          stock: _numText(a['stock']),
        ),
      );
    }
  }

  void _initImages(ProductRecord? p) {
    if (p == null) return;
    final d = p.data;
    final links = _imageColorLinks(d);
    for (final url in normalizeProductImages(d)) {
      _images.add(
        _FormImage(
          url: url,
          name: 'صورة محفوظة',
          color: links[url],
        ),
      );
    }
    _legacyColors = _legacyColorsOf(d['colors']);
  }

  void _initSizes(ProductRecord? p) {
    if (p == null) return;
    final d = p.data;
    _sizes.addAll(_stringList(d['sizes']));
    _kidSizes.addAll(_stringList(d['kidSizes']));
    _shoeSizes.addAll(_stringList(d['shoeSizes']));
  }

  void _initVariants(ProductRecord? p) {
    if (p == null) return;
    final d = p.data;
    final rams = productRamOptions(d);
    final storages = productStorageOptions(d);
    final weights = productWeightOptions(d);

    for (final r in rams) {
      final v = asString(r['value']).trim();
      if (v.isEmpty) continue;
      _rams.add(v);
      _ramPrices[v] = TextEditingController(text: _numText(r['price']));
    }
    for (final s in storages) {
      final v = asString(s['value']).trim();
      if (v.isEmpty) continue;
      _storages.add(v);
      _storagePrices[v] = TextEditingController(text: _numText(s['price']));
      _storageRam[v] = TextEditingController(text: asString(s['ram']).trim());
    }
    for (final w in weights) {
      final key = asString(w['key']).trim().isEmpty
          ? _numText(w['kg'])
          : asString(w['key']).trim();
      if (key.isEmpty) continue;
      _weights.add(key);
      final lbl = asString(w['label']).trim();
      _weightLabels[key] =
          lbl.isNotEmpty ? lbl : weightLabelForKey(key, label: '');
      _weightPrices[key] = TextEditingController(text: _numText(w['price']));
      _weightImages[key] = asString(w['image']).trim();
    }

    final anyStorage = _storages.isNotEmpty;
    final anyRamLinked = _storageRam.values
        .any((c) => c.text.trim().isNotEmpty);
    _ramDisabled = moreTruthy(d['ramDisabled']) ||
        (anyStorage && !anyRamLinked && _rams.isEmpty);
  }

  void _initSuppliers() {
    final all = widget.suppliers
        .map((e) => Map<String, dynamic>.from(e))
        .toList(growable: false);
    final filtered = <Map<String, dynamic>>[];
    for (final s in all) {
      if (supplierMatchesCategory(s, _writeCategory)) filtered.add(s);
    }

    final p = widget.existing;
    if (p != null) {
      final d = p.data;
      final exId = asString(d['supplierId']).trim().isNotEmpty
          ? asString(d['supplierId']).trim()
          : asString(d['supplier']).trim();
      final exName = asString(d['supplierName']).trim().isNotEmpty
          ? asString(d['supplierName']).trim()
          : normName(d['supplier']).trim();
      final exPhone = asString(d['supplierPhone']).trim();

      Map<String, dynamic>? found;
      for (final s in all) {
        if (_supplierMatches(s, exId, exName, exPhone)) {
          found = s;
          break;
        }
      }
      if (found != null) {
        final existingIndex =
            filtered.indexWhere((s) => _sameSupplier(s, found!));
        if (existingIndex < 0) filtered.add(found);
        final idx = filtered.indexWhere((s) => _sameSupplier(s, found!));
        if (idx >= 0) _supplierKey = 's$idx';
      } else if (exId.isNotEmpty || exName.isNotEmpty || exPhone.isNotEmpty) {
        filtered.add(<String, dynamic>{
          'id': exId.isNotEmpty
              ? exId
              : (exPhone.isNotEmpty ? exPhone : exName),
          'name': exName,
          'phone': exPhone,
          'category': asString(d['supplierCategory']).trim(),
        });
        _supplierKey = 's${filtered.length - 1}';
      }
    }

    _supplierList = filtered;
    if (_supplierKey.startsWith('s')) {
      final i = int.tryParse(_supplierKey.substring(1)) ?? -1;
      if (i < 0 || i >= _supplierList.length) _supplierKey = '';
    } else {
      _supplierKey = '';
    }
  }

  Future<void> _loadConfigs() async {
    final c = CatScope.read(context);
    try {
      final cats = await c.fetchConfig('categories');
      if (!mounted) return;
      final merged = <String, Map<String, String>>{};
      void addSub(Map<String, String> sub) {
        final key = (sub['key'] ?? '').trim();
        if (key.isEmpty) return;
        merged.putIfAbsent(
          key,
          () => <String, String>{
            'key': key,
            'name': (sub['name'] ?? '').trim().isEmpty
                ? key
                : (sub['name'] ?? '').trim(),
          },
        );
      }

      for (final s in _defaultSubcats()) {
        addSub(s);
      }
      for (final entry in asList(cats['list'])) {
        if (entry is! Map) continue;
        final key = preferredWriteCategory(asString(entry['key']));
        if (!sameCatGroup(key, _writeCategory)) continue;
        for (final sub in <dynamic>[
          ...asList(entry['subs']),
          ...asList(entry['subcats']),
        ]) {
          if (sub is Map) {
            addSub(<String, String>{
              'key': asString(sub['key']).trim(),
              'name': asString(sub['name']).trim(),
            });
          }
        }
      }
      if (_subcatKey.trim().isNotEmpty) {
        merged.putIfAbsent(
          _subcatKey,
          () => <String, String>{'key': _subcatKey, 'name': _subcatKey},
        );
      }
      if (!mounted) return;
      setState(() {
        _subcats = merged.values.toList(growable: true);
        _loadingConfigs = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingConfigs = false);
    }
  }

  @override
  void dispose() {
    _price.removeListener(_onMoneyChanged);
    _oldPrice.removeListener(_onMoneyChanged);
    _cost.removeListener(_onMoneyChanged);
    _name.dispose();
    _sku.dispose();
    _desc.dispose();
    _features.dispose();
    _price.dispose();
    _oldPrice.dispose();
    _wholesale.dispose();
    _cost.dispose();
    _stock.dispose();
    _minOrder.dispose();
    _threshold.dispose();
    _weight.dispose();
    _boxes.dispose();
    _flashPrice.dispose();
    _flashStock.dispose();
    _flashEndsAt.dispose();
    _newSubcat.dispose();
    _customWeight.dispose();
    for (final c in _attrCtrls.values) {
      c.dispose();
    }
    for (final r in _specs) {
      r.dispose();
    }
    for (final a in _addons) {
      a.dispose();
    }
    for (final c in _ramPrices.values) {
      c.dispose();
    }
    for (final c in _storagePrices.values) {
      c.dispose();
    }
    for (final c in _storageRam.values) {
      c.dispose();
    }
    for (final c in _weightPrices.values) {
      c.dispose();
    }
    super.dispose();
  }

  // ───────────────────────── helpers ─────────────────────────

  void _onMoneyChanged() {
    if (mounted) setState(() {});
  }

  String _normalizeCurrency(String raw) {
    final c = raw.trim().toUpperCase();
    return const <String>['YER', 'SAR', 'USD'].contains(c) ? c : 'YER';
  }

  String _numText(dynamic v) {
    if (v == null) return '';
    if (v is num) return moreFmtNum(v);
    final s = v.toString().trim();
    if (s.isEmpty) return '';
    final n = double.tryParse(s.replaceAll(',', ''));
    return n == null ? s : moreFmtNum(n);
  }

  String _fmtDateInput(DateTime? dt) {
    if (dt == null) return '';
    final l = dt.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${l.year}-${two(l.month)}-${two(l.day)} ${two(l.hour)}:${two(l.minute)}';
  }

  static List<String> _stringList(dynamic raw) {
    final out = <String>[];
    void add(String t) {
      if (t.isNotEmpty && !out.contains(t)) out.add(t);
    }

    if (raw is List) {
      for (final x in raw) {
        add(x == null ? '' : x.toString().trim());
      }
    } else if (raw is String) {
      for (final part in raw.split(RegExp(r'[,\n;]+'))) {
        add(part.trim());
      }
    }
    return out;
  }

  List<Map<String, String>> _defaultSubcats() {
    final pref = preferredWriteCategory(_writeCategory);
    final raw = kDefaultSubcats[pref] ?? const <Map<String, String>>[];
    return raw
        .map((e) => <String, String>{
              'key': e['key'] ?? '',
              'name': e['name'] ?? '',
            })
        .toList(growable: true);
  }

  String _subcatName() {
    for (final s in _subcats) {
      if (s['key'] == _subcatKey) return s['name'] ?? _subcatKey;
    }
    return _subcatKey;
  }

  Map<String, dynamic>? _selectedSupplier() {
    if (!_supplierKey.startsWith('s')) return null;
    final i = int.tryParse(_supplierKey.substring(1)) ?? -1;
    if (i < 0 || i >= _supplierList.length) return null;
    return _supplierList[i];
  }

  String _supplierIdOf(Map<String, dynamic> s) {
    final id = asString(s['id']).trim();
    if (id.isNotEmpty) return id;
    final phone = asString(s['phone']).trim();
    if (phone.isNotEmpty) return phone;
    return asString(s['name']).trim();
  }

  bool _supplierMatches(
    Map<String, dynamic> s,
    String id,
    String name,
    String phone,
  ) {
    final sid = asString(s['id']).trim();
    final sname = asString(s['name']).trim();
    final sphone = asString(s['phone']).trim();
    return (id.isNotEmpty && sid == id) ||
        (phone.isNotEmpty && sphone == phone) ||
        (name.isNotEmpty && sname == name);
  }

  bool _sameSupplier(Map<String, dynamic> a, Map<String, dynamic> b) {
    final aid = asString(a['id']).trim();
    final bid = asString(b['id']).trim();
    if (aid.isNotEmpty && bid.isNotEmpty && aid == bid) return true;
    final aphone = asString(a['phone']).trim();
    final bphone = asString(b['phone']).trim();
    if (aphone.isNotEmpty && bphone.isNotEmpty && aphone == bphone) {
      return true;
    }
    final aname = asString(a['name']).trim();
    final bname = asString(b['name']).trim();
    return aname.isNotEmpty && aname == bname;
  }

  Map<String, _ImageColor> _imageColorLinks(Map<String, dynamic> d) {
    final out = <String, _ImageColor>{};
    void add(String url, dynamic raw) {
      final u = url.trim();
      if (u.isEmpty) return;
      final color = _parseColor(raw);
      if (color != null) out[u] = color;
    }

    final raw = d['imageColors'];
    if (raw is List) {
      for (final e in raw) {
        if (e is Map) {
          add(asString(e['url'] ?? e['image']), e['color'] ?? e);
        }
      }
    } else if (raw is Map) {
      raw.forEach((url, color) => add(url.toString(), color));
    }
    return out;
  }

  _ImageColor? _parseColor(dynamic raw) {
    if (raw == null) return null;
    if (raw is String) {
      final hex = normalizeHexColor(raw, fallback: '');
      if (hex.isEmpty) return null;
      return _ImageColor(name: '', hex: hex);
    }
    if (raw is Map) {
      final hex = normalizeHexColor(
        asString(raw['hex'] ?? raw['value']),
        fallback: '',
      );
      if (hex.isEmpty) return null;
      final name = asString(raw['name'] ?? raw['label']).trim();
      return _ImageColor(name: name, hex: hex);
    }
    return null;
  }

  List<Map<String, String>> _legacyColorsOf(dynamic raw) {
    final out = <Map<String, String>>[];
    void add(_ImageColor? c) {
      if (c == null) return;
      final name = c.name.trim().isEmpty ? c.hex : c.name.trim();
      if (out.any((e) => e['hex'] == c.hex && e['name'] == name)) return;
      out.add(<String, String>{'name': name, 'hex': c.hex});
    }

    if (raw is List) {
      for (final e in raw) {
        add(_parseColor(e));
      }
    } else if (raw is Map) {
      raw.forEach((name, hex) {
        final parsed = _parseColor(
          hex is String
              ? <String, dynamic>{'name': name, 'hex': hex}
              : hex,
        );
        add(parsed);
      });
    }
    return out;
  }

  void _detectIphone() {
    if (!_profile.showRamStorage) return;
    if (_ramDisabled) return;
    if (isIphoneProduct(_brand, _name.text)) {
      setState(() => _ramDisabled = true);
    }
  }

  String _friendlyError(Object e) {
    if (e is AiNotConfiguredException) {
      return 'الذكاء الاصطناعي غير مهيأ حالياً — اكتب البيانات يدوياً.';
    }
    if (e is AiException) return e.message;
    if (e is ImageProcessingException) return e.message;
    if (e is ImageUploadException) return e.message;
    var s = e.toString().replaceFirst('Exception: ', '').trim();
    if (s.isEmpty) s = 'حدث خطأ غير متوقع';
    return s;
  }

  void _snack(String message, {bool error = false}) {
    if (!mounted) return;
    showChzSnack(context, message, error: error);
  }

  void _jumpTo(GlobalKey key) {
    final ctx = key.currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(
      ctx,
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
      alignment: 0.02,
    );
  }

  // ───────────────────────── الصور ─────────────────────────

  List<_FormImage> _readyImages() =>
      _images.where((i) => i.hasUrl).toList(growable: false);

  Future<void> _pickImages() async {
    if (_busy) return;
    if (_images.length >= 10) {
      _snack('⚠️ حد أقصى 10 صور', error: true);
      return;
    }
    final remaining = 10 - _images.length;
    final picker = ImagePicker();
    List<XFile> files;
    try {
      files = await picker.pickMultiImage(limit: remaining);
    } catch (_) {
      try {
        files = await picker.pickMultiImage();
      } catch (e) {
        _snack('❌ تعذّر فتح معرض الصور: ${_friendlyError(e)}', error: true);
        return;
      }
    }
    if (files.isEmpty) return;
    final selected = files.take(remaining).toList(growable: false);
    final added = <_FormImage>[];
    for (final f in selected) {
      try {
        final bytes = await f.readAsBytes();
        if (bytes.isEmpty) continue;
        added.add(_FormImage(bytes: bytes, name: f.name));
      } catch (_) {
        // نتجاوز الملف التالف ونكمل بالباقي.
      }
    }
    if (added.isEmpty) {
      _snack('❌ تعذّر قراءة الصور المحددة', error: true);
      return;
    }
    if (!mounted) return;
    setState(() => _images.addAll(added));
    for (final item in added) {
      await _processImage(item);
    }
    if (!mounted) return;
    await _maybeAutoAi();
  }

  Future<void> _processImage(_FormImage item) async {
    final raw = item.bytes;
    if (raw == null || raw.isEmpty) return;
    if (item.uploading) return;
    setState(() {
      item.uploading = true;
      item.error = null;
    });
    try {
      final compressed = await compressProductImage(raw);
      if (!mounted || !_images.contains(item)) return;
      setState(() => item.bytes = compressed);
      final url = await uploadProductImage(compressed);
      if (!mounted || !_images.contains(item)) return;
      setState(() {
        item.url = url;
        item.uploading = false;
        item.error = null;
      });
    } catch (e) {
      if (!mounted || !_images.contains(item)) return;
      setState(() {
        item.uploading = false;
        item.error = _friendlyError(e);
      });
    }
  }

  Future<void> _addImageByUrl() async {
    if (_images.length >= 10) {
      _snack('⚠️ حد أقصى 10 صور', error: true);
      return;
    }
    final url = await showTextPrompt(
      context,
      title: 'إضافة صورة برابط',
      label: 'رابط الصورة',
      hint: 'https://...',
      note: 'استخدم هذا الخيار فقط إذا كانت الصورة مرفوعة مسبقاً.',
      required: true,
    );
    if (url == null || !mounted) return;
    final u = url.trim();
    if (!(u.startsWith('http://') || u.startsWith('https://'))) {
      _snack('❌ رابط غير صالح', error: true);
      return;
    }
    if (_images.any((i) => i.url.trim() == u)) {
      _snack('⚠️ الصورة مضافة مسبقاً', error: true);
      return;
    }
    setState(() => _images.add(_FormImage(url: u, name: 'رابط')));
    await _maybeAutoAi();
  }

  void _removeImage(int index) {
    if (index < 0 || index >= _images.length) return;
    setState(() {
      _images.removeAt(index);
      if (_images.isEmpty) {
        _aiStatus = 'ارفع صورة وسيبدأ التوليد تلقائياً.';
        _aiStatusError = false;
        _aiStatusWarn = false;
      }
    });
  }

  void _setMainImage(int index) {
    if (index <= 0 || index >= _images.length) return;
    setState(() {
      final img = _images.removeAt(index);
      _images.insert(0, img);
    });
  }

  void _moveImage(int index, int delta) {
    final target = index + delta;
    if (index < 0 || index >= _images.length) return;
    if (target < 0 || target >= _images.length) return;
    setState(() {
      final img = _images.removeAt(index);
      _images.insert(target, img);
    });
  }

  // ───────────────────────── الذكاء الاصطناعي ─────────────────────────

  bool _hasSpecs() => _specs.any(
        (r) => r.key.text.trim().isNotEmpty && r.value.text.trim().isNotEmpty,
      );

  Future<void> _maybeAutoAi() async {
    if (!_isNew || _aiBusy) return;
    if (!_images.any((i) => i.hasUrl)) return;
    final need = _name.text.trim().isEmpty ||
        _desc.text.trim().isEmpty ||
        _features.text.trim().isEmpty ||
        !_hasSpecs();
    if (!need) return;
    await _runAi(force: false);
  }

  Future<void> _runAi({required bool force}) async {
    if (_aiBusy) return;
    final sources = _images
        .where((i) => i.hasUrl || (i.bytes?.isNotEmpty ?? false))
        .take(6)
        .toList(growable: false);
    if (sources.isEmpty) {
      setState(() {
        _aiStatus = 'ارفع صورة أولاً ليبدأ التوليد التلقائي.';
        _aiStatusError = false;
        _aiStatusWarn = false;
      });
      return;
    }

    setState(() {
      _aiBusy = true;
      _aiStatus = 'الذكاء الاصطناعي يقرأ الصور ويكتب البيانات...';
      _aiStatusError = false;
      _aiStatusWarn = false;
    });

    try {
      final controller = CatScope.read(context);
      var cfg = _aiConfigCache;
      if (cfg == null) {
        cfg = await controller.fetchConfig('ai');
        _aiConfigCache = cfg;
      }
      if (AiService.apiKeyOf(cfg).isEmpty) {
        if (!mounted) return;
        setState(() {
          _aiBusy = false;
          _aiStatus = 'الذكاء الاصطناعي غير مهيأ حالياً — اكتب البيانات يدوياً.';
          _aiStatusWarn = true;
          _aiStatusError = false;
        });
        return;
      }

      final bytesList = <Uint8List>[];
      for (final img in sources) {
        final local = img.bytes;
        if (local != null && local.isNotEmpty) {
          bytesList.add(local);
          continue;
        }
        if (!img.hasUrl) continue;
        try {
          final remote = await fetchRemoteImageBytes(img.url);
          if (remote.isNotEmpty) bytesList.add(remote);
        } catch (_) {
          // نتجاوز الصورة التي تعذّر تنزيلها.
        }
      }
      if (bytesList.isEmpty) {
        throw const AiException('تعذّر تجهيز الصور لتحليلها');
      }

      final draft = await AiService.generate(
        config: cfg,
        images: bytesList,
        categoryLabel: catDisplayName(_writeCategory, widget.categoryNames),
        subcategoryName: _subcatName(),
        brand: _brand,
      );
      if (!mounted) return;
      final filled = _applyAiDraft(draft, force: force);
      setState(() {
        _aiBusy = false;
        _aiStatusError = false;
        _aiStatusWarn = false;
        if (filled.isEmpty) {
          _aiStatus =
              'لم يتم تغيير الحقول المملوءة. استخدم «توليد الآن» لإعادة الكتابة.';
        } else {
          _aiStatus = '✅ تمت تعبئة ${filled.join(' + ')} من الصور — عدّل ما تريد ثم أكمل.';
        }
      });
    } catch (e) {
      if (!mounted) return;
      final notConfigured = e is AiNotConfiguredException;
      setState(() {
        _aiBusy = false;
        _aiStatus = _friendlyError(e);
        _aiStatusWarn = notConfigured;
        _aiStatusError = !notConfigured;
      });
    }
  }

  List<String> _applyAiDraft(AiProductDraft draft, {required bool force}) {
    final filled = <String>[];
    if ((force || _name.text.trim().isEmpty) && draft.name.trim().isNotEmpty) {
      _name.text = draft.name.trim();
      filled.add('الاسم');
    }
    if ((force || _desc.text.trim().isEmpty) &&
        draft.description.trim().isNotEmpty) {
      _desc.text = draft.description.trim();
      filled.add('الوصف');
    }
    if ((force || _features.text.trim().isEmpty) && draft.features.isNotEmpty) {
      _features.text = draft.features.join('\n');
      filled.add('المميزات');
    }
    if ((force || !_hasSpecs()) && draft.specs.isNotEmpty) {
      _replaceSpecs(draft.specs);
      filled.add('المواصفات');
    }
    if (filled.isNotEmpty) _detectIphone();
    return filled;
  }

  void _replaceSpecs(List<AiSpecPair> pairs) {
    for (final row in _specs) {
      row.dispose();
    }
    _specs.clear();
    for (final pair in pairs.take(12)) {
      _specs.add(_SpecRow(key: pair.key, value: pair.value));
    }
    if (_specs.isEmpty) _specs.add(_SpecRow());
  }

  // ───────────────────────── الألوان ─────────────────────────

  Future<void> _pickColorForImage(int index) async {
    if (index < 0 || index >= _images.length) return;
    final current = _images[index].color;
    final result = await showChzDialog<_ColorPickResult>(
      context,
      title: '🎨 ربط الصورة بلون',
      maxWidth: 430,
      child: _ColorPickerContent(initial: current),
    );
    if (result == null || !mounted) return;
    setState(() {
      if (result.remove) {
        _images[index].color = null;
      } else {
        _images[index].color = result.color;
      }
    });
  }

  List<Map<String, dynamic>> _derivedColors() {
    final out = <Map<String, dynamic>>[];
    for (final img in _images) {
      final c = img.color;
      if (c == null || !img.hasUrl) continue;
      final name = c.name.trim().isEmpty ? c.hex : c.name.trim();
      if (out.any((e) => e['hex'] == c.hex && e['name'] == name)) continue;
      final count = _images
          .where((i) => i.color != null && i.color!.hex == c.hex)
          .length;
      out.add(<String, dynamic>{'name': name, 'hex': c.hex, 'count': count});
    }
    return out;
  }

  // ───────────────────────── الأقسام الفرعية ─────────────────────────

  void _addSubcatInline() {
    final name = _newSubcat.text.trim();
    if (name.isEmpty) {
      _snack('⚠️ اكتب اسم القسم الفرعي', error: true);
      return;
    }
    var key = name
        .toLowerCase()
        .replaceAll(RegExp(r'\s+'), '_')
        .replaceAll(RegExp(r'[^\w\u0600-\u06FF_]'), '');
    if (key.length > 40) key = key.substring(0, 40);
    if (key.isEmpty) key = 'sub_${DateTime.now().millisecondsSinceEpoch}';
    final existing =
        _subcats.where((s) => s['key'] == key || s['name'] == name).toList();
    if (existing.isNotEmpty) {
      setState(() {
        _subcatKey = existing.first['key'] ?? key;
        _newSubcat.clear();
      });
      _snack('✅ القسم الفرعي موجود وتم اختياره');
      return;
    }
    setState(() {
      _subcats.add(<String, String>{'key': key, 'name': name});
      _subcatKey = key;
      _newSubcat.clear();
    });
    _snack('✅ تمت إضافة القسم الفرعي مع المنتج');
  }

  // ───────────────────────── المواصفات والإضافات ─────────────────────────

  void _addSpecRow({String key = '', String value = ''}) {
    setState(() => _specs.add(_SpecRow(key: key, value: value)));
  }

  void _removeSpecRow(int index) {
    if (index < 0 || index >= _specs.length) return;
    setState(() {
      final row = _specs.removeAt(index);
      row.dispose();
      if (_specs.isEmpty) _specs.add(_SpecRow());
    });
  }

  void _addAddonRow() {
    setState(() => _addons.add(_AddonRow()));
  }

  void _removeAddonRow(int index) {
    if (index < 0 || index >= _addons.length) return;
    setState(() {
      final row = _addons.removeAt(index);
      row.dispose();
    });
  }

  // ───────────────────────── المقاسات والخيارات ─────────────────────────

  void _toggleIn(Set<String> set, String value) {
    setState(() {
      if (!set.remove(value)) set.add(value);
    });
  }

  void _toggleRam(String value) {
    setState(() {
      if (!_rams.remove(value)) {
        _rams.add(value);
        _ramPrices.putIfAbsent(value, () => TextEditingController());
      }
    });
  }

  void _toggleStorage(String value) {
    setState(() {
      if (!_storages.remove(value)) {
        _storages.add(value);
        _storagePrices.putIfAbsent(value, () => TextEditingController());
        _storageRam.putIfAbsent(value, () => TextEditingController());
      }
    });
  }

  String _weightLabel(String key) =>
      weightLabelForKey(key, label: _weightLabels[key] ?? '');

  void _toggleWeight(String value) {
    final key = value.trim();
    if (key.isEmpty) return;
    setState(() {
      if (_weights.remove(key)) return;
      _weights.add(key);
      _weightLabels[key] =
          weightLabelForKey(key, label: _weightLabels[key] ?? '');
      _weightPrices.putIfAbsent(key, () => TextEditingController());
    });
  }

  void _selectWeightKey(String key, {String label = ''}) {
    final k = key.trim();
    if (k.isEmpty) return;
    setState(() {
      _weights.add(k);
      if (label.trim().isNotEmpty) {
        _weightLabels[k] = label.trim();
      } else {
        _weightLabels.putIfAbsent(k, () => weightLabelForKey(k));
      }
      _weightPrices.putIfAbsent(k, () => TextEditingController());
    });
  }

  void _addCustomWeight() {
    final raw = _customWeight.text.trim().replaceAll(',', '.');
    final n = double.tryParse(raw);
    if (n == null || n <= 0) {
      _snack('⚠️ أدخل وزناً صحيحاً أكبر من صفر', error: true);
      return;
    }
    final grams = _customWeightUnit == 'g'
        ? n.round()
        : (n * 1000).round();
    if (grams < 1) {
      _snack('⚠️ الوزن يجب أن يكون جراماً واحداً على الأقل', error: true);
      return;
    }
    if (grams > 1000000) {
      _snack('⚠️ الوزن كبير جداً', error: true);
      return;
    }
    final key = formatWeightKeyKg(grams / 1000);
    final amount = _customWeightUnit == 'g'
        ? formatWeightNumber(grams.toDouble())
        : formatWeightNumber(grams / 1000);
    final label = _customWeightUnit == 'g' ? '$amount جم' : '$amount كجم';
    _selectWeightKey(key, label: label);
    _customWeight.clear();
    _snack('✅ تمت إضافة الوزن: $label');
  }

  List<String> _orderedValues(Set<String> selected, List<String> standard) {
    final out = <String>[];
    for (final s in standard) {
      if (selected.contains(s)) out.add(s);
    }
    for (final s in selected) {
      if (!out.contains(s)) out.add(s);
    }
    return out;
  }

  List<String> _sortedNumeric(Iterable<String> values) {
    final list = values.toList();
    list.sort((a, b) {
      final na = double.tryParse(a);
      final nb = double.tryParse(b);
      if (na != null && nb != null) return na.compareTo(nb);
      return a.compareTo(b);
    });
    return list;
  }

  List<String> _ramChoices(String current) {
    final out = <String>[];
    final base = _rams.isNotEmpty
        ? _orderedValues(_rams, kRamValues)
        : kRamValues;
    for (final r in base) {
      if (!out.contains(r)) out.add(r);
    }
    for (final c in _storageRam.values) {
      final r = c.text.trim();
      if (r.isNotEmpty && !out.contains(r)) out.add(r);
    }
    final cur = current.trim();
    if (cur.isNotEmpty && !out.contains(cur)) out.add(cur);
    return out;
  }

  Future<void> _pickFlashEnd() async {
    final now = DateTime.now();
    final initial = DateTime.tryParse(
          _flashEndsAt.text.trim().replaceFirst(' ', 'T'),
        ) ??
        now.add(const Duration(days: 1));
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: now.subtract(const Duration(days: 1)),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (!mounted) return;
    final dt = DateTime(
      date.year,
      date.month,
      date.day,
      time?.hour ?? 23,
      time?.minute ?? 59,
    );
    setState(() => _flashEndsAt.text = _fmtDateInput(dt));
  }

  Future<void> _pickAttrDate(CatFieldDef f) async {
    final ctrl = _attrCtrls[f.key];
    if (ctrl == null) return;
    final now = DateTime.now();
    final minDate = DateTime(now.year - 5);
    final maxDate = DateTime(now.year + 15);
    var initial = DateTime.tryParse(ctrl.text.trim()) ?? now;
    if (initial.isBefore(minDate)) initial = now;
    if (initial.isAfter(maxDate)) initial = now;
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: minDate,
      lastDate: maxDate,
    );
    if (date == null || !mounted) return;
    String two(int n) => n.toString().padLeft(2, '0');
    setState(() {
      ctrl.text = '${date.year}-${two(date.month)}-${two(date.day)}';
    });
  }

  // ───────────────────────── حقول القسم (attributes) ─────────────────────────

  String _attrRaw(String key) => (_attrCtrls[key]?.text ?? '').trim();

  Map<String, String> _attributesRaw() {
    final out = <String, String>{};
    final existing = widget.existing;
    if (existing != null) {
      final saved = asMap(existing.data['attributes']);
      saved.forEach((k, v) {
        final t = asString(v).trim();
        if (t.isNotEmpty) out[k] = t;
      });
    }
    for (final f in _profile.allFields) {
      final v = _attrRaw(f.key);
      if (v.isEmpty) {
        out.remove(f.key);
      } else {
        out[f.key] = v;
      }
    }
    return out;
  }

  String _withUnit(String value, String unit) {
    final v = value.trim();
    final u = unit.trim();
    if (v.isEmpty || u.isEmpty) return v;
    if (v.endsWith(u)) return v;
    return '$v $u';
  }

  Map<String, String> _attributesDisplay(Map<String, String> raw) {
    final out = <String, String>{};
    for (final f in _profile.allFields) {
      final v = (raw[f.key] ?? '').trim();
      if (v.isEmpty) continue;
      if (f.key == 'netWeightUnit') continue;
      if (f.key == 'netWeight') {
        out[f.label] = _withUnit(v, (raw['netWeightUnit'] ?? '').trim());
        continue;
      }
      out[f.label] = _withUnit(v, f.unit);
    }
    return out;
  }

  num? _attrNumber(String key) {
    final raw = _attrRaw(key).replaceAll(',', '.');
    if (raw.isEmpty) return null;
    final n = double.tryParse(raw);
    if (n == null) return null;
    return _numOut(n);
  }

  // ───────────────────────── الحفظ ─────────────────────────

  num _numOut(double v) => v == v.roundToDouble() ? v.round() : v;

  double _round2(double v) => (v * 100).round() / 100;

  Future<void> _save() async {
    if (_busy) return;
    final name = _name.text.trim();
    if (name.isEmpty) {
      _snack('⚠️ الاسم مطلوب', error: true);
      return;
    }
    if (_writeCategory.trim().isEmpty) {
      _snack('⚠️ لم يتم تعيين قسم لحسابك — تواصل مع الإدارة', error: true);
      return;
    }
    if (_supplierKey.isEmpty || _selectedSupplier() == null) {
      _snack('⚠️ المورد مطلوب', error: true);
      return;
    }
    final price = double.tryParse(_price.text.trim().replaceAll(',', ''));
    if (price == null || price < 0) {
      _snack('⚠️ السعر مطلوب', error: true);
      return;
    }
    final stock = double.tryParse(_stock.text.trim().replaceAll(',', ''));
    if (stock == null || stock < 0) {
      _snack('⚠️ المخزون مطلوب', error: true);
      return;
    }
    if (_images.isEmpty) {
      _snack('⚠️ ارفع صورة واحدة على الأقل', error: true);
      return;
    }
    if (_images.any((i) => i.uploading)) {
      _snack('⏳ انتظر انتهاء رفع الصور ثم احفظ', error: true);
      return;
    }
    final ready = _readyImages();
    if (ready.isEmpty) {
      _snack('⚠️ ارفع صورة واحدة على الأقل', error: true);
      return;
    }
    if (_profile.showRamStorage && !_ramDisabled && _storages.isNotEmpty) {
      final missing = _sortedNumeric(_storages)
          .where((s) => (_storageRam[s]?.text ?? '').trim().isEmpty)
          .toList();
      if (missing.isNotEmpty) {
        _snack(
          '⚠️ اختر الرام المدمج لكل سعة تخزين: ${missing.join('، ')}',
          error: true,
        );
        return;
      }
    }

    Timestamp? flashEnd;
    if (_flashEnabled) {
      if (moreNum(_flashPrice.text) <= 0) {
        _snack('❌ أدخل سعر العرض السريع أكبر من صفر', error: true);
        return;
      }
      final raw = _flashEndsAt.text.trim();
      if (raw.isNotEmpty) {
        final dt = DateTime.tryParse(
          raw.replaceAll('/', '-').replaceFirst(' ', 'T'),
        );
        if (dt == null) {
          _snack(
            '❌ صيغة وقت الانتهاء غير صحيحة (مثال: 2026-12-31 23:59)',
            error: true,
          );
          return;
        }
        flashEnd = Timestamp.fromDate(dt);
      }
    }

    final data = _buildProductData(
      price: price,
      stock: stock,
      readyImages: ready,
      flashEnd: flashEnd,
    );
    setState(() => _busy = true);
    final controller = CatScope.read(context);
    final err = await controller.saveProduct(
      id: widget.existing?.id,
      data: data,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (err != null) {
      _snack('❌ $err', error: true);
      return;
    }
    _snack(widget.existing == null ? '✅ تمت إضافة المنتج' : '✅ تم حفظ التعديلات');
    if (widget.onSaved != null) {
      widget.onSaved!();
    } else {
      Navigator.of(context).pop();
    }
  }

  Map<String, dynamic> _buildProductData({
    required double price,
    required double stock,
    required List<_FormImage> readyImages,
    Timestamp? flashEnd,
  }) {
    final profile = _profile;
    final attributes = _attributesRaw();
    final rates = widget.rates;
    final currency = _normalizeCurrency(_currency);
    final priceYer = currency == 'SAR'
        ? price * rates.sar
        : (currency == 'USD' ? price * rates.usd : price);
    final oldRaw = moreNum(_oldPrice.text);
    final oldYer = oldRaw <= 0
        ? 0.0
        : (currency == 'SAR'
            ? oldRaw * rates.sar
            : (currency == 'USD' ? oldRaw * rates.usd : oldRaw));
    final priceSar = rates.sar > 0 ? priceYer / rates.sar : 0.0;
    final priceUsd = rates.usd > 0 ? priceYer / rates.usd : 0.0;
    final wholesale = moreNum(_wholesale.text);
    final cost = moreNum(_cost.text);
    final minOrder =
        moreNum(_minOrder.text) < 1 ? 1 : moreNum(_minOrder.text).round();
    final threshold =
        moreNum(_threshold.text) < 0 ? 5 : moreNum(_threshold.text).round();
    var weight = moreNum(_weight.text);
    if (profile.category == 'supermarket') {
      final nw =
          double.tryParse((attributes['netWeight'] ?? '').replaceAll(',', '.'));
      final nwu = (attributes['netWeightUnit'] ?? '').trim();
      if (nw != null && nw > 0) {
        if (nwu == 'جرام') {
          weight = nw / 1000;
        } else if (nwu == 'كجم') {
          weight = nw;
        }
      }
    }
    final boxes = moreNum(_boxes.text) < 1 ? 1 : moreNum(_boxes.text).round();
    final sup = _selectedSupplier();
    final supId = sup == null ? null : _supplierIdOf(sup);
    final uid = CatScope.read(context).me?.uid ?? '';

    final images = readyImages
        .map((e) => e.url.trim())
        .where((e) => e.isNotEmpty)
        .toList(growable: false);

    final imageColors = <Map<String, dynamic>>[];
    for (final img in readyImages) {
      final c = img.color;
      if (c == null || !img.hasUrl) continue;
      final colorName = c.name.trim();
      imageColors.add(<String, dynamic>{
        'url': img.url.trim(),
        'color': <String, dynamic>{
          'name': colorName.isEmpty ? null : colorName,
          'hex': c.hex,
        },
      });
    }

    final colors = <Map<String, dynamic>>[];
    for (final link in imageColors) {
      final color = link['color'];
      if (color is! Map) continue;
      final hex = asString(color['hex']).trim();
      if (hex.isEmpty) continue;
      final rawName = asString(color['name']).trim();
      final name = rawName.isEmpty ? hex : rawName;
      if (colors.any((e) => e['hex'] == hex && e['name'] == name)) continue;
      colors.add(<String, dynamic>{'name': name, 'hex': hex});
    }
    final colorsOut = colors.isNotEmpty
        ? colors
        : _legacyColors
            .map((e) => <String, dynamic>{'name': e['name'], 'hex': e['hex']})
            .toList(growable: false);

    final specs = <String, dynamic>{};
    for (final row in _specs) {
      final k = row.key.text.trim();
      final v = row.value.text.trim();
      if (k.isNotEmpty && v.isNotEmpty) specs[k] = v;
    }
    // نعكس حقول القسم المخصصة داخل specs لتظهر في الموقع الحالي (المواصفات)
    final attributesDisplay = _attributesDisplay(attributes);
    attributesDisplay.forEach((k, v) {
      specs[k] = v;
    });

    final features = _features.text
        .split(RegExp(r'[\n;•]+'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList(growable: false);

    final addons = <Map<String, dynamic>>[];
    for (final a in _addons) {
      final n = a.name.text.trim();
      if (n.isEmpty) continue;
      addons.add(<String, dynamic>{
        'name': n,
        'price': moreNum(a.price.text),
        'stock': moreNum(a.stock.text).round(),
      });
    }

    final ramList = <String>[];
    if (!_ramDisabled) {
      for (final r in _orderedValues(_rams, kRamValues)) {
        if (!ramList.contains(r)) ramList.add(r);
      }
      for (final s in _sortedNumeric(_storages)) {
        final r = (_storageRam[s]?.text ?? '').trim();
        if (r.isNotEmpty && !ramList.contains(r)) ramList.add(r);
      }
    }
    final ramOptions = <Map<String, dynamic>>[];
    for (final r in ramList) {
      ramOptions.add(<String, dynamic>{
        'value': r,
        'price': moreNum(_ramPrices[r]?.text),
      });
    }

    final storageOptions = <Map<String, dynamic>>[];
    for (final s in _sortedNumeric(_storages)) {
      storageOptions.add(<String, dynamic>{
        'value': s,
        'price': moreNum(_storagePrices[s]?.text),
        'ram': _ramDisabled ? '' : (_storageRam[s]?.text ?? '').trim(),
      });
    }

    final weightOptions = <Map<String, dynamic>>[];
    for (final w in _sortedNumeric(_weights)) {
      final kgNum = double.tryParse(w);
      final grams = kgNum != null
          ? (kgNum * 1000).round()
          : weightGramsForKey(w);
      weightOptions.add(<String, dynamic>{
        'kg': kgNum != null && kgNum == kgNum.roundToDouble()
            ? kgNum.toInt()
            : (kgNum ?? w),
        if (grams != null) 'grams': grams,
        if (grams != null) 'unit': grams < 1000 ? 'g' : 'kg',
        'label': _weightLabel(w),
        'price': moreNum(_weightPrices[w]?.text),
        'image': (_weightImages[w] ?? '').trim(),
      });
    }

    final data = <String, dynamic>{
      'name': _name.text.trim(),
      'brand': _brand.trim(),
      'sku': _sku.text.trim(),
      'supplier': supId,
      'supplierId': supId,
      'supplierName': sup == null ? null : asString(sup['name']).trim(),
      'supplierPhone': sup == null ? null : asString(sup['phone']).trim(),
      'supplierCategory':
          sup == null ? null : asString(sup['category'] ?? sup['cat']).trim(),
      'subcat': _subcatKey.trim().isEmpty ? null : _subcatKey.trim(),
      'subcats':
          _subcatKey.trim().isEmpty ? <String>[] : <String>[_subcatKey.trim()],
      'desc': _desc.text.trim(),
      'description': _desc.text.trim(),
      'features': features,
      'specs': specs,
      'attributes': attributes,
      'currency': currency,
      'price': price,
      'priceYER': priceYer.round(),
      'priceSAR': _round2(priceSar),
      'priceUSD': _round2(priceUsd),
      'oldPrice': oldRaw > 0 ? oldRaw : null,
      'oldPriceYER': oldYer > 0 ? oldYer.round() : null,
      'wholesale': wholesale > 0 ? wholesale : null,
      'cost': cost > 0 ? cost : null,
      'costPrice': cost > 0 ? cost : null,
      'stock': _numOut(stock),
      'minOrder': minOrder,
      'threshold': threshold,
      'lowStockThreshold': threshold,
      'weight': weight > 0 ? weight : null,
      'sizes': _orderedValues(_sizes, kClothingSizes),
      'shoeSizes': _orderedValues(_shoeSizes, kShoeSizeOptions),
      'kidSizes': _orderedValues(_kidSizes, kKidSizeOptions),
      'ramOptions': ramOptions,
      'storageOptions': storageOptions,
      'ramDisabled': _ramDisabled,
      'weightOptions': weightOptions,
      'boxes': boxes,
      'saleType': _saleType,
      'colors': colorsOut,
      'imageColors': imageColors,
      'addons': addons,
      'images': images,
      'img': images.isEmpty ? null : images.first,
      'featured': _featured,
      'freeShip': _freeShip,
      'codEnabled': _codEnabled,
      'flashEnabled': _flashEnabled,
      'flashPrice':
          _flashEnabled && moreNum(_flashPrice.text) > 0
              ? moreNum(_flashPrice.text)
              : null,
      'flashStock': _flashEnabled &&
              _flashStock.text.trim().isNotEmpty &&
              moreNum(_flashStock.text) > 0
          ? moreNum(_flashStock.text).round()
          : null,
      'flashEndsAt': _flashEnabled ? flashEnd : null,
      'active': _active,
      'isActive': _active,
      'category': _writeCategory,
      'categories': <String>[_writeCategory],
      'updatedAt': FieldValue.serverTimestamp(),
      'updatedBy': uid,
    };

    if (profile.category == 'supermarket') {
      final unit = (attributes['unit'] ?? '').trim();
      final netValue = _attrNumber('netWeight');
      final netUnit = (attributes['netWeightUnit'] ?? '').trim();
      num? netGrams;
      if (netValue != null && netValue > 0) {
        if (netUnit == 'جرام') {
          netGrams = _numOut(netValue.toDouble());
        } else if (netUnit == 'كجم') {
          netGrams = _numOut(netValue.toDouble() * 1000);
        }
      }
      String weightUnit = '';
      if (netUnit == 'جرام') {
        weightUnit = 'g';
      } else if (netUnit == 'كجم') {
        weightUnit = 'kg';
      } else if (netUnit == 'مل') {
        weightUnit = 'ml';
      } else if (netUnit == 'لتر') {
        weightUnit = 'l';
      }
      data['unit'] = unit.isEmpty ? null : unit;
      data['netWeight'] = netValue;
      data['netWeightUnit'] = netUnit.isEmpty ? null : netUnit;
      data['netWeightGrams'] = netGrams;
      data['weightUnit'] = weightUnit.isEmpty ? null : weightUnit;
      data['expiryDate'] =
          (attributes['expiryDate'] ?? '').trim().isEmpty
              ? null
              : attributes['expiryDate']!.trim();
      data['packageType'] =
          (attributes['packageType'] ?? '').trim().isEmpty
              ? null
              : attributes['packageType']!.trim();
      data['storageMethod'] =
          (attributes['storageMethod'] ?? '').trim().isEmpty
              ? null
              : attributes['storageMethod']!.trim();
      data['countryOfOrigin'] =
          (attributes['countryOfOrigin'] ?? '').trim().isEmpty
              ? null
              : attributes['countryOfOrigin']!.trim();
    } else {
      for (final k in const <String>['expiryDate', 'countryOfOrigin']) {
        final v = (attributes[k] ?? '').trim();
        if (v.isNotEmpty) {
          data[k] = v;
        } else if (widget.existing != null) {
          data[k] = null;
        }
      }
    }

    final existing = widget.existing;
    if (existing == null) {
      data['status'] = 'live';
      data['createdAt'] = FieldValue.serverTimestamp();
      data['createdBy'] = uid;
    } else {
      final prev = existing.data;
      for (final k in const <String>['available', 'soldOut', 'sizeStock']) {
        if (prev.containsKey(k)) data[k] = prev[k];
      }
    }
    return data;
  }

  Map<String, dynamic> _previewData() {
    final data = _buildProductData(
      price: moreNum(_price.text),
      stock: moreNum(_stock.text),
      readyImages: _readyImages(),
    );
    if (_flashEnabled) {
      final raw = _flashEndsAt.text.trim();
      if (raw.isNotEmpty) {
        final dt = DateTime.tryParse(
          raw.replaceAll('/', '-').replaceFirst(' ', 'T'),
        );
        if (dt != null) data['flashEndsAt'] = Timestamp.fromDate(dt);
      }
    }
    for (final k in const <String>[
      'updatedAt',
      'updatedBy',
      'createdAt',
      'createdBy',
    ]) {
      data.remove(k);
    }
    return data;
  }

  Map<String, Uint8List> _localBytesByUrl() {
    final out = <String, Uint8List>{};
    for (final img in _images) {
      final bytes = img.bytes;
      if (img.hasUrl && bytes != null && bytes.isNotEmpty) {
        out[img.url.trim()] = bytes;
      }
    }
    return out;
  }

  void _showPreview() {
    showProductPreviewDialog(
      context,
      data: _previewData(),
      rates: widget.rates,
      localBytes: _localBytesByUrl(),
      categoryLabel: catDisplayName(_writeCategory, widget.categoryNames),
      subcatLabel: _subcatName(),
    );
  }

  // ───────────────────────── عناصر الواجهة المشتركة ─────────────────────────

  Widget _section(
    GlobalKey key,
    String title, {
    String? note,
    Widget? trailing,
    required List<Widget> children,
  }) {
    return Container(
      key: key,
      margin: const EdgeInsets.only(bottom: 14),
      child: ChzCard(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionTitle(title, trailing: trailing),
            if (note != null) ...[
              const SizedBox(height: 6),
              Text(
                note,
                style: const TextStyle(
                  fontFamily: 'Tajawal',
                  fontSize: 11,
                  height: 1.5,
                  color: Color(0xFF9C8FC0),
                ),
              ),
            ],
            const SizedBox(height: 12),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _label(String text, {bool required = false}) {
    return Row(
      children: [
        Flexible(
          child: Text(
            text,
            style: const TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: ChzColors.violetSoft,
            ),
          ),
        ),
        if (required)
          const Text(
            ' *',
            style: TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 12,
              fontWeight: FontWeight.w900,
              color: ChzColors.pink,
            ),
          ),
      ],
    );
  }

  Widget _field({
    required String label,
    required TextEditingController controller,
    String? hint,
    String? note,
    bool required = false,
    int maxLines = 1,
    TextInputType? keyboardType,
    TextDirection? textDirection,
    List<TextInputFormatter>? formatters,
    ValueChanged<String>? onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _label(label, required: required),
        const SizedBox(height: 5),
        TextField(
          controller: controller,
          maxLines: maxLines,
          keyboardType: keyboardType,
          textDirection: textDirection,
          inputFormatters: formatters,
          onChanged: onChanged,
          style: chzInputStyle,
          decoration: chzInput(hint: hint),
        ),
        if (note != null) ...[
          const SizedBox(height: 4),
          Text(
            note,
            style: const TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 10,
              height: 1.45,
              color: Color(0xFF8B7BAA),
            ),
          ),
        ],
      ],
    );
  }

  Widget _dropdown<T>({
    required String label,
    required T? value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
    String? hint,
    bool required = false,
    String? note,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _label(label, required: required),
        const SizedBox(height: 5),
        MoreDropdown<T>(
          value: value,
          items: items,
          onChanged: onChanged,
          hint: hint,
        ),
        if (note != null) ...[
          const SizedBox(height: 4),
          Text(
            note,
            style: const TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 10,
              height: 1.45,
              color: Color(0xFF8B7BAA),
            ),
          ),
        ],
      ],
    );
  }

  Widget _row2(Widget a, Widget b) {
    return LayoutBuilder(
      builder: (context, c) {
        if (c.maxWidth < 480) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [a, const SizedBox(height: 10), b],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: a),
            const SizedBox(width: 10),
            Expanded(child: b),
          ],
        );
      },
    );
  }

  Widget _gap([double h = 10]) => SizedBox(height: h);

  Widget _switchRow(
    String label,
    String note,
    bool value,
    ValueChanged<bool> onChanged,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0x330D0A24),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: ChzColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  note,
                  style: const TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 9.5,
                    height: 1.35,
                    color: Color(0xFF9C8FC0),
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            activeColor: ChzColors.pink,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  Widget _chips(
    List<String> values,
    Set<String> selected,
    ValueChanged<String> onTap, {
    double spacing = 6,
  }) {
    final all = <String>[...values];
    for (final s in selected) {
      if (!all.contains(s)) all.add(s);
    }
    return Wrap(
      spacing: spacing,
      runSpacing: spacing,
      children: [
        for (final v in all)
          MoreSelectChip(
            label: v,
            selected: selected.contains(v),
            onTap: () => onTap(v),
          ),
      ],
    );
  }

  Widget _miniBtn(
    IconData icon,
    VoidCallback onTap, {
    Color color = Colors.white,
    String? tip,
  }) {
    return Tooltip(
      message: tip ?? '',
      child: Material(
        color: Colors.black.withValues(alpha: 0.55),
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Icon(icon, size: 14, color: color),
          ),
        ),
      ),
    );
  }

  // ───────────────────────── بناء النموذج ─────────────────────────

  @override
  Widget build(BuildContext context) {
    final profile = _profile;
    final price = moreNum(_price.text);
    final cost = moreNum(_cost.text);
    final profit = price - cost;
    final margin = price > 0 ? (profit / price) * 100 : 0.0;
    final currency = _normalizeCurrency(_currency);
    final rates = widget.rates;
    final priceYer = currency == 'SAR'
        ? price * rates.sar
        : (currency == 'USD' ? price * rates.usd : price);
    final symbol = currency == 'SAR'
        ? 'ر.س'
        : (currency == 'USD' ? r'$' : 'ر.ي');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _jumpChips(),
        _imagesSection(),
        _basicSection(),
        if (profile.hasFields) _categoryFieldsSection(),
        _pricingSection(
          price: price,
          profit: profit,
          margin: margin,
          priceYer: priceYer,
          symbol: symbol,
        ),
        _stockSection(),
        if (profile.hasSizes) _sizesSection(),
        if (profile.showPackaging) _packagingSection(),
        if (profile.showRamStorage) _variantsSection(),
        if (profile.showWeightOptions) _weightsSection(),
        if (profile.showColors) _colorsSection(),
        _optionsSection(),
        if (profile.showAddons) _addonsSection(),
        _actionsSection(),
      ],
    );
  }

  Widget _jumpChips() {
    final profile = _profile;
    final entries = <(String, GlobalKey)>[
      ('📷 الصور', _imagesKey),
      ('📝 الأساسية', _basicKey),
      if (profile.hasFields) ('📋 خصائص القسم', _categoryKey),
      ('💰 التسعير', _pricingKey),
      ('📦 المخزون', _stockKey),
      if (profile.hasSizes) ('📏 المقاسات', _sizesKey),
      if (profile.showPackaging) ('📦 التعبئة', _packagingKey),
      if (profile.showRamStorage) ('⚙️ الرام والتخزين', _variantsKey),
      if (profile.showWeightOptions) ('⚖️ الأوزان', _weightsKey),
      if (profile.showColors) ('🎨 الألوان', _colorsKey),
      ('⭐ العرض', _optionsKey),
      if (profile.showAddons) ('➕ الإضافات', _addonsKey),
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final e in entries)
            MoreActionButton(
              label: e.$1,
              fontSize: 10.5,
              onTap: () => _jumpTo(e.$2),
            ),
        ],
      ),
    );
  }

  // ───────────────────────── 1) الصور ─────────────────────────

  Widget _imagesSection() {
    final readyCount = _readyImages().length;
    return _section(
      _imagesKey,
      'صور المنتج',
      note:
          'أول صورة هي الصورة الرئيسية. الحد الأقصى 10 صور — تُضغط وتُرفع تلقائياً.',
      trailing: Text(
        '$readyCount/10',
        style: const TextStyle(
          fontFamily: 'Tajawal',
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: ChzColors.violet,
        ),
      ),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            GradientButton(
              label: 'إضافة صور',
              icon: Icons.add_photo_alternate_rounded,
              busy: _busy,
              onPressed: _busy ? null : _pickImages,
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              fontSize: 12,
            ),
            MoreActionButton(
              label: 'إضافة برابط',
              icon: Icons.link_rounded,
              onTap: _busy ? null : _addImageByUrl,
            ),
            MoreActionButton(
              label: _aiBusy ? 'جارٍ التوليد...' : 'توليد بالذكاء الاصطناعي',
              icon: Icons.auto_awesome_rounded,
              busy: _aiBusy,
              color: ChzColors.pink,
              background: const Color(0x33EC4899),
              borderColor: const Color(0x66EC4899),
              onTap: _aiBusy ? null : () => _runAi(force: true),
            ),
          ],
        ),
        if (_images.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < _images.length; i++) _imageTile(i),
            ],
          ),
        ],
        if (_images.isEmpty)
          Container(
            margin: const EdgeInsets.only(top: 10),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
            decoration: BoxDecoration(
              color: const Color(0x2A0D0A24),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: ChzColors.border),
            ),
            child: const Column(
              children: [
                Icon(Icons.image_outlined, color: ChzColors.violet, size: 30),
                SizedBox(height: 6),
                Text(
                  'لم تُضف صور بعد — ارفع صورة ليبدأ التوليد الذكي',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: ChzColors.violet,
                  ),
                ),
              ],
            ),
          ),
        _gap(),
        _aiStatusBox(),
      ],
    );
  }

  Widget _aiStatusBox() {
    final color = _aiStatusError
        ? ChzColors.redLight
        : (_aiStatusWarn ? ChzColors.amberLight : ChzColors.greenLight);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.32)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_aiBusy)
            const SizedBox(
              width: 13,
              height: 13,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: ChzColors.pink,
              ),
            )
          else
            Icon(
              _aiStatusError
                  ? Icons.error_outline_rounded
                  : (_aiStatusWarn
                      ? Icons.info_outline_rounded
                      : Icons.auto_awesome_rounded),
              size: 14,
              color: color,
            ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              _aiStatus,
              style: TextStyle(
                fontFamily: 'Tajawal',
                fontSize: 10.5,
                height: 1.5,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _imageTile(int index) {
    final img = _images[index];
    final hasBytes = img.bytes != null && img.bytes!.isNotEmpty;
    Widget preview;
    if (hasBytes) {
      preview = Image.memory(
        img.bytes!,
        fit: BoxFit.cover,
        gaplessPlayback: true,
      );
    } else if (img.hasUrl) {
      preview = ChzImage(url: img.url, fit: BoxFit.cover, radius: 0);
    } else {
      preview = const ColoredBox(
        color: Color(0x33231A44),
        child: Icon(Icons.image_outlined, color: ChzColors.violet, size: 26),
      );
    }
    final color = img.color;
    return SizedBox(
      width: 142,
      child: Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: AspectRatio(
              aspectRatio: 1,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  preview,
                  if (index == 0)
                    Positioned(
                      top: 4,
                      right: 4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          gradient: ChzColors.brandGradient,
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: const Text(
                          'رئيسية',
                          style: TextStyle(
                            fontFamily: 'Tajawal',
                            fontSize: 8.5,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  if (color != null)
                    Positioned(
                      top: 5,
                      left: 5,
                      child: Tooltip(
                        message: color.name.trim().isEmpty
                            ? color.hex
                            : color.name,
                        child: Container(
                          width: 17,
                          height: 17,
                          decoration: BoxDecoration(
                            color: colorFromHex(color.hex),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 1.6),
                          ),
                        ),
                      ),
                    ),
                  if (img.uploading)
                    Container(
                      color: Colors.black.withValues(alpha: 0.55),
                      child: const Center(
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  if (!img.uploading && img.error != null)
                    Container(
                      color: Colors.black.withValues(alpha: 0.62),
                      padding: const EdgeInsets.all(5),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.cloud_off_rounded,
                            color: ChzColors.redLight,
                            size: 20,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            img.error!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontFamily: 'Tajawal',
                              fontSize: 8,
                              height: 1.25,
                              color: ChzColors.redLight,
                            ),
                          ),
                          const SizedBox(height: 4),
                          MoreActionButton(
                            label: 'إعادة',
                            fontSize: 9,
                            onTap: () => _processImage(img),
                          ),
                        ],
                      ),
                    ),
                  Positioned(
                    left: 4,
                    right: 4,
                    bottom: 4,
                    child: Row(
                      children: [
                        if (index > 0) ...[
                          _miniBtn(
                            Icons.star_rounded,
                            () => _setMainImage(index),
                            tip: 'اجعلها رئيسية',
                            color: ChzColors.amberLight,
                          ),
                          const SizedBox(width: 3),
                        ],
                        if (index > 1)
                          _miniBtn(
                            Icons.keyboard_double_arrow_right_rounded,
                            () => _moveImage(index, -1),
                            tip: 'تقديم',
                          ),
                        if (index > 1) const SizedBox(width: 3),
                        if (index < _images.length - 1)
                          _miniBtn(
                            Icons.keyboard_double_arrow_left_rounded,
                            () => _moveImage(index, 1),
                            tip: 'تأخير',
                          ),
                        const Spacer(),
                        if (_profile.showColors) ...[
                          _miniBtn(
                            Icons.palette_rounded,
                            () => _pickColorForImage(index),
                            tip: 'ربط بلون',
                            color: color == null
                                ? Colors.white
                                : colorFromHex(color.hex),
                          ),
                          const SizedBox(width: 3),
                        ],
                        _miniBtn(
                          Icons.close_rounded,
                          () => _removeImage(index),
                          tip: 'حذف',
                          color: ChzColors.redLight,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            img.uploading
                ? 'جارٍ الرفع...'
                : (img.error != null
                    ? 'فشل الرفع'
                    : (color == null
                        ? (index == 0 ? 'الصورة الرئيسية' : 'صورة ${index + 1}')
                        : (color.name.trim().isEmpty
                            ? color.hex
                            : color.name))),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              color: img.error != null
                  ? ChzColors.redLight
                  : const Color(0xFFB9AED6),
            ),
          ),
        ],
      ),
    );
  }

  // ───────────────────────── 2) المعلومات الأساسية ─────────────────────────

  Widget _basicSection() {
    final brands = <CatBrand>[..._brandOptions];
    final existingBrand = _brand.trim();
    if (existingBrand.isNotEmpty &&
        !brands.any((b) => b.en == existingBrand)) {
      brands.add(CatBrand(existingBrand, existingBrand));
    }
    final subs = <Map<String, String>>[..._subcats];
    if (_subcatKey.trim().isNotEmpty &&
        !subs.any((s) => s['key'] == _subcatKey)) {
      subs.add(<String, String>{'key': _subcatKey, 'name': _subcatKey});
    }

    return _section(
      _basicKey,
      'المعلومات الأساسية',
      trailing: _loadingConfigs
          ? const SizedBox(
              width: 13,
              height: 13,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: ChzColors.violet,
              ),
            )
          : null,
      children: [
        _field(
          label: 'اسم المنتج',
          required: true,
          controller: _name,
          hint: _profile.nameHint,
          onChanged: (_) => _detectIphone(),
        ),
        _gap(),
        _row2(
          _dropdown<String>(
            label: 'الماركة',
            value: brands.any((b) => b.en == _brand) ? _brand : null,
            hint: '— اختر الماركة —',
            items: [
              for (final b in brands)
                DropdownMenuItem<String>(
                  value: b.en,
                  child: Text(
                    b.ar == b.en ? b.en : '${b.ar} (${b.en})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (v) {
              setState(() => _brand = (v ?? '').trim());
              _detectIphone();
            },
          ),
          _field(
            label: 'رمز المنتج SKU',
            controller: _sku,
            hint: 'اختياري',
          ),
        ),
        _gap(),
        _row2(
          _dropdown<String>(
            label: 'القسم الفرعي',
            value: subs.any((s) => s['key'] == _subcatKey) &&
                    _subcatKey.isNotEmpty
                ? _subcatKey
                : null,
            hint: '— بدون قسم فرعي —',
            items: [
              for (final s in subs)
                DropdownMenuItem<String>(
                  value: s['key'] ?? '',
                  child: Text(
                    (s['name'] ?? '').trim().isEmpty
                        ? (s['key'] ?? '')
                        : s['name']!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (v) => setState(() => _subcatKey = (v ?? '').trim()),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _field(
                label: 'إضافة قسم فرعي جديد',
                controller: _newSubcat,
                hint: 'اسم القسم الفرعي',
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 6),
              MoreActionButton(
                label: 'إضافة واختيار',
                icon: Icons.add_rounded,
                expand: true,
                onTap: _newSubcat.text.trim().isEmpty ? null : _addSubcatInline,
              ),
            ],
          ),
        ),
        _gap(),
        _dropdown<String>(
          label: 'المورد',
          required: true,
          value: _supplierList.isEmpty ? null : _supplierKey,
          hint: _supplierList.isEmpty
              ? 'لا يوجد مورد لهذا القسم'
              : '— اختر المورد —',
          items: [
            for (var i = 0; i < _supplierList.length; i++)
              DropdownMenuItem<String>(
                value: 's$i',
                child: Text(
                  _supplierLabel(_supplierList[i]),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (v) => setState(() => _supplierKey = (v ?? '').trim()),
        ),
        _gap(),
        _field(
          label: 'الوصف',
          controller: _desc,
          hint: 'وصف تسويقي مختصر وجذاب للمنتج',
          maxLines: 4,
        ),
        _gap(),
        _field(
          label: 'المميزات (كل ميزة في سطر)',
          controller: _features,
          hint: _profile.featuresHint,
          maxLines: 5,
        ),
        _gap(),
        _specsEditor(),
      ],
    );
  }

  String _supplierLabel(Map<String, dynamic> s) {
    final name = asString(s['name']).trim();
    final phone = asString(s['phone']).trim();
    final cat = asString(s['category'] ?? s['cat']).trim();
    final label = name.isEmpty ? (phone.isEmpty ? 'مورد' : phone) : name;
    final extras = <String>[
      if (phone.isNotEmpty && name.isNotEmpty) phone,
      if (cat.isNotEmpty) catDisplayName(cat, widget.categoryNames),
    ];
    return extras.isEmpty ? label : '$label — ${extras.join(' · ')}';
  }

  Widget _specsEditor() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: _label('المواصفات')),
            MoreActionButton(
              label: 'إضافة مواصفة',
              icon: Icons.add_rounded,
              onTap: _addSpecRow,
            ),
          ],
        ),
        const SizedBox(height: 6),
        for (var i = 0; i < _specs.length; i++) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                flex: 4,
                child: TextField(
                  controller: _specs[i].key,
                  style: chzInputStyle,
                  decoration: chzInput(hint: 'الخاصية'),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                flex: 5,
                child: TextField(
                  controller: _specs[i].value,
                  style: chzInputStyle,
                  decoration: chzInput(hint: 'القيمة'),
                ),
              ),
              const SizedBox(width: 4),
              ChzIconButton(
                icon: Icons.close_rounded,
                size: 30,
                iconSize: 14,
                color: ChzColors.redLight,
                tooltip: 'حذف',
                onTap: () => _removeSpecRow(i),
              ),
            ],
          ),
          if (i != _specs.length - 1) const SizedBox(height: 6),
        ],
      ],
    );
  }

  // ───────────────────────── 2ب) خصائص القسم ─────────────────────────

  Widget _categoryFieldsSection() {
    final profile = _profile;
    final children = <Widget>[];
    for (var gi = 0; gi < profile.groups.length; gi++) {
      final group = profile.groups[gi];
      if (gi > 0) children.add(_gap(14));
      children.add(_label(group.title));
      if (group.note.trim().isNotEmpty) {
        children.add(const SizedBox(height: 4));
        children.add(
          Text(
            group.note,
            style: const TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 10,
              height: 1.5,
              color: Color(0xFF8B7BAA),
            ),
          ),
        );
      }
      children.add(const SizedBox(height: 8));
      final fields = group.fields;
      var i = 0;
      while (i < fields.length) {
        final f = fields[i];
        final next = i + 1 < fields.length ? fields[i + 1] : null;
        if (!f.isMultiline &&
            !f.isDate &&
            next != null &&
            !next.isMultiline &&
            !next.isDate) {
          children.add(_row2(_categoryField(f), _categoryField(next)));
          i += 2;
        } else {
          children.add(_categoryField(f));
          i += 1;
        }
        if (i < fields.length) children.add(_gap());
      }
    }
    return _section(
      _categoryKey,
      profile.title,
      note:
          'حقول خاصة بقسم ${catDisplayName(_writeCategory, widget.categoryNames)} فقط — تظهر تلقائياً ضمن مواصفات المنتج.',
      children: children,
    );
  }

  Widget _categoryField(CatFieldDef f) {
    final ctrl =
        _attrCtrls.putIfAbsent(f.key, () => TextEditingController());
    if (f.isChoice) {
      final current = ctrl.text.trim();
      final opts = <String>[...f.choices];
      if (current.isNotEmpty && !opts.contains(current)) opts.add(current);
      return _dropdown<String>(
        label: f.label,
        value: current.isEmpty ? null : current,
        hint: '— اختر —',
        note: f.note.isEmpty ? null : f.note,
        items: [
          for (final o in opts)
            DropdownMenuItem<String>(
              value: o,
              child: Text(o, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (v) => setState(() => ctrl.text = (v ?? '').trim()),
      );
    }
    if (f.isDate) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: _field(
              label: f.label,
              controller: ctrl,
              hint: f.hint.isEmpty ? 'YYYY-MM-DD' : f.hint,
              note: f.note.isEmpty ? null : f.note,
              textDirection: TextDirection.ltr,
            ),
          ),
          const SizedBox(width: 6),
          MoreActionButton(
            label: 'اختيار',
            icon: Icons.event_rounded,
            onTap: () => _pickAttrDate(f),
          ),
        ],
      );
    }
    if (f.isMultiline) {
      return _field(
        label: f.label,
        controller: ctrl,
        hint: f.hint,
        note: f.note.isEmpty ? null : f.note,
        maxLines: 3,
      );
    }
    final numeric = f.isNumber;
    return _field(
      label: f.label,
      controller: ctrl,
      hint: f.hint.isEmpty && f.unit.isNotEmpty ? '(${f.unit})' : f.hint,
      note: f.note.isEmpty ? null : f.note,
      keyboardType:
          numeric ? const TextInputType.numberWithOptions(decimal: true) : null,
      formatters: numeric
          ? [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))]
          : null,
    );
  }

  // ───────────────────────── 3) التسعير ─────────────────────────

  Widget _pricingSection({
    required double price,
    required double profit,
    required double margin,
    required double priceYer,
    required String symbol,
  }) {
    final rates = widget.rates;
    final cost = moreNum(_cost.text);
    final hasCost = _cost.text.trim().isNotEmpty && cost > 0;
    final sar = rates.sar > 0 ? priceYer / rates.sar : 0.0;
    final usd = rates.usd > 0 ? priceYer / rates.usd : 0.0;
    final profitColor = profit < 0 ? ChzColors.redLight : ChzColors.greenLight;
    return _section(
      _pricingKey,
      'التسعير',
      note: 'تُحسب الأسعار بالريال اليمني تلقائياً حسب عملة الإدخال.',
      children: [
        _row2(
          _dropdown<String>(
            label: 'العملة',
            value: _currency,
            items: const [
              DropdownMenuItem<String>(value: 'YER', child: Text('ريال يمني (ر.ي)')),
              DropdownMenuItem<String>(value: 'SAR', child: Text('ريال سعودي (ر.س)')),
              DropdownMenuItem<String>(value: 'USD', child: Text('دولار أمريكي (\$)')),
            ],
            onChanged: (v) => setState(() => _currency = _normalizeCurrency(v ?? 'YER')),
          ),
          _field(
            label: 'السعر',
            required: true,
            controller: _price,
            hint: '0',
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            formatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
            ],
          ),
        ),
        _gap(),
        _row2(
          _field(
            label: 'السعر قبل الخصم',
            controller: _oldPrice,
            hint: 'اختياري',
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            formatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
            ],
          ),
          _field(
            label: 'سعر الجملة',
            controller: _wholesale,
            hint: 'اختياري',
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            formatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
            ],
          ),
        ),
        _gap(),
        _row2(
          _field(
            label: 'سعر التكلفة',
            controller: _cost,
            hint: 'اختياري — لحساب الربح',
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            formatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _label('الربح المتوقع'),
              const SizedBox(height: 5),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                decoration: BoxDecoration(
                  color: const Color(0x330D0A24),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: profitColor.withValues(alpha: 0.4)),
                ),
                child: Text(
                  price <= 0 || !hasCost
                      ? 'أدخل السعر والتكلفة'
                      : '${moreFmtNum(profit)} $symbol (${margin.toStringAsFixed(1)}%)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w900,
                    color: price <= 0 || !hasCost
                        ? ChzColors.violet
                        : profitColor,
                  ),
                ),
              ),
            ],
          ),
        ),
        _gap(),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0x2A0D0A24),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: ChzColors.border),
          ),
          child: Text(
            priceYer <= 0
                ? 'أدخل السعر لعرض التحويلات'
                : '≈ ${formatInt(priceYer)} ر.ي  ·  ${sar.toStringAsFixed(2)} ر.س  ·  ${usd.toStringAsFixed(2)} \$',
            style: const TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 10.5,
              height: 1.5,
              fontWeight: FontWeight.w700,
              color: ChzColors.violetSoft,
            ),
          ),
        ),
      ],
    );
  }

  // ───────────────────────── 4) المخزون ─────────────────────────

  Widget _stockSection() {
    final thresholdField = _field(
      label: 'حد التنبيه للمخزون',
      controller: _threshold,
      hint: '5',
      keyboardType: TextInputType.number,
      formatters: [FilteringTextInputFormatter.digitsOnly],
      note: 'يظهر تنبيه عند وصول المخزون لهذا الحد.',
    );
    final weightField = _field(
      label: 'الوزن (كجم)',
      controller: _weight,
      hint: 'اختياري',
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      formatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
      ],
    );
    return _section(
      _stockKey,
      'المخزون',
      children: [
        _row2(
          _field(
            label: 'الكمية المتاحة',
            required: true,
            controller: _stock,
            hint: '0',
            keyboardType: TextInputType.number,
            formatters: [FilteringTextInputFormatter.digitsOnly],
          ),
          _field(
            label: 'أقل كمية للطلب',
            controller: _minOrder,
            hint: '1',
            keyboardType: TextInputType.number,
            formatters: [FilteringTextInputFormatter.digitsOnly],
          ),
        ),
        _gap(),
        if (_profile.showBaseWeight)
          _row2(thresholdField, weightField)
        else
          thresholdField,
      ],
    );
  }

  // ───────────────────────── 5) المقاسات ─────────────────────────

  Widget _sizesSection() {
    final profile = _profile;
    final children = <Widget>[];
    if (profile.showSizes) {
      children.add(_label('مقاسات الملابس (XS - XXL)'));
      children.add(const SizedBox(height: 6));
      children.add(_chips(kClothingSizes, _sizes, (v) => _toggleIn(_sizes, v)));
    }
    if (profile.showKidSizes) {
      if (children.isNotEmpty) children.add(_gap(12));
      children.add(_label('مقاسات الأطفال'));
      children.add(const SizedBox(height: 6));
      children.add(
        _chips(kKidSizeOptions, _kidSizes, (v) => _toggleIn(_kidSizes, v)),
      );
    }
    if (profile.showShoeSizes) {
      if (children.isNotEmpty) children.add(_gap(12));
      children.add(_label('مقاسات الأحذية'));
      children.add(const SizedBox(height: 6));
      children.add(
        _chips(kShoeSizeOptions, _shoeSizes, (v) => _toggleIn(_shoeSizes, v)),
      );
    }
    return _section(
      _sizesKey,
      'المقاسات',
      note:
          'اختر المقاسات المتوفرة — تظهر للعميل كخيارات. المقاسات المخصصة المحفوظة سابقاً تظهر أيضاً.',
      children: children,
    );
  }

  // ───────────────────────── التعبئة والبيع ─────────────────────────

  Widget _packagingSection() {
    return _section(
      _packagingKey,
      'التعبئة والبيع',
      note: 'عدد القطع في الكرتون وطريقة البيع للجملة أو القطعة.',
      children: [
        _row2(
          _field(
            label: 'عدد القطع في الكرتون',
            controller: _boxes,
            hint: '1',
            keyboardType: TextInputType.number,
            formatters: [FilteringTextInputFormatter.digitsOnly],
          ),
          _dropdown<String>(
            label: 'طريقة البيع',
            value: _saleType,
            items: const [
              DropdownMenuItem<String>(
                value: 'box_only',
                child: Text('كرتون فقط'),
              ),
              DropdownMenuItem<String>(
                value: 'box_and_piece',
                child: Text('كرتون أو قطعة'),
              ),
            ],
            onChanged: (v) => setState(
              () => _saleType =
                  v == 'box_and_piece' ? 'box_and_piece' : 'box_only',
            ),
          ),
        ),
      ],
    );
  }

  // ───────────────────────── 6) الرام والتخزين ─────────────────────────

  Widget _variantsSection() {
    return _section(
      _variantsKey,
      'الرام والتخزين',
      note:
          'لمنتجات الأجهزة: اختر الرام والسعات، وحدد فرق السعر لكل خيار. آيفون يُعطّل الرام تلقائياً.',
      children: [
        _switchRow(
          'منتج آيفون (بدون رام منفصل)',
          'يُكتشف تلقائياً من الاسم أو الماركة، ويمكنك تغييره يدوياً.',
          _ramDisabled,
          (v) => setState(() => _ramDisabled = v),
        ),
        if (!_ramDisabled) ...[
          _label('الرام'),
          const SizedBox(height: 6),
          _chips(kRamValues, _rams, _toggleRam),
          if (_rams.isNotEmpty) ...[
            const SizedBox(height: 8),
            for (final r in _orderedValues(_rams, kRamValues))
              _priceEditorRow(
                r,
                _ramPrices.putIfAbsent(r, () => TextEditingController()),
                label: 'فرق السعر (ر.ي)',
              ),
          ],
          _gap(12),
        ],
        _label('سعة التخزين'),
        const SizedBox(height: 6),
        _chips(kStorageValues, _storages, _toggleStorage),
        if (_storages.isNotEmpty) ...[
          const SizedBox(height: 8),
          for (final s in _sortedNumeric(_storages)) _storageEditorRow(s),
        ],
      ],
    );
  }

  Widget _priceEditorRow(
    String title,
    TextEditingController controller, {
    String label = 'السعر (ر.ي)',
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0x260D0A24),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: ChzColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Tajawal',
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 118,
            child: TextField(
              controller: controller,
              textAlign: TextAlign.center,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              ],
              style: chzInputStyle.copyWith(fontSize: 11.5),
              decoration: chzInput(hint: label),
            ),
          ),
        ],
      ),
    );
  }

  Widget _storageEditorRow(String storage) {
    final ctrl = _storageRam.putIfAbsent(
      storage,
      () => TextEditingController(),
    );
    final current = ctrl.text.trim();
    final choices = _ramChoices(current);
    final hasCurrent = current.isEmpty || choices.contains(current);
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(8, 7, 8, 8),
      decoration: BoxDecoration(
        color: const Color(0x260D0A24),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: ChzColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  storage,
                  style: const TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
              SizedBox(
                width: 118,
                child: TextField(
                  controller: _storagePrices.putIfAbsent(
                    storage,
                    () => TextEditingController(),
                  ),
                  textAlign: TextAlign.center,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                  ],
                  style: chzInputStyle.copyWith(fontSize: 11.5),
                  decoration: chzInput(hint: 'فرق السعر'),
                ),
              ),
            ],
          ),
          if (!_ramDisabled) ...[
            const SizedBox(height: 6),
            MoreDropdown<String>(
              value: hasCurrent ? (current.isEmpty ? null : current) : null,
              hint: '— اختر الرام المدمج —',
              items: [
                for (final r in choices)
                  DropdownMenuItem<String>(value: r, child: Text(r)),
              ],
              onChanged: (v) {
                ctrl.text = (v ?? '').trim();
                setState(() {});
              },
            ),
          ],
        ],
      ),
    );
  }

  // ───────────────────────── 7) الأوزان ─────────────────────────

  Widget _weightsSection() {
    final keys = <String>[];
    for (final p in kCatWeightPresets) {
      if (!keys.contains(p.kgKey)) keys.add(p.kgKey);
    }
    final extras = _weights.where((k) => !keys.contains(k)).toList();
    extras.sort((a, b) {
      final na = double.tryParse(a);
      final nb = double.tryParse(b);
      if (na != null && nb != null) return na.compareTo(nb);
      return a.compareTo(b);
    });
    keys.addAll(extras);
    return _section(
      _weightsKey,
      'أوزان البيع (جرام / كجم)',
      note:
          'للسوبر ماركت: اختر الأوزان المتوفرة بالجرام أو الكيلو (مثل 250 جم، 500 جم، 1 كجم) وحدد سعر وصورة كل وزن. السعر الكامل للوزن المختار.',
      children: [
        _label('اختر الأوزان المتوفرة (جرام / كجم)'),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final k in keys)
              MoreSelectChip(
                label: _weightLabel(k),
                selected: _weights.contains(k),
                onTap: () => _toggleWeight(k),
              ),
          ],
        ),
        if (_weights.isNotEmpty) ...[
          _gap(),
          for (final w in _sortedNumeric(_weights)) _weightEditorRow(w),
        ],
        _gap(12),
        _label('إضافة وزن مخصص'),
        const SizedBox(height: 6),
        _row2(
          _field(
            label: 'الوزن',
            controller: _customWeight,
            hint: _customWeightUnit == 'g' ? 'مثال: 250' : 'مثال: 1.5',
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            formatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
            ],
          ),
          _dropdown<String>(
            label: 'الوحدة',
            value: _customWeightUnit,
            items: const [
              DropdownMenuItem<String>(value: 'g', child: Text('جرام')),
              DropdownMenuItem<String>(value: 'kg', child: Text('كيلوجرام')),
            ],
            onChanged: (v) => setState(
              () => _customWeightUnit = v == 'kg' ? 'kg' : 'g',
            ),
          ),
        ),
        const SizedBox(height: 8),
        MoreActionButton(
          label: 'إضافة وزن مخصص',
          icon: Icons.add_rounded,
          expand: true,
          onTap: _addCustomWeight,
        ),
      ],
    );
  }

  Widget _weightEditorRow(String weight) {
    final priceCtrl = _weightPrices.putIfAbsent(
      weight,
      () => TextEditingController(),
    );
    final currentImage = (_weightImages[weight] ?? '').trim();
    final urls = <String>[
      for (final img in _readyImages()) img.url.trim(),
    ];
    final hasCurrent = currentImage.isEmpty || urls.contains(currentImage);
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(8, 7, 8, 8),
      decoration: BoxDecoration(
        color: const Color(0x260D0A24),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: ChzColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _weightLabel(weight),
                  style: const TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
              SizedBox(
                width: 118,
                child: TextField(
                  controller: priceCtrl,
                  textAlign: TextAlign.center,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                  ],
                  style: chzInputStyle.copyWith(fontSize: 11.5),
                  decoration: chzInput(hint: 'السعر (ر.ي)'),
                ),
              ),
            ],
          ),
          if (urls.isNotEmpty) ...[
            const SizedBox(height: 6),
            MoreDropdown<String>(
              value: hasCurrent ? (currentImage.isEmpty ? '' : currentImage) : '',
              hint: '— نفس صورة المنتج —',
              items: [
                const DropdownMenuItem<String>(
                  value: '',
                  child: Text('— نفس صورة المنتج —'),
                ),
                for (var i = 0; i < urls.length; i++)
                  DropdownMenuItem<String>(
                    value: urls[i],
                    child: Text('صورة ${i + 1}'),
                  ),
              ],
              onChanged: (v) => setState(
                () => _weightImages[weight] = (v ?? '').trim(),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ───────────────────────── 8) الألوان ─────────────────────────

  Widget _colorsSection() {
    final derived = _derivedColors();
    return _section(
      _colorsKey,
      'الألوان',
      note:
          'تُشتق الألوان من ربط كل صورة بلون عبر زر 🎨 في قسم الصور. اضغط على اللون لتعديله.',
      trailing: derived.isEmpty
          ? null
          : ToneBadge(
              label: '${derived.length} لون',
              tone: 'red',
            ),
      children: [
        if (derived.isEmpty)
          Text(
            _legacyColors.isEmpty
                ? 'لا توجد ألوان بعد — اربط الصور بألوانها لعرضها للعميل.'
                : 'لا توجد ألوان مرتبطة بالصور الجديدة — سيتم الاحتفاظ بالألوان السابقة (${_legacyColors.length}).',
            style: const TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 11,
              height: 1.5,
              color: Color(0xFF9C8FC0),
            ),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in derived)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0x260D0A24),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: ChzColors.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          color: colorFromHex(asString(c['hex'])),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.7),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        asString(c['name']),
                        style: const TextStyle(
                          fontFamily: 'Tajawal',
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        '×${c['count'] ?? 1}',
                        style: const TextStyle(
                          fontFamily: 'Tajawal',
                          fontSize: 9.5,
                          color: Color(0xFF9C8FC0),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
      ],
    );
  }

  // ───────────────────────── 9) خيارات العرض ─────────────────────────

  Widget _optionsSection() {
    return _section(
      _optionsKey,
      'خيارات العرض',
      children: [
        _switchRow(
          'منتج مميز',
          'يظهر في مقدمة المتجر.',
          _featured,
          (v) => setState(() => _featured = v),
        ),
        _switchRow(
          'شحن مجاني',
          'يُعرض شعار الشحن المجاني على المنتج.',
          _freeShip,
          (v) => setState(() => _freeShip = v),
        ),
        _switchRow(
          'منتج نشط',
          'إيقافه يخفيه من المتجر دون حذفه.',
          _active,
          (v) => setState(() => _active = v),
        ),
        _switchRow(
          'الدفع عند الاستلام',
          'عند التعطيل يظهر للعميل: هذا المنتج لا يتوفر له دفع عند الاستلام.',
          _codEnabled,
          (v) => setState(() => _codEnabled = v),
        ),
        _switchRow(
          'عرض سريع (Flash)',
          'سعر مخفض لفترة محدودة.',
          _flashEnabled,
          (v) => setState(() => _flashEnabled = v),
        ),
        if (_flashEnabled) ...[
          _gap(4),
          _row2(
            _field(
              label: 'سعر العرض',
              controller: _flashPrice,
              hint: '0',
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              formatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              ],
            ),
            _field(
              label: 'كمية العرض',
              controller: _flashStock,
              hint: 'اختياري',
              keyboardType: TextInputType.number,
              formatters: [FilteringTextInputFormatter.digitsOnly],
            ),
          ),
          _gap(),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: _field(
                  label: 'ينتهي في',
                  controller: _flashEndsAt,
                  hint: '2026-12-31 23:59',
                  textDirection: TextDirection.ltr,
                ),
              ),
              const SizedBox(width: 8),
              MoreActionButton(
                label: 'اختيار',
                icon: Icons.event_rounded,
                onTap: _pickFlashEnd,
              ),
            ],
          ),
        ],
      ],
    );
  }

  // ───────────────────────── 10) الإضافات ─────────────────────────

  Widget _addonsSection() {
    return _section(
      _addonsKey,
      'الإضافات',
      note: 'إضافات اختيارية مع المنتج (مثل كفر أو ضمان) مع سعرها ومخزونها.',
      trailing: MoreActionButton(
        label: 'إضافة',
        icon: Icons.add_rounded,
        onTap: _addAddonRow,
      ),
      children: [
        if (_addons.isEmpty)
          const Text(
            'لا توجد إضافات — أضف ما تحتاجه.',
            style: TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 11,
              color: Color(0xFF9C8FC0),
            ),
          )
        else
          for (var i = 0; i < _addons.length; i++) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  flex: 5,
                  child: TextField(
                    controller: _addons[i].name,
                    style: chzInputStyle,
                    decoration: chzInput(hint: 'اسم الإضافة'),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  flex: 3,
                  child: TextField(
                    controller: _addons[i].price,
                    style: chzInputStyle,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                    ],
                    decoration: chzInput(hint: 'السعر'),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  flex: 3,
                  child: TextField(
                    controller: _addons[i].stock,
                    style: chzInputStyle,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                    decoration: chzInput(hint: 'المخزون'),
                  ),
                ),
                const SizedBox(width: 4),
                ChzIconButton(
                  icon: Icons.close_rounded,
                  size: 30,
                  iconSize: 14,
                  color: ChzColors.redLight,
                  tooltip: 'حذف',
                  onTap: () => _removeAddonRow(i),
                ),
              ],
            ),
            if (i != _addons.length - 1) const SizedBox(height: 6),
          ],
      ],
    );
  }

  // ───────────────────────── 11) الحفظ ─────────────────────────

  Widget _actionsSection() {
    return Container(
      key: _actionsKey,
      margin: const EdgeInsets.only(bottom: 4),
      child: ChzCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: MoreActionButton(
                    label: 'معاينة كالعميل',
                    icon: Icons.visibility_rounded,
                    expand: true,
                    color: ChzColors.violetSoft,
                    onTap: _showPreview,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: GradientButton(
                    label: _isNew ? 'نشر المنتج' : 'حفظ التعديلات',
                    icon: _isNew
                        ? Icons.publish_rounded
                        : Icons.save_rounded,
                    busy: _busy,
                    expand: true,
                    onPressed: _busy ? null : _save,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 7),
            const Text(
              'سيظهر المنتج فوراً في متجر CHIZEN — تأكد من صحة الصور والسعر قبل النشر.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Tajawal',
                fontSize: 9.5,
                height: 1.4,
                color: Color(0xFF8B7BAA),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // __PART3C__
}

/// نافذة اختيار لون الصورة — ألوان جاهزة أو لون مخصص.
class _ColorPickerContent extends StatefulWidget {
  const _ColorPickerContent({this.initial});

  final _ImageColor? initial;

  @override
  State<_ColorPickerContent> createState() => _ColorPickerContentState();
}

class _ColorPickerContentState extends State<_ColorPickerContent> {
  late final TextEditingController _name;
  late final TextEditingController _hex;
  String? _error;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.initial?.name ?? '');
    _hex = TextEditingController(
      text: widget.initial?.hex ?? kNamedColorPresets.first.hex,
    );
  }

  @override
  void dispose() {
    _name.dispose();
    _hex.dispose();
    super.dispose();
  }

  void _selectPreset(CatColorPreset preset) {
    setState(() {
      _name.text = preset.name;
      _hex.text = preset.hex;
      _error = null;
    });
  }

  void _save() {
    final hex = normalizeHexColor(_hex.text, fallback: '');
    if (hex.isEmpty) {
      setState(() => _error = 'أدخل كود لون صحيح مثل #ef4444');
      return;
    }
    final name = _name.text.trim();
    Navigator.of(context).pop(
      _ColorPickResult.save(_ImageColor(name: name, hex: hex)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hex = normalizeHexColor(_hex.text, fallback: '');
    final preview = colorFromHex(
      hex.isEmpty ? '#000000' : hex,
      fallback: Colors.black,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'اختر لوناً جاهزاً أو اكتب لوناً مخصصاً:',
          style: TextStyle(
            fontFamily: 'Tajawal',
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: Color(0xFFB9AED6),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: [
            for (final preset in kNamedColorPresets)
              _presetChip(preset),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: preview,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white.withValues(alpha: 0.7)),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _name,
                style: chzInputStyle,
                decoration: chzInput(hint: 'اسم اللون (اختياري)'),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 110,
              child: TextField(
                controller: _hex,
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.center,
                style: chzInputStyle,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[#0-9a-fA-F]')),
                ],
                onChanged: (_) => setState(() => _error = null),
                decoration: chzInput(hint: '#ef4444'),
              ),
            ),
          ],
        ),
        if (_error != null) ...[
          const SizedBox(height: 7),
          Text(
            _error!,
            style: const TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: ChzColors.redLight,
            ),
          ),
        ],
        const SizedBox(height: 14),
        Row(
          children: [
            if (widget.initial != null) ...[
              Expanded(
                child: MoreActionButton(
                  label: 'إزالة اللون',
                  icon: Icons.link_off_rounded,
                  expand: true,
                  color: ChzColors.redLight,
                  background: const Color(0x26EF4444),
                  borderColor: const Color(0x66EF4444),
                  onTap: () => Navigator.of(context).pop(
                    const _ColorPickResult.remove(),
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: GradientButton(
                label: 'حفظ اللون',
                icon: Icons.check_rounded,
                expand: true,
                onPressed: _save,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _presetChip(CatColorPreset preset) {
    final active = normalizeHexColor(_hex.text, fallback: '') ==
        normalizeHexColor(preset.hex, fallback: '');
    return Material(
      color: active ? const Color(0x4D9B4DFF) : const Color(0x330D0A24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(9),
        side: BorderSide(
          color: active ? ChzColors.pink : ChzColors.border,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _selectPreset(preset),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 13,
                height: 13,
                decoration: BoxDecoration(
                  color: colorFromHex(preset.hex),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.75),
                  ),
                ),
              ),
              const SizedBox(width: 5),
              Text(
                preset.name,
                style: TextStyle(
                  fontFamily: 'Tajawal',
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: active ? Colors.white : ChzColors.violetSoft,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
