import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/format.dart';
import '../../data/cat_cats.dart';
import '../../data/models.dart';
import '../../state/cat_controller.dart';
import '../../widgets/common.dart';
import '../orders/orders_view.dart';

class HomeView extends StatelessWidget {
  const HomeView({super.key, required this.onOpenOrders});

  final VoidCallback onOpenOrders;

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
    for (final o in orders) {
      final card = c.cardOf(o).card;
      if (card == 'pending') pending++;
      if (card == 'approved') {
        approved++;
        final t = orderTotalValue(o.data);
        revenue += t;
        if (_isToday(o.createdAt)) todayRevenue += t;
      }
      if (card == 'rejected') rejected++;
      if (_isToday(o.createdAt)) todayOrders++;
    }
    final pendingList = c.pendingOrders;
    final recent = orders.take(6).toList();
    final products = c.myProducts;
    final activeProducts = products.where((p) => p.data['active'] != false).length;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(pad, 4, pad, 28),
      children: [
        ChzCard(
          padding: EdgeInsets.all(compact ? 14 : 18),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: ChzColors.brandGradient,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Text('🏷️', style: TextStyle(fontSize: 24)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'قسم ${c.catName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'مرحباً ${c.me?.name ?? ''} — إدارة طلبات ومنتجات قسمك من مكان واحد',
                      style: const TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 12,
                        color: ChzColors.violetSoft,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        ResponsiveGrid(
          minItemWidth: 150,
          maxColumns: 5,
          children: [
            KpiCard(
              icon: '⏳',
              value: formatInt(pending),
              label: 'طلبات قيد الانتظار',
              trend: 'تحتاج تأكيدك',
              accent: ChzColors.amber,
              accent2: ChzColors.amberLight,
              valueColor: ChzColors.amberLight,
            ),
            KpiCard(
              icon: '✅',
              value: formatInt(approved),
              label: 'طلبات مؤكدة',
              trend: 'جاهزة للتنفيذ',
              accent: ChzColors.green,
              accent2: ChzColors.greenLight,
              valueColor: ChzColors.greenLight,
            ),
            KpiCard(
              icon: '❌',
              value: formatInt(rejected),
              label: 'طلبات مرفوضة',
              trend: 'مرفوضة من قسمك',
              accent: ChzColors.red,
              accent2: ChzColors.redLight,
              valueColor: ChzColors.redLight,
            ),
            KpiCard(
              icon: '💰',
              value: formatInt(revenue),
              label: 'إيرادات الطلبات المؤكدة (ر.س)',
              trend: 'اليوم: ${formatInt(todayRevenue)} ر.س',
              accent: ChzColors.blue,
              accent2: ChzColors.blueLight,
              valueColor: ChzColors.blueLight,
            ),
            KpiCard(
              icon: '🛍️',
              value: '${formatInt(activeProducts)} / ${formatInt(products.length)}',
              label: 'منتجات قسمك (نشطة / الكل)',
              trend: 'طلبات اليوم: ${formatInt(todayOrders)}',
              accent: ChzColors.purple,
              accent2: ChzColors.pink,
            ),
          ],
        ),
        const SizedBox(height: 18),
        SectionTitle(
          '⏳ طلبات تحتاج تأكيدك (${formatInt(pending)})',
          trailing: TextButton(
            onPressed: onOpenOrders,
            child: const Text(
              'عرض كل الطلبات',
              style: TextStyle(
                fontFamily: 'Tajawal',
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: ChzColors.violet,
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        if (pendingList.isEmpty)
          const ChzCard(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: EmptyState(
              icon: '✅',
              text: 'لا توجد طلبات بانتظار التأكيد حالياً',
            ),
          )
        else
          for (final o in pendingList.take(5)) ...[
            OrderListCard(order: o),
            const SizedBox(height: 10),
          ],
        const SizedBox(height: 14),
        const SectionTitle('🕒 أحدث الطلبات'),
        const SizedBox(height: 10),
        if (recent.isEmpty)
          const ChzCard(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: EmptyState(
              icon: '📭',
              text: 'لا توجد طلبات لقسمك بعد',
            ),
          )
        else
          for (final o in recent) ...[
            OrderListCard(order: o),
            const SizedBox(height: 10),
          ],
      ],
    );
  }
}
