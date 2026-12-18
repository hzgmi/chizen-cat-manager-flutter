import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/format.dart';
import '../../data/cat_cats.dart';
import '../../data/models.dart';
import '../../state/cat_controller.dart';
import '../../widgets/common.dart';
import '../../widgets/wa_feedback.dart';
import '../more/more_widgets.dart';

String itemsStatusSummary(List<CatItemRef> refs) {
  final ok = refs.where((r) => r.status == 'ok').length;
  final no = refs.where((r) => r.status == 'no').length;
  final pending = refs.length - ok - no;
  return '✅ $ok · ❌ $no · ⏳ $pending';
}

String itemStatusLabel(String status) {
  switch (status) {
    case 'ok':
      return '✅ متوفر';
    case 'no':
      return '❌ غير متوفر';
    default:
      return '⏳ قيد المراجعة';
  }
}

String itemStatusTone(String status) {
  switch (status) {
    case 'ok':
      return 'green';
    case 'no':
      return 'red';
    default:
      return 'amber';
  }
}

class OrderListCard extends StatelessWidget {
  const OrderListCard({super.key, required this.order});

  final OrderRecord order;

  @override
  Widget build(BuildContext context) {
    final c = CatScope.of(context);
    final card = c.cardOf(order);
    final refs = c.orderItemsOf(order);
    final total = orderTotalValue(order.data);
    final name = orderCustomerName(order.data);
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          gradient: ChzColors.darkGradient,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: ChzColors.border),
        ),
        child: InkWell(
          onTap: () => showOrderDetail(context, order.id),
          child: Padding(
            padding: const EdgeInsets.all(13),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        gradient: ChzColors.brandGradient,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        initialOf(name),
                        style: const TextStyle(
                          fontFamily: 'Tajawal',
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Tajawal',
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '#${last6(order.id)} · ${formatDateTime(order.createdAt)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Tajawal',
                              fontSize: 11,
                              color: ChzColors.violet,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    ToneBadge(label: card.label, tone: card.tone, fontSize: 10.5),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ToneBadge(
                      label: '💰 ${formatInt(total)} ر.س',
                      tone: 'violet',
                    ),
                    ToneBadge(
                      label: '🧾 أصناف قسمك: ${refs.length}',
                      tone: 'blue',
                    ),
                    if (refs.isNotEmpty)
                      ToneBadge(
                        label: itemsStatusSummary(refs),
                        tone: refs.any((r) => r.status == 'no')
                            ? 'red'
                            : (refs.every((r) => r.status == 'ok')
                                ? 'green'
                                : 'amber'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class OrdersView extends StatefulWidget {
  const OrdersView({super.key});

  @override
  State<OrdersView> createState() => _OrdersViewState();
}

class _OrdersViewState extends State<OrdersView> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  String _filter = 'all';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendBulk(CatController c, String key) async {
    final r = await c.sendBulkToSupplier(key);
    if (!mounted) return;
    await showCatOpResult(context, r);
  }

  Future<void> _openBulkDialog(CatController c) async {
    final groups = c.bulkSupplierGroups();
    await showChzDialog<void>(
      context,
      title: '📤 إرسال جماعي للموردين',
      maxWidth: 560,
      child: groups.isEmpty
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: EmptyState(
                icon: '🏪',
                text: 'لا توجد طلبات معلقة بأصناف موردين للإرسال',
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'تجميع أصناف المورد من كل الطلبات المعلقة وإرسالها برسالة واتساب واحدة.',
                  style: TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 12,
                    color: ChzColors.violetSoft,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 10),
                for (final g in groups) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0x660A0825),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: ChzColors.border),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                g.supplier.displayName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: 'Tajawal',
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${g.orderItems.length} طلب · ${g.itemCount} صنف${g.supplier.phone.trim().isEmpty ? ' · بدون رقم واتساب' : ' · ${g.supplier.phone}'}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: 'Tajawal',
                                  fontSize: 11,
                                  color: ChzColors.violet,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        GradientButton(
                          label: '📱 إرسال',
                          fontSize: 11.5,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                          gradient: ChzColors.greenGradient,
                          onPressed: g.supplier.phone.trim().isEmpty
                              ? null
                              : () => _sendBulk(c, g.key),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = CatScope.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < 700;
    final pad = compact ? 14.0 : 22.0;
    final q = _query.trim().toLowerCase();

    final counts = <String, int>{
      'all': c.orders.length,
      'pending': 0,
      'approved': 0,
      'rejected': 0,
    };
    for (final o in c.orders) {
      final card = c.cardOf(o).card;
      counts[card] = (counts[card] ?? 0) + 1;
    }

    final filtered = c.orders.where((o) {
      final card = c.cardOf(o).card;
      if (_filter != 'all' && card != _filter) return false;
      if (q.isEmpty) return true;
      final refs = c.orderItemsOf(o);
      final hay = <String>[
        o.id,
        orderCustomerName(o.data),
        orderPhoneNumber(o.data),
        orderRawStatus(o.data),
        for (final r in refs) ...<String>[
          asString(r.raw['name']),
          asString(r.raw['brand']),
        ],
      ].join(' ').toLowerCase();
      return hay.contains(q);
    }).toList();

    final bulkCount = c.bulkSupplierGroups().length;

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
                    '📦 طلبات قسمي',
                    style: TextStyle(
                      fontFamily: 'Tajawal',
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'قسم ${c.catName} — اضغط على الطلب لعرض أصنافك وتأكيد التوفر',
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
              label: bulkCount > 0 ? '📤 إرسال جماعي ($bulkCount)' : '📤 إرسال جماعي',
              fontSize: 11.5,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              gradient: const LinearGradient(
                colors: [Color(0xFF0EA5E9), Color(0xFF2563EB)],
              ),
              onPressed: () => _openBulkDialog(c),
            ),
          ],
        ),
        const SizedBox(height: 12),
        MoreSearchField(
          controller: _searchCtrl,
          hint: 'بحث برقم الطلب، اسم العميل، الهاتف أو الصنف...',
          onChanged: (v) => setState(() => _query = v),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final entry in <MapEntry<String, String>>[
                const MapEntry('all', 'الكل'),
                const MapEntry('pending', '⏳ قيد الانتظار'),
                const MapEntry('approved', '✅ مؤكدة'),
                const MapEntry('rejected', '❌ مرفوضة'),
              ]) ...[
                ChipPill(
                  label: '${entry.value} (${counts[entry.key] ?? 0})',
                  active: _filter == entry.key,
                  onTap: () => setState(() => _filter = entry.key),
                ),
                const SizedBox(width: 7),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (filtered.isEmpty)
          const ChzCard(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: EmptyState(
              icon: '📭',
              text: 'لا توجد طلبات مطابقة',
            ),
          )
        else
          for (final o in filtered) ...[
            OrderListCard(order: o),
            const SizedBox(height: 10),
          ],
        if (c.hasMoreOrders) ...[
          const SizedBox(height: 4),
          GradientButton(
            label: c.loadingMoreOrders
                ? 'جاري تحميل المزيد...'
                : '⬇️ تحميل طلبات أقدم',
            icon: Icons.expand_more_rounded,
            expand: true,
            busy: c.loadingMoreOrders,
            elevated: false,
            gradient: const LinearGradient(
              colors: [Color(0xFF251A4A), Color(0xFF1A1230)],
            ),
            onPressed: c.loadingMoreOrders
                ? null
                : () async {
                    final err = await c.loadMoreOrders();
                    if (!context.mounted) return;
                    if (err != null) {
                      showChzSnack(context, '❌ $err', error: true);
                    }
                  },
          ),
        ],
      ],
    );
  }
}

Future<void> showOrderDetail(BuildContext context, String orderId) {
  return showChzDialog<void>(
    context,
    title: 'تفاصيل الطلب #${last6(orderId)}',
    maxWidth: 760,
    child: OrderDetailBody(orderId: orderId),
  );
}

class OrderDetailBody extends StatelessWidget {
  const OrderDetailBody({super.key, required this.orderId});

  final String orderId;

  Future<void> _approve(BuildContext context) async {
    final c = CatScope.read(context);
    final ok = await showConfirmDialog(
      context,
      title: '✅ تأكيد منتجات قسمك',
      message: 'تأكيد توفر منتجات قسمك في الطلب $orderId؟',
      confirmLabel: 'تأكيد',
    );
    if (!ok || !context.mounted) return;
    final r = await c.approveOrder(orderId);
    if (!context.mounted) return;
    await showCatOpResult(context, r);
  }

  Future<void> _reset(BuildContext context) async {
    final c = CatScope.read(context);
    final ok = await showConfirmDialog(
      context,
      title: '🔄 إرجاع قسمك للانتظار',
      message: 'إرجاع منتجات قسمك في الطلب $orderId إلى الانتظار؟',
      confirmLabel: 'إرجاع',
    );
    if (!ok || !context.mounted) return;
    final r = await c.resetOrder(orderId);
    if (!context.mounted) return;
    await showCatOpResult(context, r);
  }

  Future<void> _reject(BuildContext context) async {
    final c = CatScope.read(context);
    final reason = await showTextPrompt(
      context,
      title: '❌ رفض الطلب',
      label: 'سبب الرفض (اختياري)',
      hint: 'سبب رفض الطلب',
      required: false,
      maxLines: 2,
    );
    if (reason == null || !context.mounted) return;
    final r = await c.rejectOrder(orderId, reason: reason);
    if (!context.mounted) return;
    await showCatOpResult(context, r);
  }

  Future<void> _notifyCustomer(BuildContext context) async {
    final c = CatScope.read(context);
    final r = await c.notifyCustomerUnavailable(orderId);
    if (!context.mounted) return;
    await showCatOpResult(context, r);
  }

  Future<void> _sendSupplier(BuildContext context, String key) async {
    final c = CatScope.read(context);
    final r = await c.sendToSupplier(orderId, key);
    if (!context.mounted) return;
    await showCatOpResult(context, r);
  }

  Future<void> _toggleItem(
    BuildContext context,
    CatController c,
    CatItemRef ref,
  ) async {
    if (c.isBusy('order:$orderId')) return;
    final r = await c.toggleItemStatus(orderId, ref);
    if (!context.mounted) return;
    if (!r.isOk) showChzSnack(context, '❌ ${r.error}', error: true);
  }

  Widget _infoRow(String label, String value, {bool ltr = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: Text(
              label,
              style: const TextStyle(
                fontFamily: 'Tajawal',
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: ChzColors.violet,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textDirection: ltr ? TextDirection.ltr : TextDirection.rtl,
              style: const TextStyle(
                fontFamily: 'Tajawal',
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: Colors.white,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = CatScope.of(context);
    final o = c.orderById(orderId);
    if (o == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 18),
        child: EmptyState(
          icon: '📭',
          text: 'الطلب غير موجود أو لم يعد متاحاً',
        ),
      );
    }
    final d = o.data;
    final card = c.cardOf(o);
    final refs = c.orderItemsOf(o);
    final pById = c.productsById;
    final allKeys = allCategoryKeys(d);
    var mineKeys = myCategoryKeys(d, c.myCat);
    if (mineKeys.isEmpty && allKeys.isEmpty) {
      mineKeys = derivedCategoryGroups(d, pById)
          .keys
          .where((k) => sameCatGroup(k, c.myCat))
          .toList();
    }
    final anyConfirmed = mineKeys.any((k) => categoryConfirmed(d, k));
    final allConfirmed =
        mineKeys.isNotEmpty && mineKeys.every((k) => categoryConfirmed(d, k));
    final rejected = card.card == 'rejected';
    final noItems = refs.where((r) => r.status == 'no').toList();
    final groups = c.supplierGroupsOf(o);
    final subtotal =
        refs.fold<double>(0, (sum, r) => sum + r.orderItem.subtotal);
    final total = orderTotalValue(d);
    final address = o.address;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ToneBadge(label: card.label, tone: card.tone, fontSize: 11),
            ToneBadge(
              label: '#${last6(o.id)}',
              tone: 'violet',
              fontSize: 11,
            ),
            ToneBadge(
              label: formatDateTime(o.createdAt),
              tone: 'blue',
              fontSize: 11,
            ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0x660A0825),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: ChzColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _infoRow('👤 العميل', orderCustomerName(d)),
              _infoRow(
                '📱 الهاتف',
                orderPhoneNumber(d).trim().isEmpty
                    ? '—'
                    : orderPhoneNumber(d),
                ltr: true,
              ),
              if (address.trim().isNotEmpty) _infoRow('📍 العنوان', address),
              _infoRow(
                '💳 الدفع',
                o.paymentLabel.trim().isEmpty ? '—' : o.paymentLabel,
              ),
              _infoRow('💰 إجمالي الطلب', '${formatInt(total)} ر.س'),
              _infoRow(
                '🧾 إجمالي أصناف قسمي',
                '${formatInt(subtotal)} ر.س',
              ),
            ],
          ),
        ),
        if (rejected) ...[
          const SizedBox(height: 10),
          InlineError(
            text:
                'تم رفض هذا الطلب${asString(d['rejectReason']).trim().isEmpty ? '' : ' — السبب: ${asString(d['rejectReason']).trim()}'}',
          ),
        ],
        const SizedBox(height: 14),
        SectionTitle('🧾 أصناف قسم ${c.catName} (${refs.length})'),
        const SizedBox(height: 8),
        if (refs.isEmpty)
          const EmptyState(
            icon: '📦',
            text: 'لا توجد أصناف تتبع قسمك في هذا الطلب',
          )
        else ...[
          const Text(
            'اضغط على الصنف لتغيير حالته: ⏳ قيد المراجعة ← ✅ متوفر ← ❌ غير متوفر',
            style: TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 11,
              color: ChzColors.violet,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 8),
          for (final ref in refs) ...[
            _ItemTile(
              ref: ref,
              enabled: !rejected,
              onTap: () => _toggleItem(context, c, ref),
            ),
            const SizedBox(height: 8),
          ],
        ],
        if (groups.isNotEmpty) ...[
          const SizedBox(height: 10),
          const SectionTitle('🏪 إرسال الأصناف للموردين'),
          const SizedBox(height: 8),
          for (final g in groups) ...[
            Container(
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: const Color(0x660A0825),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: ChzColors.border),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          g.supplier.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Tajawal',
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${g.itemCount} صنف${g.supplier.phone.trim().isEmpty ? ' · بدون رقم واتساب' : ' · ${g.supplier.phone}'}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Tajawal',
                            fontSize: 11,
                            color: ChzColors.violet,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  GradientButton(
                    label: '📱 إرسال للمورد',
                    fontSize: 11.5,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    gradient: ChzColors.greenGradient,
                    onPressed: g.supplier.phone.trim().isEmpty
                        ? null
                        : () => _sendSupplier(context, g.key),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
        ],
        const SizedBox(height: 12),
        if (!rejected && refs.isNotEmpty) ...[
          if (!allConfirmed)
            GradientButton(
              label: '✅ تأكيد توفر منتجات قسمي',
              icon: Icons.check_circle_outline_rounded,
              gradient: ChzColors.greenGradient,
              expand: true,
              onPressed: () => _approve(context),
            ),
          if (anyConfirmed) ...[
            const SizedBox(height: 8),
            GradientButton(
              label: '🔄 إرجاع قسمي للانتظار',
              icon: Icons.undo_rounded,
              expand: true,
              elevated: false,
              gradient: const LinearGradient(
                colors: [Color(0xFF92400E), Color(0xFF78350F)],
              ),
              onPressed: () => _reset(context),
            ),
          ],
          if (noItems.isNotEmpty) ...[
            const SizedBox(height: 8),
            GradientButton(
              label: '📱 إبلاغ العميل بالأصناف غير المتوفرة (${noItems.length})',
              icon: Icons.chat_rounded,
              expand: true,
              gradient: const LinearGradient(
                colors: [Color(0xFF0EA5E9), Color(0xFF2563EB)],
              ),
              onPressed: () => _notifyCustomer(context),
            ),
          ],
          const SizedBox(height: 8),
          GradientButton(
            label: '❌ رفض الطلب',
            icon: Icons.cancel_outlined,
            gradient: ChzColors.redGradient,
            expand: true,
            elevated: false,
            onPressed: () => _reject(context),
          ),
        ],
      ],
    );
  }
}

