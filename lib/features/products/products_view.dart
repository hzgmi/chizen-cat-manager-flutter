import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../state/cat_controller.dart';
import '../../widgets/common.dart';
import '../more/more_widgets.dart';
import 'product_form.dart';
import 'product_helpers.dart';
import 'product_preview.dart';

Future<void> _openProductForm(
  BuildContext context, {
  ProductRecord? existing,
}) async {
  final c = CatScope.read(context);
  await showChzDialog<void>(
    context,
    title: existing == null ? '➕ إضافة منتج' : '✏️ تعديل المنتج',
    maxWidth: 780,
    child: ProductForm(
      existing: existing,
      rates: c.rates,
      suppliers: c.suppliers,
      myCat: c.myCat,
      categoryNames: c.categoryNames,
    ),
  );
}

void _openPreview(BuildContext context, ProductRecord p) {
  final c = CatScope.read(context);
  showProductPreviewDialog(
    context,
    data: p.data,
    rates: c.rates,
    categoryLabel: c.catNameOf(p.category),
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
                  onPreview: () => _openPreview(context, p),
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
    required this.onPreview,
    required this.onEdit,
    required this.onDelete,
    required this.onToggle,
  });

  final ProductRecord product;
  final VoidCallback onPreview;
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
    final oldYer = productOldPriceYer(d, c.rates);
    final discount = productDiscountPercent(d, c.rates);
    final flashActive = productIsFlashActive(d);
    final flashYer = productFlashPriceYer(d, c.rates);
    final colors = productColors(d);
    final images = normalizeProductImages(d);
    final stockVal = asDouble(d['stock']);
    final stockTxt = asString(d['stock']).trim();
    final status = p.status;
    final brand = p.brand.trim();
    final subcat = asString(d['subcat']).trim();
    final sku = asString(d['sku']).trim();
    final saleType = asString(d['saleType']).trim();
    final hasDiscount = oldYer > priceYer && discount != null;

    final meta = <String>[
      if (brand.isNotEmpty) brand,
      c.catNameOf(p.category),
      if (subcat.isNotEmpty) subcat,
    ].join(' · ');

    return ChzCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── الصورة مع الشارات ──
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            child: AspectRatio(
              aspectRatio: 16 / 10,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  GestureDetector(
                    onTap: onPreview,
                    child: ChzImage(
                      url: p.mainImage,
                      width: double.infinity,
                      height: double.infinity,
                      radius: 0,
                    ),
                  ),
                  // تدرّج سفلي لتحسين قراءة الشارات
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 46,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              Colors.black.withValues(alpha: 0.55),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  // شارات علوية
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Wrap(
                      spacing: 5,
                      runSpacing: 5,
                      children: [
                        if (!active)
                          _tag(
                            '🚫 مخفي',
                            const Color(0xCC7F1D1D),
                          ),
                        if (discount != null && hasDiscount)
                          _tag(
                            'خصم $discount%',
                            const Color(0xFFDB2777),
                          ),
                        if (flashActive)
                          _tag('⚡ عرض سريع', const Color(0xFFD97706)),
                        if (moreTruthy(d['featured']))
                          _tag('⭐ مميز', const Color(0xFF7C3AED)),
                        if (moreTruthy(d['freeShip']))
                          _tag('🚚 شحن مجاني', const Color(0xFF059669)),
                      ],
                    ),
                  ),
                  // الصورة الرئيسية + العدد
                  if (images.length > 1)
                    Positioned(
                      top: 8,
                      left: 8,
                      child: _tag(
                        '🖼 ${images.length}',
                        Colors.black.withValues(alpha: 0.55),
                      ),
                    ),
                  // نقاط الألوان
                  if (colors.isNotEmpty)
                    Positioned(
                      left: 10,
                      bottom: 8,
                      child: Row(
                        children: [
                          for (final col in colors.take(6))
                            Tooltip(
                              message: col.name.isEmpty ? col.hex : col.name,
                              child: Container(
                                width: 15,
                                height: 15,
                                margin: const EdgeInsets.only(right: 4),
                                decoration: BoxDecoration(
                                  color: colorFromHex(col.hex),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.9),
                                    width: 1.4,
                                  ),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Colors.black38,
                                      blurRadius: 3,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  // زر معاينة سريع
                  Positioned(
                    right: 8,
                    bottom: 8,
                    child: Material(
                      color: Colors.black.withValues(alpha: 0.5),
                      shape: const CircleBorder(),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: onPreview,
                        child: const Padding(
                          padding: EdgeInsets.all(6),
                          child: Icon(
                            Icons.visibility_rounded,
                            size: 16,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // ── المحتوى ──
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 11, 12, 12),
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
                  meta,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 11,
                    color: ChzColors.violet,
                  ),
                ),
                if (sku.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    'SKU: $sku',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(
                      fontFamily: 'Tajawal',
                      fontSize: 9.5,
                      color: Color(0xFF8B7BAA),
                    ),
                  ),
                ],
                const SizedBox(height: 9),
                // السعر
                if (flashActive && flashYer > 0) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        formatMoney(flashYer),
                        style: const TextStyle(
                          fontFamily: 'Tajawal',
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                          color: ChzColors.amberLight,
                          height: 1.15,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 2),
                        child: Text(
                          'عرض سريع',
                          style: TextStyle(
                            fontFamily: 'Tajawal',
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: ChzColors.amberLight.withValues(alpha: 0.85),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'الأصلي: ${formatMoney(priceYer)}',
                    style: const TextStyle(
                      fontFamily: 'Tajawal',
                      fontSize: 10.5,
                      color: Color(0xFF9C8FC0),
                    ),
                  ),
                ] else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        formatMoney(priceYer),
                        style: const TextStyle(
                          fontFamily: 'Tajawal',
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                          color: ChzColors.greenLight,
                          height: 1.15,
                        ),
                      ),
                      if (hasDiscount) ...[
                        const SizedBox(width: 7),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 2),
                          child: Text(
                            formatMoney(oldYer),
                            style: const TextStyle(
                              fontFamily: 'Tajawal',
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF8B7BAA),
                              decoration: TextDecoration.lineThrough,
                              decorationColor: Color(0xFF8B7BAA),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 5,
                  runSpacing: 5,
                  children: [
                    ToneBadge(
                      label: active ? '✅ منشور' : '🚫 مخفي',
                      tone: active ? 'green' : 'red',
                      fontSize: 9.5,
                    ),
                    ToneBadge(
                      label: stockVal > 0
                          ? 'المخزون: ${stockTxt.isEmpty ? formatInt(stockVal) : stockTxt}'
                          : 'نفد المخزون',
                      tone: stockVal > 0 ? 'amber' : 'red',
                      fontSize: 9.5,
                    ),
                    if (saleType == 'box_only')
                      const ToneBadge(
                        label: '📦 كرتون فقط',
                        tone: 'violet',
                        fontSize: 9.5,
                      )
                    else if (saleType == 'box_and_piece')
                      const ToneBadge(
                        label: '📦 كرتون أو قطعة',
                        tone: 'violet',
                        fontSize: 9.5,
                      ),
                    if (status.isNotEmpty && status != 'live')
                      ToneBadge(label: status, tone: 'violet', fontSize: 9.5),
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
                          colors: [Color(0xFF3B2A6B), Color(0xFF251A4A)],
                        ),
                        onPressed: onEdit,
                      ),
                    ),
                    const SizedBox(width: 5),
                    ChzIconButton(
                      icon: Icons.visibility_rounded,
                      tooltip: 'معاينة كالعميل',
                      size: 34,
                      iconSize: 16,
                      onTap: onPreview,
                    ),
                    const SizedBox(width: 5),
                    ChzIconButton(
                      icon: active
                          ? Icons.visibility_off_rounded
                          : Icons.public_rounded,
                      tooltip: active ? 'إخفاء المنتج' : 'نشر المنتج',
                      size: 34,
                      iconSize: 16,
                      color: active ? ChzColors.amberLight : ChzColors.greenLight,
                      background: active
                          ? const Color(0x33F59E0B)
                          : const Color(0x3322C55E),
                      borderColor: active
                          ? const Color(0x55F59E0B)
                          : const Color(0x5522C55E),
                      onTap: onToggle,
                    ),
                    const SizedBox(width: 5),
                    ChzIconButton(
                      icon: Icons.delete_outline_rounded,
                      tooltip: 'حذف المنتج',
                      size: 34,
                      iconSize: 16,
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

  Widget _tag(String label, Color bg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(7),
        boxShadow: const [
          BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 1)),
        ],
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontFamily: 'Tajawal',
          fontSize: 9,
          fontWeight: FontWeight.w900,
          color: Colors.white,
          height: 1.2,
        ),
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
