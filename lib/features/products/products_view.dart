import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/format.dart';
import '../../data/cat_cats.dart';
import '../../data/models.dart';
import '../../state/cat_controller.dart';
import '../../widgets/common.dart';
import '../more/more_widgets.dart';

const List<String> kAllSizes = [
  'XS',
  'S',
  'M',
  'L',
  'XL',
  'XXL',
  '3XL',
  '36',
  '38',
  '40',
  '42',
  '44',
];

String _imgUrlOf(dynamic v) {
  if (v == null) return '';
  if (v is String) return v.trim();
  if (v is Map) {
    return asString(v['url'] ?? v['src'] ?? v['image'] ?? v['path']).trim();
  }
  return '';
}

List<String> normalizeProductImages(Map<String, dynamic> p) {
  final out = <String>[];
  for (final v in asList(p['images'])) {
    final u = _imgUrlOf(v);
    if (u.isNotEmpty && !out.contains(u)) out.add(u);
  }
  final main = _imgUrlOf(p['img']);
  if (main.isNotEmpty && !out.contains(main)) out.insert(0, main);
  return out;
}

List<Map<String, String>> _normalizeColors(Map<String, dynamic> p) {
  final out = <Map<String, String>>[];
  for (final v in asList(p['colors'])) {
    if (v is String) {
      final n = v.trim();
      if (n.isNotEmpty) out.add({'name': n, 'hex': '#000000'});
    } else if (v is Map) {
      final name = asString(v['name'] ?? v['label']).trim();
      if (name.isEmpty) continue;
      final hex = asString(v['hex'] ?? v['value']).trim();
      out.add({'name': name, 'hex': hex.isEmpty ? '#000000' : hex});
    }
  }
  return out;
}

String _fmtDateInput(DateTime dt) {
  final l = dt.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${l.year}-${two(l.month)}-${two(l.day)} ${two(l.hour)}:${two(l.minute)}';
}

Future<void> _openProductForm(
  BuildContext context, {
  ProductRecord? existing,
}) async {
  final c = CatScope.read(context);
  await showChzDialog<void>(
    context,
    title: existing == null ? '➕ إضافة منتج' : '✏️ تعديل المنتج',
    maxWidth: 640,
    child: ProductForm(
      existing: existing,
      rates: c.rates,
      suppliers: c.suppliers,
      myCat: c.myCat,
      categoryNames: c.categoryNames,
    ),
  );
}

class ProductsView extends StatefulWidget {
  const ProductsView({super.key});

  @override
  State<ProductsView> createState() => _ProductsViewState();
}

