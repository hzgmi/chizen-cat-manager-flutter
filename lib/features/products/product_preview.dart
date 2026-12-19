import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../widgets/common.dart';
import '../more/more_widgets.dart';
import 'product_helpers.dart';

/// عرض معاينة المنتج كما يظهر للعميل (قبل الحفظ أو من قائمة المنتجات).
Future<void> showProductPreviewDialog(
  BuildContext context, {
  required Map<String, dynamic> data,
  required ExchangeRates rates,
  Map<String, Uint8List> localBytes = const <String, Uint8List>{},
  String categoryLabel = '',
  String subcatLabel = '',
}) {
  return showChzDialog<void>(
    context,
    title: '👁️ معاينة المنتج كما يظهر للعميل',
    maxWidth: 760,
    child: ProductPreview(
      data: data,
      rates: rates,
      localBytes: localBytes,
      categoryLabel: categoryLabel,
      subcatLabel: subcatLabel,
    ),
  );
}

class ProductPreview extends StatefulWidget {
  const ProductPreview({
    super.key,
    required this.data,
    required this.rates,
    this.localBytes = const <String, Uint8List>{},
    this.categoryLabel = '',
    this.subcatLabel = '',
  });

  final Map<String, dynamic> data;
  final ExchangeRates rates;
  final Map<String, Uint8List> localBytes;
  final String categoryLabel;
  final String subcatLabel;

  @override
  State<ProductPreview> createState() => _ProductPreviewState();
}

class _ProductPreviewState extends State<ProductPreview> {
  final PageController _pageCtrl = PageController();
  int _page = 0;
  late List<String> _images;
  late List<ProductColorItem> _colors;

  @override
  void initState() {
    super.initState();
    _images = normalizeProductImages(widget.data);
    _colors = productColors(widget.data);
  }

  @override
  void didUpdateWidget(covariant ProductPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.data != widget.data) {
      _images = normalizeProductImages(widget.data);
      _colors = productColors(widget.data);
      _page = 0;
    }
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  void _goToImage(String url) {
    final idx = _images.indexOf(url);
    if (idx < 0) return;
    setState(() => _page = idx);
    if (_pageCtrl.hasClients) {
      _pageCtrl.animateToPage(
        idx,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
      );
    }
  }

  String _currentUrl() {
    if (_images.isEmpty) return '';
    final i = _page.clamp(0, _images.length - 1);
    return _images[i];
  }

  ProductColorItem? _colorForUrl(String url) {
    if (url.isEmpty) return null;
    for (final c in _colors) {
      if (c.imageUrl == url) return c;
    }
    return null;
  }