class _ItemTile extends StatelessWidget {
  const _ItemTile({
    required this.ref,
    required this.enabled,
    required this.onTap,
  });

  final CatItemRef ref;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final raw = ref.raw;
    final status = ref.status;
    final name = asString(raw['name']).trim().isEmpty
        ? 'منتج'
        : asString(raw['name']).trim();
    final brand = asString(raw['brand']).trim();
    final qty = ref.orderItem.qty;
    final price = ref.orderItem.price;
    final subtotal = ref.orderItem.subtotal;
    final specs = itemSpecsText(raw);
    final img = ref.orderItem.img;
    final borderColor = status == 'ok'
        ? const Color(0x6622C55E)
        : (status == 'no'
            ? const Color(0x66EF4444)
            : const Color(0x55F59E0B));
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          color: const Color(0x660A0825),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor),
        ),
        child: InkWell(
          onTap: enabled ? onTap : null,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (img.trim().isNotEmpty) ...[
                  ChzImage(url: img, width: 46, height: 46, radius: 9),
                  const SizedBox(width: 9),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Tajawal',
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      if (brand.isNotEmpty || specs.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          [
                            if (brand.isNotEmpty) brand,
                            if (specs.isNotEmpty) specs,
                          ].join(' · '),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Tajawal',
                            fontSize: 11,
                            color: ChzColors.violetSoft,
                            height: 1.45,
                          ),
                        ),
                      ],
                      const SizedBox(height: 5),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'الكمية: $qty',
                            style: const TextStyle(
                              fontFamily: 'Tajawal',
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: ChzColors.violet,
                            ),
                          ),
                          Text(
                            '${formatInt(price)} × $qty = ${formatInt(subtotal)} ر.س',
                            style: const TextStyle(
                              fontFamily: 'Tajawal',
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: ChzColors.blueLight,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    ToneBadge(
                      label: itemStatusLabel(status),
                      tone: itemStatusTone(status),
                      fontSize: 10.5,
                    ),
                    if (enabled) ...[
                      const SizedBox(height: 5),
                      const Icon(
                        Icons.touch_app_rounded,
                        size: 15,
                        color: ChzColors.violet,
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