class _ProductsViewState extends State<ProductsView> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _delete(CatController c, ProductRecord p) async {
    final ok = await showConfirmDialog(
      context,
      title: 'حذف المنتج',
      message: '⚠️ حذف المنتج "${p.name}" نهائياً؟',
      confirmLabel: 'حذف',
      danger: true,
    );
    if (!ok || !mounted) return;
    final err = await c.deleteProduct(p.id);
    if (!mounted) return;
    if (err != null) {
      showChzSnack(context, '❌ $err', error: true);
      return;
    }
    showChzSnack(context, '✅ تم حذف المنتج');
  }

  Future<void> _toggle(CatController c, ProductRecord p) async {
    final err = await c.toggleProductActive(p);
    if (!mounted) return;
    if (err != null) {
      showChzSnack(context, '❌ $err', error: true);
      return;
    }
    showChzSnack(
      context,
      p.data['active'] == false ? '✅ تم نشر المنتج' : '✅ تم إخفاء المنتج',
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = CatScope.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < 700;
    final pad = compact ? 14.0 : 22.0;
    final q = _query.trim().toLowerCase();
    final all = c.myProducts;
    final list = all.where((p) {
      if (q.isEmpty) return true;
      final hay = <String>[
        p.name,
        p.brand,
        p.category,
        asString(p.data['sku']),
        asString(p.data['subcat']),
      ].join(' ').toLowerCase();
      return hay.contains(q);
    }).toList();

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(pad, 4, pad, 28),
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '🛍️ منتجات قسمي',
                    style: TextStyle(
                      fontFamily: 'Tajawal',
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'منتجات قسم ${c.catName} — ${all.length} منتج',
                    style: const TextStyle(
                      fontFamily: 'Tajawal',
                      fontSize: 11.5,
                      color: ChzColors.violet,
                    ),
                  ),
                ],
              ),
            ),
            GradientButton(
              label: '➕ إضافة منتج',
              icon: Icons.add_rounded,
              fontSize: 12,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              onPressed: () => _openProductForm(context),
            ),
          ],
        ),
        const SizedBox(height: 12),
        MoreSearchField(
          controller: _searchCtrl,
          hint: 'بحث باسم المنتج، الماركة، SKU...',
          onChanged: (v) => setState(() => _query = v),
        ),
        const SizedBox(height: 14),
        if (list.isEmpty)
          ChzCard(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: EmptyState(
              icon: '🛍️',
              text: all.isEmpty
                  ? 'لا توجد منتجات لقسمك بعد — أضف أول منتج الآن'
                  : 'لا توجد منتجات مطابقة للبحث',
            ),
          )
        else
          ResponsiveGrid(
            minItemWidth: 230,
            maxColumns: 3,
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final p in list)
                _ProductCard(
                  product: p,
                  onEdit: () => _openProductForm(context, existing: p),
                  onDelete: () => _delete(c, p),
                  onToggle: () => _toggle(c, p),
                ),
            ],
          ),
      ],
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({
    required this.product,
    required this.onEdit,
    required this.onDelete,
    required this.onToggle,
  });

  final ProductRecord product;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final c = CatScope.of(context);
    final p = product;
    final d = p.data;
    final active = d['active'] != false;
    final priceYer = adminProductYer(d, c.rates);
    final stockTxt = asString(d['stock']).trim();
    final status = p.status;
    final brand = p.brand;
    return ChzCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            child: AspectRatio(
              aspectRatio: 16 / 10,
              child: ChzImage(
                url: p.mainImage,
                width: double.infinity,
                height: double.infinity,
                radius: 0,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  p.name.trim().isEmpty ? 'منتج' : p.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  [
                    if (brand.isNotEmpty) brand,
                    c.catNameOf(p.category),
                    if (asString(d['subcat']).trim().isNotEmpty)
                      asString(d['subcat']).trim(),
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 11,
                    color: ChzColors.violet,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 5,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ToneBadge(
                      label: '${formatInt(priceYer)} ر.ي',
                      tone: 'blue',
                      fontSize: 11,
                    ),
                    ToneBadge(
                      label: active ? '✅ منشور' : '🚫 مخفي',
                      tone: active ? 'green' : 'red',
                    ),
                    if (stockTxt.isNotEmpty)
                      ToneBadge(
                        label: 'المخزون: $stockTxt',
                        tone: 'amber',
                      ),
                    if (status.isNotEmpty && status != 'live')
                      ToneBadge(label: status, tone: 'violet'),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: GradientButton(
                        label: '✏️ تعديل',
                        fontSize: 11.5,
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        elevated: false,
                        gradient: const LinearGradient(
                          colors: [Color(0xFF251A4A), Color(0xFF1A1230)],
                        ),
                        onPressed: onEdit,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: GradientButton(
                        label: active ? '🚫 إخفاء' : '✅ نشر',
                        fontSize: 11.5,
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        elevated: false,
                        gradient: active
                            ? const LinearGradient(
                                colors: [Color(0xFF92400E), Color(0xFF78350F)],
                              )
                            : ChzColors.greenGradient,
                        onPressed: onToggle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    ChzIconButton(
                      icon: Icons.delete_outline_rounded,
                      tooltip: 'حذف المنتج',
                      color: ChzColors.redLight,
                      background: const Color(0x26EF4444),
                      borderColor: const Color(0x55EF4444),
                      onTap: onDelete,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class AddProductView extends StatelessWidget {
  const AddProductView({super.key, required this.onAdded});

  final VoidCallback onAdded;

  @override
  Widget build(BuildContext context) {
    final c = CatScope.of(context);
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 28),
      children: [
        Text(
          '➕ إضافة منتج لقسم ${c.catName}',
          style: const TextStyle(
            fontFamily: 'Tajawal',
            fontSize: 16,
            fontWeight: FontWeight.w900,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 2),
        const Text(
          'سيُنشر المنتج مباشرة في قسمك ويظهر للعملاء',
          style: TextStyle(
            fontFamily: 'Tajawal',
            fontSize: 11.5,
            color: ChzColors.violet,
          ),
        ),
        const SizedBox(height: 12),
        ChzCard(
          padding: const EdgeInsets.all(14),
          child: ProductForm(
            rates: c.rates,
            suppliers: c.suppliers,
            myCat: c.myCat,
            categoryNames: c.categoryNames,
            onSaved: onAdded,
          ),
        ),
      ],
    );
  }
}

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
  late final TextEditingController _brand;
  late final TextEditingController _sku;
  late final TextEditingController _desc;
  late final TextEditingController _price;
  late final TextEditingController _oldPrice;
  late final TextEditingController _cost;
  late final TextEditingController _stock;
  late final TextEditingController _threshold;
  late final TextEditingController _newColorName;
  late final TextEditingController _newColorHex;
  late final TextEditingController _newImage;
  late final TextEditingController _flashPrice;
  late final TextEditingController _flashStock;
  late final TextEditingController _flashEndsAt;
  late final TextEditingController _kidSizes;
  late final TextEditingController _subcat;

  bool _flashEnabled = false;
  bool _freeShip = false;
  bool _featured = false;
  bool _active = true;
  String _currency = 'YER';
  String _supplierKey = 'none';
  late List<Map<String, dynamic>> _suppliers;
  List<String> _sizes = [];
  final Map<String, TextEditingController> _sizeStock = {};
  List<Map<String, String>> _colors = [];
  List<String> _images = [];
  bool _busy = false;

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
    _brand = TextEditingController(text: p == null ? '' : normName(d['brand']));
    _sku = TextEditingController(text: p == null ? '' : moreText(d['sku']).trim());
    final desc = p == null ? '' : moreText(d['description'] ?? d['desc']).trim();
    _desc = TextEditingController(text: desc);
    _price = TextEditingController(
      text: p == null || d['price'] == null ? '' : moreText(d['price']),
    );
    final oldVal = d['oldPrice'] ?? d['compareAtPrice'];
    _oldPrice = TextEditingController(text: p == null || oldVal == null ? '' : moreText(oldVal));
    final costVal = d['cost'] ?? d['costPrice'];
    _cost = TextEditingController(text: p == null || costVal == null ? '' : moreText(costVal));
    final stockVal = d['stock'] ?? d['flashStock'];
    _stock = TextEditingController(text: p == null || stockVal == null ? '' : moreText(stockVal));
    final th = d['lowStockThreshold'];
    _threshold = TextEditingController(text: moreText(th).trim().isEmpty ? '5' : moreText(th));
    _newColorName = TextEditingController();
    _newColorHex = TextEditingController(text: '#a855f7');
    _newImage = TextEditingController();

    _flashEnabled = moreTruthy(d['flashEnabled']);
    _flashPrice = TextEditingController(
      text: p == null || d['flashPrice'] == null ? '' : moreText(d['flashPrice']),
    );
    _flashStock = TextEditingController(
      text: p == null || d['flashStock'] == null ? '' : moreText(d['flashStock']),
    );
    var feText = '';
    final fe = d['flashEndsAt'];
    if (fe is Timestamp) {
      feText = _fmtDateInput(fe.toDate());
    } else if (fe is String) {
      final parsed = DateTime.tryParse(fe);
      feText = parsed != null ? _fmtDateInput(parsed) : fe;
    } else if (fe is Map) {
      final sec = fe['seconds'] ?? fe['_seconds'];
      if (sec is num) {
        feText =
            _fmtDateInput(DateTime.fromMillisecondsSinceEpoch(sec.toInt() * 1000));
      }
    }
    _flashEndsAt = TextEditingController(text: feText);
    _freeShip = moreTruthy(d['freeShip']);
    _featured = moreTruthy(d['featured']);
    _active = p == null ? true : d['active'] != false;

    final ks = <String>[];
    if (d['kidSizes'] is List) {
      for (final x in asList(d['kidSizes'])) {
        final s = moreText(x).trim();
        if (s.isNotEmpty) ks.add(s);
      }
    }
    _kidSizes = TextEditingController(text: ks.join(', '));
    _subcat = TextEditingController(text: moreText(d['subcat']).trim());

    var cur = p == null
        ? 'YER'
        : (moreText(d['currency']).trim().isEmpty
            ? (d['priceYER'] != null ? 'YER' : 'SAR')
            : moreText(d['currency']));
    cur = cur.toUpperCase();
    _currency = const ['YER', 'SAR', 'USD'].contains(cur) ? cur : 'YER';

    _images = p == null ? <String>[] : normalizeProductImages(d);
    _colors = p == null ? <Map<String, String>>[] : _normalizeColors(d);

    if (p != null && d['sizes'] is List) {
      for (final s in asList(d['sizes'])) {
        final v = moreText(s).trim();
        if (v.isNotEmpty && !_sizes.contains(v)) _sizes.add(v);
      }
    }
    final ss = d['sizeStock'];
    if (ss is Map) {
      ss.forEach((k, v) {
        final key = k.toString();
        _sizeStock[key] = TextEditingController(
          text: moreText(v).trim().isEmpty ? '0' : moreText(v),
        );
      });
    }
    for (final s in _sizes) {
      _sizeStock.putIfAbsent(s, () => TextEditingController(text: '0'));
    }

    _suppliers = widget.suppliers.map((e) => Map<String, dynamic>.from(e)).toList();
    _initSupplierSelection(p);
  }

  void _initSupplierSelection(ProductRecord? p) {
    if (p == null) {
      _supplierKey = 'none';
      return;
    }
    final d = p.data;
    final selPhone = asString(d['supplierPhone']).trim();
    final exId =
        asString(d['supplier'] is String ? d['supplier'] : d['supplierId']).trim();
    final exName = asString(d['supplierName']).trim().isNotEmpty
        ? asString(d['supplierName']).trim()
        : normName(d['supplier']).trim();
    final exPhone = selPhone;
    final exCat = asString(d['supplierCategory']).trim();
    var found = -1;
    for (var i = 0; i < _suppliers.length; i++) {
      final s = _suppliers[i];
      final sid = asString(s['id']).trim();
      final sname = asString(s['name']).trim();
      final sphone = asString(s['phone']).trim();
      final match = (selPhone.isNotEmpty && sphone.isNotEmpty && sphone == selPhone) ||
          (exId.isNotEmpty && sid == exId) ||
          (exPhone.isNotEmpty && sphone.isNotEmpty && sphone == exPhone) ||
          (exName.isNotEmpty && sname == exName);
      if (match) {
        found = i;
        break;
      }
    }
    if (found < 0 && exName.isNotEmpty) {
      _suppliers.add({
        'id': exId.isNotEmpty ? exId : (exPhone.isNotEmpty ? exPhone : exName),
        'name': exName,
        'phone': exPhone,
        'category': exCat,
      });
      found = _suppliers.length - 1;
    }
    _supplierKey = found >= 0 ? 's$found' : 'none';
  }

  @override
  void dispose() {
    _name.dispose();
    _brand.dispose();
    _sku.dispose();
    _desc.dispose();
    _price.dispose();
    _oldPrice.dispose();
    _cost.dispose();
    _stock.dispose();
    _threshold.dispose();
    _newColorName.dispose();
    _newColorHex.dispose();
    _newImage.dispose();
    _flashPrice.dispose();
    _flashStock.dispose();
    _flashEndsAt.dispose();
    _kidSizes.dispose();
    _subcat.dispose();
    for (final ctrl in _sizeStock.values) {
      ctrl.dispose();
    }
    super.dispose();
  }

  void _toggleSize(String s) {
    setState(() {
      if (_sizes.contains(s)) {
        _sizes.remove(s);
      } else {
        _sizes.add(s);
        _sizeStock.putIfAbsent(s, () => TextEditingController(text: '0'));
      }
    });
  }

  void _addColor() {
    final name = _newColorName.text.trim();
    if (name.isEmpty) {
      showChzSnack(context, '❌ أدخل اسم اللون', error: true);
      return;
    }
    final hex = _newColorHex.text.trim();
    setState(() {
      _colors.add({'name': name, 'hex': hex.isEmpty ? '#000000' : hex});
      _newColorName.clear();
    });
  }

  void _addImage() {
    final url = _newImage.text.trim();
    if (url.isEmpty) return;
    setState(() {
      if (!_images.contains(url)) _images.add(url);
      _newImage.clear();
    });
  }

  Future<void> _save() async {
    if (_busy) return;
    final name = _name.text.trim();
    final price = moreNum(_price.text);
    if (name.isEmpty || price <= 0) {
      showChzSnack(context, '❌ أدخل الاسم والسعر', error: true);
      return;
    }
    if (_images.isEmpty) {
      showChzSnack(context, '❌ أضف صورة واحدة على الأقل', error: true);
      return;
    }
    final oldPrice = moreNum(_oldPrice.text);
    final cost = moreNum(_cost.text);
    final stock = moreNum(_stock.text);
    final threshold = moreNum(_threshold.text) == 0 ? 5.0 : moreNum(_threshold.text);
    final flashPrice = moreNum(_flashPrice.text);
    final flashStockTxt = _flashStock.text.trim();
    final flashStock = flashStockTxt.isEmpty ? null : moreNum(flashStockTxt).round();
    Timestamp? flashEndsAt;
    if (_flashEnabled) {
      if (flashPrice <= 0) {
        showChzSnack(context, '❌ أدخل سعر العرض السريع (Flash) أكبر من صفر', error: true);
        return;
      }
      final feRaw = _flashEndsAt.text.trim();
      if (feRaw.isNotEmpty) {
        final dt = DateTime.tryParse(feRaw.replaceAll('/', '-'));
        if (dt == null) {
          showChzSnack(
            context,
            '❌ صيغة وقت الانتهاء غير صحيحة (مثال: 2026-12-31 23:59)',
            error: true,
          );
          return;
        }
        flashEndsAt = Timestamp.fromDate(dt);
      }
    }
    final kidSizes = _kidSizes.text
        .split(RegExp(r'[,\n]'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final currency = const ['YER', 'SAR', 'USD'].contains(_currency) ? _currency : 'YER';
    final rates = widget.rates;
    final priceYer = currency == 'SAR'
        ? price * rates.sar
        : (currency == 'USD' ? price * rates.usd : price);
    final oldPriceYer = oldPrice > 0
        ? (currency == 'SAR'
            ? oldPrice * rates.sar
            : (currency == 'USD' ? oldPrice * rates.usd : oldPrice))
        : 0.0;

    Map<String, dynamic>? sup;
    if (_supplierKey.startsWith('s')) {
      final idx = int.tryParse(_supplierKey.substring(1)) ?? -1;
      if (idx >= 0 && idx < _suppliers.length) sup = _suppliers[idx];
    }
    final supId = sup == null
        ? null
        : (asString(sup['id']).trim().isNotEmpty
            ? asString(sup['id']).trim()
            : (asString(sup['phone']).trim().isNotEmpty
                ? asString(sup['phone']).trim()
                : asString(sup['name']).trim()));

    final sizeStockOut = <String, dynamic>{};
    for (final s in _sizes) {
      sizeStockOut[s] = moreNum(_sizeStock[s]?.text).round();
    }

    final c = CatScope.read(context);
    final actor = c.me;
    final desc = _desc.text.trim();
    final category = _writeCategory;
    final data = <String, dynamic>{
      'name': name,
      'sizes': _sizes,
      'sizeStock': sizeStockOut,
      'colors': _colors,
      'lowStockThreshold': threshold.round(),
      'supplier': supId,
      'supplierId': supId,
      'supplierName': sup == null ? null : asString(sup['name']).trim(),
      'supplierPhone': sup == null ? null : asString(sup['phone']).trim(),
      'brand': _brand.text.trim(),
      'sku': _sku.text.trim(),
      'description': desc,
      'desc': desc,
      'price': price,
      'oldPrice': oldPrice,
      'cost': cost,
      'costPrice': cost,
      'stock': stock,
      'flashEnabled': _flashEnabled,
      'flashPrice': _flashEnabled && flashPrice > 0 ? flashPrice : 0,
      'flashStock': _flashEnabled ? flashStock : null,
      'flashEndsAt': _flashEnabled ? flashEndsAt : null,
      'freeShip': _freeShip,
      'featured': _featured,
      'active': _active,
      'isActive': _active,
      'kidSizes': kidSizes,
      'subcat': _subcat.text.trim().isEmpty ? null : _subcat.text.trim(),
      'currency': currency,
      'category': category,
      'categories': <String>[category],
      'images': _images,
      'img': _images.first,
      'priceYER': priceYer.round(),
      'priceSAR': currency == 'SAR'
          ? price
          : (rates.sar > 0 ? priceYer / rates.sar : 0.0),
      'priceUSD': currency == 'USD'
          ? price
          : (rates.usd > 0 ? priceYer / rates.usd : 0.0),
      'oldPriceYER': oldPriceYer.round(),
      'updatedAt': FieldValue.serverTimestamp(),
      'updatedBy': actor?.uid ?? '',
    };

    final existing = widget.existing;
    if (existing == null) {
      data['status'] = 'live';
      data['createdAt'] = FieldValue.serverTimestamp();
      data['createdBy'] = actor?.uid ?? '';
    } else {
      final prev = existing.data;
      for (final k in const ['available', 'soldOut', 'subcats']) {
        if (prev.containsKey(k)) data[k] = prev[k];
      }
    }

    setState(() => _busy = true);
    final err = await c.saveProduct(id: existing?.id, data: data);
    if (!mounted) return;
    setState(() => _busy = false);
    if (err != null) {
      showChzSnack(context, '❌ $err', error: true);
      return;
    }
    showChzSnack(context, existing == null ? '✅ تمت إضافة المنتج' : '✅ تم حفظ التعديلات');
    if (widget.onSaved != null) {
      widget.onSaved!();
    } else {
      Navigator.of(context).pop();
    }
  }

  Widget _boolRow(String label, bool value, ValueChanged<bool> onChanged) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ),
        Switch(
          value: value,
          activeColor: ChzColors.purple,
          onChanged: onChanged,
        ),
      ],
    );
  }

  Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 8),
      child: Text(
        text,
        style: const TextStyle(
          fontFamily: 'Tajawal',
          fontSize: 12.5,
          fontWeight: FontWeight.w900,
          color: ChzColors.violet,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    final category = _writeCategory;
    final catLabel = catDisplayName(category, widget.categoryNames);
    final supplierItems = <DropdownMenuItem<String>>[
      const DropdownMenuItem(value: 'none', child: Text('— بدون مورد —')),
      for (var i = 0; i < _suppliers.length; i++)
        DropdownMenuItem(
          value: 's$i',
          child: Text(
            '${moreText(_suppliers[i]['name'])}${moreText(_suppliers[i]['phone']).trim().isEmpty ? '' : ' — ${moreText(_suppliers[i]['phone'])}'}',
            overflow: TextOverflow.ellipsis,
          ),
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle('📝 المعلومات'),
        MoreInput(controller: _name, hint: 'اسم المنتج *'),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: MoreInput(controller: _brand, hint: 'الماركة')),
            const SizedBox(width: 8),
            Expanded(child: MoreInput(controller: _sku, hint: 'SKU')),
          ],
        ),
        const SizedBox(height: 8),
        MoreInput(controller: _desc, hint: 'الوصف', maxLines: 3),
        _sectionTitle('💰 التسعير والمخزون'),
        const MoreFieldLabel('💱 عملة سعر المنتج (يُحوّل تلقائياً بسعر الصرف)'),
        MoreDropdown<String>(
          value: _currency,
          items: const [
            DropdownMenuItem(
              value: 'YER',
              child: Text('🇾🇪 ريال يمني (YER) — السعر نهائي'),
            ),
            DropdownMenuItem(
              value: 'SAR',
              child: Text('🇸🇦 ريال سعودي (SAR) — يُحوّل بسعر الصرف'),
            ),
            DropdownMenuItem(
              value: 'USD',
              child: Text('🇺🇸 دولار (USD) — يُحوّل بسعر الصرف'),
            ),
          ],
          onChanged: (v) => setState(() => _currency = v ?? 'YER'),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: MoreInput(
                controller: _price,
                hint: 'السعر *',
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: MoreInput(
                controller: _oldPrice,
                hint: 'السعر قبل الخصم',
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: MoreInput(
                controller: _cost,
                hint: 'سعر التكلفة',
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: MoreInput(
                controller: _stock,
                hint: 'المخزون',
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
              ),
            ),
          ],
        ),
        _sectionTitle('📂 القسم (مثبّت على قسمك)'),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0x660A0825),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: ChzColors.border),
          ),
          child: Row(
            children: [
              const Icon(Icons.lock_rounded, color: ChzColors.violet, size: 19),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      catLabel.isEmpty ? category : catLabel,
                      style: const TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'القسم ($category) يُضبط تلقائياً حسب قسم مدير القسم ولا يمكن تغييره.',
                      style: const TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 11,
                        color: ChzColors.violet,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        MoreInput(
          controller: _subcat,
          hint: 'القسم الفرعي (اختياري)',
          note: 'مفتاح القسم الفرعي من config/categories، مثل: phones أو men_fashion',
          textDirection: TextDirection.ltr,
        ),
        _sectionTitle('📏 المقاسات'),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final s in kAllSizes)
              MoreSelectChip(
                label: s,
                selected: _sizes.contains(s),
                onTap: () => _toggleSize(s),
              ),
          ],
        ),
        if (_sizes.isNotEmpty) ...[
          const SizedBox(height: 10),
          const Text(
            'مخزون كل مقاس:',
            style: TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 11,
              color: ChzColors.violet,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final s in _sizes)
                SizedBox(
                  width: 96,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        s,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: 'Tajawal',
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: ChzColors.violet,
                        ),
                      ),
                      const SizedBox(height: 3),
                      TextField(
                        controller: _sizeStock[s],
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        style: chzInputStyle.copyWith(fontSize: 12),
                        decoration: chzInput(hint: '0'),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
        const SizedBox(height: 8),
        MoreInput(
          controller: _kidSizes,
          hint: 'مقاسات الأطفال (مفصولة بفاصلة)',
          note: 'تظهر في شاشة المنتج مع اختيار المقاس — مثال: 2-3 سنوات, 4-5 سنوات, 6-7 سنوات',
        ),
        _sectionTitle('🎨 الألوان'),
        if (_colors.isEmpty)
          const Padding(
            padding: EdgeInsets.only(bottom: 6),
            child: Text(
              'لا ألوان بعد',
              style: TextStyle(
                fontFamily: 'Tajawal',
                fontSize: 11,
                color: ChzColors.violet,
              ),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (var i = 0; i < _colors.length; i++)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0x4D000000),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: ChzColors.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 16,
                          height: 16,
                          decoration: BoxDecoration(
                            color: moreHexColor(
                              _colors[i]['hex'] ?? '#000000',
                              fallback: Colors.black,
                            ),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white30, width: 1.5),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          _colors[i]['name'] ?? '',
                          style: const TextStyle(
                            fontFamily: 'Tajawal',
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 6),
                        InkWell(
                          onTap: () => setState(() => _colors.removeAt(i)),
                          child: const Icon(
                            Icons.close_rounded,
                            size: 14,
                            color: ChzColors.redLight,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        Row(
          children: [
            Expanded(child: MoreInput(controller: _newColorName, hint: 'اسم اللون')),
            const SizedBox(width: 6),
            SizedBox(
              width: 96,
              child: MoreInput(controller: _newColorHex, hint: '#a855f7'),
            ),
            const SizedBox(width: 6),
            GradientButton(
              label: '+',
              fontSize: 16,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              onPressed: _addColor,
            ),
          ],
        ),
        _sectionTitle('🏪 المورد'),
        MoreDropdown<String>(
          value: _suppliers.any((s) => _supplierKey == 's${_suppliers.indexOf(s)}')
              ? _supplierKey
              : 'none',
          items: supplierItems,
          onChanged: (v) => setState(() => _supplierKey = v ?? 'none'),
        ),
        const SizedBox(height: 8),
        MoreInput(
          controller: _threshold,
          hint: 'حد التنبيه للمخزون (افتراضي 5)',
          keyboardType: TextInputType.number,
        ),
        _sectionTitle('⚡ العرض السريع (Flash Sale)'),
        Row(
          children: [
            const Expanded(
              child: Text(
                'تفعيل العرض السريع',
                style: TextStyle(
                  fontFamily: 'Tajawal',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
            Switch(
              value: _flashEnabled,
              activeColor: ChzColors.purple,
              onChanged: (v) => setState(() => _flashEnabled = v),
            ),
          ],
        ),
        if (_flashEnabled) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: MoreInput(
                  controller: _flashPrice,
                  label: 'سعر العرض (بنفس عملة المنتج) *',
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: MoreInput(
                  controller: _flashStock,
                  label: 'كمية العرض (اختياري)',
                  keyboardType: TextInputType.number,
                  note: 'اتركها فارغة لعدم تحديد حد للكمية',
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          MoreInput(
            controller: _flashEndsAt,
            label: 'وقت الانتهاء (اختياري)',
            hint: '2026-12-31 23:59',
            textDirection: TextDirection.ltr,
            note: 'إذا تجاوزه الوقت يختفي العرض السريع تلقائياً من التطبيق.',
          ),
        ],
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _boolRow('شحن مجاني', _freeShip, (v) => setState(() => _freeShip = v)),
            ),
            Expanded(
              child: _boolRow('منتج مميز', _featured, (v) => setState(() => _featured = v)),
            ),
            Expanded(
              child: _boolRow('منشور', _active, (v) => setState(() => _active = v)),
            ),
          ],
        ),
        _sectionTitle('🖼️ الصور'),
        if (_images.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < _images.length; i++)
                  SizedBox(
                    width: 84,
                    height: 84,
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: ChzImage(
                            url: _images[i],
                            width: 84,
                            height: 84,
                            radius: 10,
                          ),
                        ),
                        Positioned(
                          top: 4,
                          left: 4,
                          child: InkWell(
                            onTap: () => setState(() => _images.removeAt(i)),
                            child: Container(
                              width: 22,
                              height: 22,
                              decoration: const BoxDecoration(
                                color: ChzColors.red,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.close_rounded,
                                size: 14,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                        if (i == 0)
                          Positioned(
                            bottom: 4,
                            right: 4,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xCC0A0825),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                'رئيسية',
                                style: TextStyle(
                                  fontFamily: 'Tajawal',
                                  fontSize: 9,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        Row(
          children: [
            Expanded(
              child: MoreInput(
                controller: _newImage,
                hint: 'رابط الصورة (https://...)',
                textDirection: TextDirection.ltr,
              ),
            ),
            const SizedBox(width: 6),
            GradientButton(
              label: 'إضافة',
              fontSize: 12,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              onPressed: _addImage,
            ),
          ],
        ),
        if (_busy)
          const Padding(
            padding: EdgeInsets.only(top: 10),
            child: LinearProgressIndicator(minHeight: 2, color: ChzColors.violet),
          ),
        const SizedBox(height: 14),
        GradientButton(
          label: existing == null ? '💾 إضافة المنتج' : '💾 حفظ التعديلات',
          gradient: ChzColors.greenGradient,
          expand: true,
          busy: _busy,
          onPressed: _save,
        ),
      ],
    );
  }
}