  Widget _memoryOrNetwork(String url, Uint8List? bytes, {BoxFit fit = BoxFit.cover}) {
    if (bytes != null && bytes.isNotEmpty) {
      return Image.memory(
        bytes,
        fit: fit,
        gaplessPlayback: true,
        errorBuilder: (context, error, stackTrace) => Container(
          color: const Color(0x33231A44),
          alignment: Alignment.center,
          child: const Icon(
            Icons.broken_image_outlined,
            color: ChzColors.violet,
            size: 30,
          ),
        ),
      );
    }
    return ChzImage(
      url: url,
      width: double.infinity,
      height: double.infinity,
      fit: fit,
      radius: 0,
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    final rates = widget.rates;
    final priceYer = adminProductYer(d, rates);
    final oldYer = productOldPriceYer(d, rates);
    final discount = productDiscountPercent(d, rates);
    final flashActive = productIsFlashActive(d);
    final flashYer = productFlashPriceYer(d, rates);
    final currency = productCurrencyCode(d);
    final rawPrice = asDouble(d['price'] ?? d['basePrice']);
    final name = asString(d['name']).trim().isEmpty
        ? 'منتج بدون اسم'
        : asString(d['name']).trim();
    final brand = asString(d['brand']).trim();
    final desc = asString(d['description'] ?? d['desc']).trim();
    final features = productFeatureList(d['features']);
    final specs = productSpecList(d['specs']);
    final addons = productAddonList(d['addons']);
    final active = d['active'] != false;

    final metaParts = <String>[
      if (brand.isNotEmpty) brand,
      if (widget.categoryLabel.trim().isNotEmpty) widget.categoryLabel.trim(),
      if (widget.subcatLabel.trim().isNotEmpty) widget.subcatLabel.trim(),
    ];

    final hasSizes = _stringList(d['sizes']).isNotEmpty;
    final kidSizes = _stringList(d['kidSizes']);
    final shoeSizes = _stringList(d['shoeSizes']);
    final ram = productRamOptions(d);
    final storage = productStorageOptions(d);
    final weights = productWeightOptions(d);
    final hasVariants = hasSizes ||
        kidSizes.isNotEmpty ||
        shoeSizes.isNotEmpty ||
        ram.isNotEmpty ||
        storage.isNotEmpty ||
        weights.isNotEmpty;

    final currencyHint = currency != 'YER' && rawPrice > 0
        ? 'السعر الأصلي: ${_fmtNum(rawPrice)} $currency'
        : '';

    final stock = asDouble(d['stock'] ?? 0);
    final threshold = asDouble(d['threshold'] ?? d['lowStockThreshold'] ?? 5);
    final hasStockField = d.containsKey('stock') || d.containsKey('soldOut');
    final stockLabel = stock <= 0
        ? 'نفد المخزون'
        : (stock <= threshold
            ? 'كمية محدودة (${stock.round()})'
            : 'متوفر (${stock.round()})');
    final stockColor = stock <= 0
        ? ChzColors.redLight
        : (stock <= threshold ? ChzColors.amberLight : ChzColors.greenLight);

    final minOrder = (asDouble(d['minOrder'] ?? 1)).round();
    final boxes = (asDouble(d['boxes'] ?? 1)).round();
    final saleType = asString(d['saleType']).trim();
    final freeShip = moreTruthy(d['freeShip']);
    final featured = moreTruthy(d['featured']);

    final children = <Widget>[
      if (!active)
        Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: const Color(0x33F59E0B),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0x66F59E0B)),
          ),
          child: const Text(
            '⚠️ هذا المنتج مخفي حالياً — لن يظهر للعملاء حتى تفعّل «منشور».',
            style: TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: ChzColors.amberLight,
              height: 1.5,
            ),
          ),
        ),
      _buildGallery(flashActive, discount, featured),
      const SizedBox(height: 12),
      Text(
        name,
        style: const TextStyle(
          fontFamily: 'Tajawal',
          fontSize: 19,
          fontWeight: FontWeight.w900,
          color: Colors.white,
          height: 1.35,
        ),
      ),
      if (metaParts.isNotEmpty) ...[
        const SizedBox(height: 4),
        Text(
          metaParts.join(' · '),
          style: const TextStyle(
            fontFamily: 'Tajawal',
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: ChzColors.violet,
          ),
        ),
      ],
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            '${formatInt(priceYer)} ر.ي',
            style: TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 21,
              fontWeight: FontWeight.w900,
              color: discount != null ? ChzColors.greenLight : Colors.white,
            ),
          ),
          if (oldYer > priceYer && oldYer > 0)
            Text(
              formatMoney(oldYer.round()),
              style: const TextStyle(
                fontFamily: 'Tajawal',
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: ChzColors.violet,
                decoration: TextDecoration.lineThrough,
                decorationColor: ChzColors.violet,
              ),
            ),
          if (discount != null)
            _Pill(
              text: 'خصم $discount%',
              color: Colors.white,
              background: ChzColors.red,
            ),
          if (currencyHint.isNotEmpty)
            _Pill(
              text: currencyHint,
              color: ChzColors.violetSoft,
              background: const Color(0x331A1230),
            ),
        ],
      ),
      const SizedBox(height: 10),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          if (hasStockField)
            _Pill(
              text: stockLabel,
              color: stockColor,
              background: stockColor.withValues(alpha: 0.14),
            ),
          if (minOrder > 1)
            _Pill(
              text: 'أقل كمية للطلب: $minOrder',
              color: ChzColors.blueLight,
              background: const Color(0x223B82F6),
            ),
          if (boxes > 1)
            _Pill(
              text: 'البوكس: $boxes قطعة',
              color: ChzColors.amberLight,
              background: const Color(0x22F59E0B),
            ),
          if (saleType == 'box_and_piece')
            const _Pill(
              text: 'بيع بالبوكس أو بالقطعة',
              color: ChzColors.violetSoft,
              background: Color(0x267C3AED),
            ),
          if (freeShip)
            const _Pill(
              text: '🚚 شحن مجاني',
              color: ChzColors.greenLight,
              background: Color(0x2222C55E),
            ),
          if (featured)
            const _Pill(
              text: '⭐ منتج مميز',
              color: ChzColors.amberLight,
              background: Color(0x22F59E0B),
            ),
        ],
      ),
      if (flashActive && flashYer > 0) ...[
        const SizedBox(height: 12),
        _buildFlashBanner(d, flashYer, priceYer),
      ],
      if (desc.isNotEmpty) ...[
        const SizedBox(height: 12),
        _PreviewSection(
          title: '📄 الوصف',
          child: Text(
            desc,
            style: const TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              color: Color(0xFFE9E4FF),
              height: 1.65,
            ),
          ),
        ),
      ],
      if (_colors.isNotEmpty) ...[
        const SizedBox(height: 12),
        _PreviewSection(
          title: '🎨 الألوان المتاحة',
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [for (final c in _colors) _buildColorChip(c)],
          ),
        ),
      ],
      if (hasVariants) ...[
        const SizedBox(height: 12),
        _PreviewSection(
          title: '📦 الخيارات والمقاسات',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (hasSizes)
                _variantGroup('المقاسات', _stringList(d['sizes'])),
              if (kidSizes.isNotEmpty)
                _variantGroup('مقاسات الأطفال', kidSizes),
              if (shoeSizes.isNotEmpty)
                _variantGroup('مقاسات الأحذية', shoeSizes),
              if (ram.isNotEmpty)
                _variantGroup(
                  'ذاكرة الوصول (RAM)',
                  [
                    for (final r in ram)
                      '${r['value']}${asDouble(r['price']) > 0 ? ' (+${formatInt(asDouble(r['price']))} ر.ي)' : ''}',
                  ],
                ),
              if (storage.isNotEmpty)
                _variantGroup(
                  'سعة التخزين',
                  [
                    for (final s in storage)
                      '${s['value']}'
                          '${asString(s['ram']).trim().isNotEmpty ? ' · ${asString(s['ram']).trim()}' : ''}'
                          '${asDouble(s['price']) > 0 ? ' (+${formatInt(asDouble(s['price']))} ر.ي)' : ''}',
                  ],
                ),
              if (weights.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _subLabel('الأوزان المتوفرة'),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final w in weights)
                            _VariantChip(
                              label:
                                  '${w['label']} — ${formatInt(asDouble(w['price']))} ر.ي',
                              onTap: asString(w['image']).trim().isNotEmpty
                                  ? () => _goToImage(asString(w['image']).trim())
                                  : null,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
      if (features.isNotEmpty) ...[
        const SizedBox(height: 12),
        _PreviewSection(
          title: '✨ المميزات',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < features.length; i++)
                Padding(
                  padding: EdgeInsets.only(bottom: i == features.length - 1 ? 0 : 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 2),
                        child: Icon(
                          Icons.check_circle_rounded,
                          size: 15,
                          color: ChzColors.greenLight,
                        ),
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          features[i],
                          style: const TextStyle(
                            fontFamily: 'Tajawal',
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                            height: 1.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
      if (specs.isNotEmpty) ...[
        const SizedBox(height: 12),
        _PreviewSection(
          title: '📋 المواصفات',
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Column(
              children: [
                for (var i = 0; i < specs.length; i++)
                  Container(
                    color: i.isEven
                        ? const Color(0x14FFFFFF)
                        : const Color(0x08FFFFFF),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 96,
                          child: Text(
                            specs[i]['key'] ?? '',
                            style: const TextStyle(
                              fontFamily: 'Tajawal',
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: ChzColors.violet,
                              height: 1.45,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            specs[i]['value'] ?? '',
                            style: const TextStyle(
                              fontFamily: 'Tajawal',
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                              height: 1.45,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
      if (addons.isNotEmpty) ...[
        const SizedBox(height: 12),
        _PreviewSection(
          title: '🧩 الإضافات والملحقات',
          child: Column(
            children: [
              for (var i = 0; i < addons.length; i++)
                Padding(
                  padding: EdgeInsets.only(bottom: i == addons.length - 1 ? 0 : 7),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.add_box_outlined,
                        size: 16,
                        color: ChzColors.violet,
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          asString(addons[i]['name']),
                          style: const TextStyle(
                            fontFamily: 'Tajawal',
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      if ((asDouble(addons[i]['stock'])).round() <= 0)
                        const Padding(
                          padding: EdgeInsets.only(left: 6),
                          child: Text(
                            'غير متوفر',
                            style: TextStyle(
                              fontFamily: 'Tajawal',
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: ChzColors.redLight,
                            ),
                          ),
                        ),
                      const SizedBox(width: 8),
                      Text(
                        '${formatInt(asDouble(addons[i]['price']))} ر.ي',
                        style: const TextStyle(
                          fontFamily: 'Tajawal',
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: ChzColors.amberLight,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
      if (desc.isEmpty &&
          _colors.isEmpty &&
          !hasVariants &&
          features.isEmpty &&
          specs.isEmpty &&
          addons.isEmpty)
        const Padding(
          padding: EdgeInsets.only(top: 18),
          child: Text(
            'لم تُضف تفاصيل أو مواصفات بعد — أكمل بيانات المنتج لتظهر هنا.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 11.5,
              color: ChzColors.violet,
              height: 1.5,
            ),
          ),
        ),
      const SizedBox(height: 14),
      const Text(
        'هذه معاينة تقريبية لما يظهر للعميل في المتجر.',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontFamily: 'Tajawal',
          fontSize: 10.5,
          color: Color(0xFF8B7BAA),
        ),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
  }

  Widget _buildGallery(bool flashActive, int? discount, bool featured) {
    if (_images.isEmpty) {
      return Container(
        height: 190,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF1E1540), Color(0xFF130F2B)],
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: ChzColors.border),
        ),
        alignment: Alignment.center,
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.add_photo_alternate_outlined, size: 38, color: ChzColors.violet),
            SizedBox(height: 8),
            Text(
              'لا توجد صور للمنتج بعد',
              style: TextStyle(
                fontFamily: 'Tajawal',
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: ChzColors.violet,
              ),
            ),
          ],
        ),
      );
    }

    final currentUrl = _currentUrl();
    final currentColor = _colorForUrl(currentUrl);
    final pageIndex = _page.clamp(0, _images.length - 1);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: AspectRatio(
            aspectRatio: 16 / 10,
            child: Stack(
              fit: StackFit.expand,
              children: [
                PageView.builder(
                  controller: _pageCtrl,
                  itemCount: _images.length,
                  onPageChanged: (i) => setState(() => _page = i),
                  itemBuilder: (context, i) {
                    final url = _images[i];
                    return _memoryOrNetwork(url, widget.localBytes[url]);
                  },
                ),
                Positioned(
                  top: 8,
                  left: 8,
                  right: 58,
                  child: Wrap(
                    spacing: 5,
                    runSpacing: 4,
                    children: [
                      if (discount != null)
                        _Pill(
                          text: 'خصم $discount%',
                          color: Colors.white,
                          background: ChzColors.red,
                        ),
                      if (flashActive)
                        _Pill(
                          text: '⚡ عرض سريع',
                          color: Colors.white,
                          background: const Color(0xCC7C3AED),
                        ),
                      if (featured)
                        _Pill(
                          text: '⭐ مميز',
                          color: const Color(0xFF3B1A00),
                          background: ChzColors.amberLight,
                        ),
                    ],
                  ),
                ),
                if (_images.length > 1)
                  Positioned(
                    top: 8,
                    right: 8,
                    child: _Pill(
                      text: '${pageIndex + 1} / ${_images.length}',
                      color: Colors.white,
                      background: const Color(0xB30A0825),
                    ),
                  ),
                if (currentColor != null)
                  Positioned(
                    left: 8,
                    bottom: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                      decoration: BoxDecoration(
                        color: const Color(0xCC0A0825),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              color: colorFromHex(currentColor.hex),
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white70, width: 1),
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            currentColor.name,
                            style: const TextStyle(
                              fontFamily: 'Tajawal',
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (_images.length > 1) ...[
          const SizedBox(height: 8),
          SizedBox(
            height: 54,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _images.length,
              separatorBuilder: (_, __) => const SizedBox(width: 7),
              itemBuilder: (context, i) {
                final url = _images[i];
                final selected = i == pageIndex;
                return GestureDetector(
                  onTap: () => _goToImage(url),
                  child: Container(
                    width: 66,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: selected ? ChzColors.pink : ChzColors.border,
                        width: selected ? 2 : 1,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: _memoryOrNetwork(url, widget.localBytes[url]),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildFlashBanner(Map<String, dynamic> d, double flashYer, double priceYer) {
    final limitRaw = d['flashStock'];
    final limit = limitRaw == null || limitRaw.toString().trim().isEmpty
        ? null
        : asDouble(limitRaw).round();
    final end = parseProductDate(d['flashEndsAt']);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFBE185D), Color(0xFF6D28D9)],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0x66F9A8D4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.bolt_rounded, color: Colors.white, size: 24),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'عرض سريع لفترة محدودة',
                  style: TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  flashYer < priceYer
                      ? 'فقط ${formatInt(flashYer)} ر.ي بدلاً من ${formatInt(priceYer)} ر.ي'
                      : 'سعر العرض: ${formatInt(flashYer)} ر.ي',
                  style: const TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFFFEF3C7),
                  ),
                ),
                if ((limit != null && limit > 0) || end != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    [
                      if (limit != null && limit > 0) 'الكمية: $limit',
                      if (end != null) 'ينتهي: ${formatProductDateTime(end)}',
                    ].join('  ·  '),
                    style: const TextStyle(
                      fontFamily: 'Tajawal',
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFFFBCFE8),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildColorChip(ProductColorItem c) {
    final current = _currentUrl();
    final selected = c.imageUrl.isNotEmpty && c.imageUrl == current;
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: c.imageUrl.isNotEmpty ? () => _goToImage(c.imageUrl) : null,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? const Color(0x337C3AED) : const Color(0x590D0A24),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? ChzColors.pink : ChzColors.border,
            width: selected ? 1.4 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 15,
              height: 15,
              decoration: BoxDecoration(
                color: colorFromHex(c.hex),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white60, width: 1),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              c.name,
              style: const TextStyle(
                fontFamily: 'Tajawal',
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _variantGroup(String label, List<String> values) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _subLabel(label),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [for (final v in values) _VariantChip(label: v)],
          ),
        ],
      ),
    );
  }

  Widget _subLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Text(
        text,
        style: const TextStyle(
          fontFamily: 'Tajawal',
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: ChzColors.violet,
        ),
      ),
    );
  }

  static List<String> _stringList(dynamic raw) {
    final out = <String>[];
    for (final x in asList(raw)) {
      final t = x == null ? '' : x.toString().trim();
      if (t.isNotEmpty && !out.contains(t)) out.add(t);
    }
    return out;
  }

  static String _fmtNum(num v) {
    if (v == v.roundToDouble()) return formatInt(v.round());
    return v.toStringAsFixed(2);
  }
}

class _PreviewSection extends StatelessWidget {
  const _PreviewSection({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF171033), Color(0xFF110D27)],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ChzColors.borderSoft),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 12.5,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.text,
    required this.color,
    required this.background,
  });

  final String text;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: 'Tajawal',
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: color,
          height: 1.25,
        ),
      ),
    );
  }
}

class _VariantChip extends StatelessWidget {
  const _VariantChip({required this.label, this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final child = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0x590D0A24),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: ChzColors.border),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontFamily: 'Tajawal',
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    );
    if (onTap == null) return child;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: child,
    );
  }
}
