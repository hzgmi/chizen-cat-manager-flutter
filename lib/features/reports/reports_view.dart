import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/format.dart';
import '../../data/cat_cats.dart';
import '../../data/models.dart';
import '../../state/cat_controller.dart';
import '../../widgets/common.dart';

class _TopProduct {
  _TopProduct(this.name, {this.brand = ''});
  final String name;
  final String brand;
  final Set<String> orderIds = <String>{};
  int qty = 0;
  double revenue = 0;
}

class ReportsView extends StatelessWidget {
  const ReportsView({super.key});

  bool _isToday(DateTime? d) {
    if (d == null) return false;
    final l = d.toLocal();
    final now = DateTime.now();
    return l.year == now.year && l.month == now.month && l.day == now.day;
  }

  @override
  Widget build(BuildContext context) {
    final c = CatScope.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < 700;
    final pad = compact ? 14.0 : 22.0;

    final orders = c.orders;
    var pending = 0;
    var approved = 0;
    var rejected = 0;
    var revenue = 0.0;
    var todayRevenue = 0.0;
    var todayOrders = 0;
    var totalItems = 0;
    final statusCounts = <String, int>{};
    final topMap = <String, _TopProduct>{};

    for (final o in orders) {
      final card = c.cardOf(o).card;
      final status = orderRawStatus(o.data);
      statusCounts[status] = (statusCounts[status] ?? 0) + 1;
      if (card == 'pending') pending++;
      if (card == 'approved') {
        approved++;
        final t = orderTotalValue(o.data);
        revenue += t;
        if (_isToday(o.createdAt)) todayRevenue += t;
      }
      if (card == 'rejected') rejected++;
      if (_isToday(o.createdAt)) todayOrders++;

      if (card == 'rejected') continue;
      for (final ref in c.orderItemsOf(o)) {
        totalItems += ref.orderItem.qty;
        final raw = ref.raw;
        final name = asString(raw['name']).trim().isEmpty
            ? 'منتج'
            : asString(raw['name']).trim();
        final brand = asString(raw['brand']).trim();
        final pid = ref.orderItem.productId.trim();
        final key = pid.isNotEmpty ? 'p:$pid' : 'n:$name|$brand';
        final tp = topMap.putIfAbsent(key, () => _TopProduct(name, brand: brand));
        tp.orderIds.add(o.id);
        tp.qty += ref.orderItem.qty;
        tp.revenue += ref.orderItem.subtotal;
      }
    }

    final top = topMap.values.toList()
      ..sort((a, b) => b.qty != a.qty ? b.qty.compareTo(a.qty) : b.revenue.compareTo(a.revenue));
    final shownTop = top.take(10).toList();
    final maxQty = shownTop.isEmpty ? 1 : shownTop.first.qty;
    final statusEntries = statusCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final products = c.myProducts;
    final activeProducts = products.where((p) => p.data['active'] != false).length;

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
                    '📊 التقارير',
                    style: TextStyle(
                      fontFamily: 'Tajawal',
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'إحصائيات قسم ${c.catName} من الطلبات المحمّلة (${orders.length} طلب)',
                    style: const TextStyle(
                      fontFamily: 'Tajawal',
                      fontSize: 11.5,
                      color: ChzColors.violet,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ResponsiveGrid(
          minItemWidth: 150,
          maxColumns: 4,
          children: [
            KpiCard(
              icon: '📦',
              value: formatInt(orders.length),
              label: 'إجمالي الطلبات',
              trend: 'طلبات اليوم: ${formatInt(todayOrders)}',
              accent: ChzColors.purple,
              accent2: ChzColors.pink,
            ),
            KpiCard(
              icon: '⏳',
              value: formatInt(pending),
              label: 'طلبات قيد الانتظار',
              trend: 'تحتاج تأكيد قسمك',
              accent: ChzColors.amber,
              accent2: ChzColors.amberLight,
              valueColor: ChzColors.amberLight,
            ),
            KpiCard(
              icon: '✅',
              value: formatInt(approved),
              label: 'طلبات مؤكدة',
              trend: 'نسبة التأكيد: ${orders.isEmpty ? 0 : ((approved / orders.length) * 100).round()}%',
              accent: ChzColors.green,
              accent2: ChzColors.greenLight,
              valueColor: ChzColors.greenLight,
            ),
            KpiCard(
              icon: '❌',
              value: formatInt(rejected),
              label: 'طلبات مرفوضة',
              trend: 'نسبة الرفض: ${orders.isEmpty ? 0 : ((rejected / orders.length) * 100).round()}%',
              accent: ChzColors.red,
              accent2: ChzColors.redLight,
              valueColor: ChzColors.redLight,
            ),
            KpiCard(
              icon: '💰',
              value: '${formatInt(revenue)} ر.س',
              label: 'إجمالي إيرادات الطلبات المؤكدة',
              trend: 'اليوم: ${formatInt(todayRevenue)} ر.س',
              accent: ChzColors.blue,
              accent2: ChzColors.blueLight,
              valueColor: ChzColors.blueLight,
            ),
            KpiCard(
              icon: '🧾',
              value: formatInt(totalItems),
              label: 'قطع مطلوبة (غير المرفوضة)',
              trend: 'متوسط ${orders.isEmpty ? 0 : (totalItems / orders.length).toStringAsFixed(1)} قطعة/طلب',
              accent: ChzColors.cyan,
              accent2: ChzColors.blueLight,
            ),
            KpiCard(
              icon: '🛍️',
              value: '${formatInt(activeProducts)} / ${formatInt(products.length)}',
              label: 'منتجات القسم (نشطة / الكل)',
              trend: 'منتجات نشطة للبيع',
              accent: ChzColors.violet,
              accent2: ChzColors.violetSoft,
            ),
            KpiCard(
              icon: '📱',
              value: formatInt(c.notifications.length),
              label: 'إشعارات القسم',
              trend: 'غير المقروء: ${formatInt(c.unreadNotifications)}',
              accent: ChzColors.pink,
              accent2: ChzColors.purple,
            ),
          ],
        ),
        const SizedBox(height: 18),
        const SectionTitle('🏆 الأكثر طلباً في قسمك (حسب الكمية)'),
        const SizedBox(height: 10),
        if (shownTop.isEmpty)
          const ChzCard(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: EmptyState(icon: '📊', text: 'لا توجد أصناف ضمن طلبات قسمك بعد'),
          )
        else
          ChzCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                for (var i = 0; i < shownTop.length; i++) ...[
                  Builder(
                    builder: (context) {
                      final tp = shownTop[i];
                      final ratio = maxQty <= 0 ? 0.0 : (tp.qty / maxQty).clamp(0.0, 1.0);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 24,
                                  height: 24,
                                  alignment: Alignment.center,
                                  decoration: const BoxDecoration(
                                    gradient: ChzColors.brandGradient,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Text(
                                    '${i + 1}',
                                    style: const TextStyle(
                                      fontFamily: 'Tajawal',
                                      fontSize: 11,
                                      fontWeight: FontWeight.w900,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    tp.brand.isEmpty
                                        ? tp.name
                                        : '${tp.name} · ${tp.brand}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontFamily: 'Tajawal',
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '${formatInt(tp.qty)} قطعة',
                                  style: const TextStyle(
                                    fontFamily: 'Tajawal',
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    color: ChzColors.greenLight,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: ratio.toDouble(),
                                minHeight: 7,
                                backgroundColor: const Color(0x339B4DFF),
                                color: ChzColors.purple,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${formatInt(tp.revenue)} ر.س · ${tp.orderIds.length} طلب',
                              style: const TextStyle(
                                fontFamily: 'Tajawal',
                                fontSize: 10.5,
                                color: ChzColors.violet,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        const SizedBox(height: 14),
        const SectionTitle('📌 توزيع حالات الطلبات'),
        const SizedBox(height: 10),
        ChzCard(
          padding: const EdgeInsets.all(14),
          child: statusEntries.isEmpty
              ? const EmptyState(icon: '📭', text: 'لا توجد طلبات بعد')
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final e in statusEntries) ...[
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                e.key,
                                style: const TextStyle(
                                  fontFamily: 'Tajawal',
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: ChzColors.violetSoft,
                                ),
                              ),
                            ),
                            ToneBadge(
                              label: '${formatInt(e.value)} طلب',
                              tone: 'violet',
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}
