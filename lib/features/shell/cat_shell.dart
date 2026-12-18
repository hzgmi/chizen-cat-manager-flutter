import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../state/cat_controller.dart';
import '../../widgets/common.dart';
import '../home/home_view.dart';
import '../notifications/notifications_view.dart';
import '../orders/orders_view.dart';
import '../products/products_view.dart';
import '../reports/reports_view.dart';
import '../settings/settings_view.dart';
import 'choose_category.dart';

enum CatTab {
  home,
  orders,
  products,
  addProduct,
  notifications,
  reports,
  settings,
  more,
}

class CatShell extends StatefulWidget {
  const CatShell({super.key});

  @override
  State<CatShell> createState() => _CatShellState();
}

class _CatShellState extends State<CatShell> {
  CatTab _tab = CatTab.home;

  void _go(CatTab tab) {
    if (_tab == tab) return;
    setState(() => _tab = tab);
  }

  Widget _body(CatController c) {
    switch (_tab) {
      case CatTab.home:
        return HomeView(onOpenOrders: () => _go(CatTab.orders));
      case CatTab.orders:
        return const OrdersView();
      case CatTab.products:
        return const ProductsView();
      case CatTab.addProduct:
        return AddProductView(onAdded: () => _go(CatTab.products));
      case CatTab.notifications:
        return const NotificationsView();
      case CatTab.reports:
        return const ReportsView();
      case CatTab.settings:
        return const SettingsView();
      case CatTab.more:
        return _MoreMenu(onSelect: _go, onLogout: () => _logout(c));
    }
  }

  Future<void> _refresh(CatController c) async {
    final err = await c.refresh();
    if (!mounted) return;
    if (err != null) {
      showChzSnack(context, '❌ $err', error: true);
    } else {
      showChzSnack(context, '✅ تم تحديث البيانات');
    }
  }

  Future<void> _pickCategory(CatController c) async {
    final picked = await showCatPickerDialog(context, current: c.myCat);
    if (!mounted || picked == null) return;
    if (picked == c.myCat) return;
    await c.selectCategory(picked);
  }

  Future<void> _logout(CatController c) async {
    final ok = await showConfirmDialog(
      context,
      title: 'تسجيل الخروج',
      message: 'هل تريد الخروج من تطبيق مدير القسم؟',
      confirmLabel: 'خروج',
      danger: true,
    );
    if (!ok) return;
    await c.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final c = CatScope.of(context);
    // المدير العام فقط: شاشة اختيار القسم قبل تحميل بيانات أي قسم.
    if (c.isSuper && !c.hasCategory) {
      return ChooseCategoryView(
        name: c.me?.name ?? '',
        onPick: (key) {
          c.selectCategory(key);
        },
        onLogout: () => _logout(c),
      );
    }
    final isWide = MediaQuery.sizeOf(context).width >= 1000;
    final pending = c.pendingOrders.length;
    final unread = c.unreadNotifications;

    final content = RefreshIndicator(
      color: ChzColors.purple,
      backgroundColor: const Color(0xFF1A1230),
      onRefresh: () => _refresh(c),
      child: _body(c),
    );

    if (isWide) {
      return Scaffold(
        backgroundColor: ChzColors.bg,
        body: Container(
          decoration: const BoxDecoration(gradient: ChzColors.scaffoldGradient),
          child: Row(
            children: [
              _Sidebar(
                tab: _tab,
                pending: pending,
                unread: unread,
                onSelect: _go,
                me: c.me,
                catName: c.catName,
                refreshing: c.refreshing,
                onRefresh: () => _refresh(c),
                onLogout: () => _logout(c),
                isSuper: c.isSuper,
                onChangeCategory: () => _pickCategory(c),
              ),
              Expanded(
                child: Column(
                  children: [
                    _TopHeader(
                      tab: _tab,
                      catName: c.catName,
                      unread: unread,
                      refreshing: c.refreshing,
                      onRefresh: () => _refresh(c),
                      onLogout: () => _logout(c),
                      onNotifications: () => _go(CatTab.notifications),
                      onBack: null,
                      compact: false,
                      isSuper: c.isSuper,
                      onChangeCategory: () => _pickCategory(c),
                    ),
                    Expanded(
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1180),
                          child: content,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    final navIndex = switch (_tab) {
      CatTab.home => 0,
      CatTab.orders => 1,
      CatTab.products => 2,
      CatTab.notifications => 3,
      _ => 4,
    };
    final showBack = _tab == CatTab.addProduct ||
        _tab == CatTab.reports ||
        _tab == CatTab.settings;

    return Scaffold(
      backgroundColor: ChzColors.bg,
      body: Container(
        decoration: const BoxDecoration(gradient: ChzColors.scaffoldGradient),
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _TopHeader(
                tab: _tab,
                catName: c.catName,
                unread: unread,
                refreshing: c.refreshing,
                onRefresh: () => _refresh(c),
                onLogout: () => _logout(c),
                onNotifications: () => _go(CatTab.notifications),
                onBack: showBack ? () => _go(CatTab.more) : null,
                compact: true,
                isSuper: c.isSuper,
                onChangeCategory: () => _pickCategory(c),
              ),
              Expanded(child: content),
            ],
          ),
        ),
      ),
      bottomNavigationBar: _BottomNav(
        index: navIndex,
        pending: pending,
        unread: unread,
        onSelect: (i) {
          switch (i) {
            case 0:
              _go(CatTab.home);
              break;
            case 1:
              _go(CatTab.orders);
              break;
            case 2:
              _go(CatTab.products);
              break;
            case 3:
              _go(CatTab.notifications);
              break;
            default:
              _go(CatTab.more);
          }
        },
      ),
    );
  }
}

String _tabTitle(CatTab t) {
  switch (t) {
    case CatTab.home:
      return 'الرئيسية';
    case CatTab.orders:
      return 'الطلبات';
    case CatTab.products:
      return 'منتجات القسم';
    case CatTab.addProduct:
      return 'إضافة منتج';
    case CatTab.notifications:
      return 'الإشعارات';
    case CatTab.reports:
      return 'التقارير';
    case CatTab.settings:
      return 'الإعدادات';
    case CatTab.more:
      return 'المزيد';
  }
}

String _tabIcon(CatTab t) {
  switch (t) {
    case CatTab.home:
      return '🏠';
    case CatTab.orders:
      return '📦';
    case CatTab.products:
      return '🛍️';
    case CatTab.addProduct:
      return '➕';
    case CatTab.notifications:
      return '🔔';
    case CatTab.reports:
      return '📊';
    case CatTab.settings:
      return '⚙️';
    case CatTab.more:
      return '➕';
  }
}

class _TopHeader extends StatelessWidget {
  const _TopHeader({
    required this.tab,
    required this.catName,
    required this.unread,
    required this.refreshing,
    required this.onRefresh,
    required this.onLogout,
    required this.onNotifications,
    required this.onBack,
    required this.compact,
    required this.isSuper,
    required this.onChangeCategory,
  });

  final CatTab tab;
  final String catName;
  final int unread;
  final bool refreshing;
  final VoidCallback onRefresh;
  final VoidCallback onLogout;
  final VoidCallback onNotifications;
  final VoidCallback? onBack;
  final bool compact;
  final bool isSuper;
  final VoidCallback onChangeCategory;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        compact ? 14 : 22,
        compact ? 8 : 14,
        compact ? 14 : 22,
        6,
      ),
      child: Row(
        children: [
          if (compact && onBack != null) ...[
            ChzIconButton(
              icon: Icons.arrow_back_rounded,
              tooltip: 'رجوع',
              onTap: onBack,
            ),
            const SizedBox(width: 8),
          ] else if (compact) ...[
            const ChzLogo(size: 36, radius: 10),
            const SizedBox(width: 9),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        _tabTitle(tab),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Tajawal',
                          fontSize: compact ? 17 : 19,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (!compact)
                      ToneBadge(
                        label: '🏷️ قسم $catName',
                        tone: 'violet',
                        fontSize: 11,
                      ),
                    if (isSuper && !compact) ...[
                      const SizedBox(width: 8),
                      _ChangeCategoryPill(onTap: onChangeCategory),
                    ],
                  ],
                ),
                if (!compact)
                  Text(
                    '${_tabIcon(tab)} تطبيق مدير القسم — CHIZEN',
                    style: TextStyle(
                      fontFamily: 'Tajawal',
                      fontSize: 11.5,
                      color: ChzColors.violet.withValues(alpha: 0.85),
                    ),
                  ),
              ],
            ),
          ),
          if (isSuper && compact) ...[
            ChzIconButton(
              icon: Icons.category_rounded,
              tooltip: 'تغيير القسم',
              color: ChzColors.amberLight,
              background: const Color(0x26F59E0B),
              borderColor: const Color(0x55F59E0B),
              onTap: onChangeCategory,
            ),
            const SizedBox(width: 8),
          ],
          Stack(
            clipBehavior: Clip.none,
            children: [
              ChzIconButton(
                icon: Icons.notifications_none_rounded,
                tooltip: 'الإشعارات',
                onTap: onNotifications,
              ),
              if (unread > 0)
                Positioned(
                  top: -4,
                  right: -4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    constraints: const BoxConstraints(minWidth: 17),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: ChzColors.pink,
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(color: ChzColors.bg, width: 1.5),
                    ),
                    child: Text(
                      unread > 99 ? '99+' : '$unread',
                      style: const TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 9,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        height: 1.3,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 8),
          ChzIconButton(
            icon: Icons.refresh_rounded,
            tooltip: 'تحديث',
            onTap: refreshing ? null : onRefresh,
          ),
          const SizedBox(width: 8),
          ChzIconButton(
            icon: Icons.logout_rounded,
            tooltip: 'تسجيل الخروج',
            color: ChzColors.redLight,
            background: const Color(0x26EF4444),
            borderColor: const Color(0x55EF4444),
            onTap: onLogout,
          ),
        ],
      ),
    );
  }
}

class _NavItem {
  const _NavItem(this.tab, this.label, this.icon, {this.badge = 0});
  final CatTab tab;
  final String label;
  final String icon;
  final int badge;
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.tab,
    required this.pending,
    required this.unread,
    required this.onSelect,
    required this.me,
    required this.catName,
    required this.refreshing,
    required this.onRefresh,
    required this.onLogout,
    required this.isSuper,
    required this.onChangeCategory,
  });

  final CatTab tab;
  final int pending;
  final int unread;
  final ValueChanged<CatTab> onSelect;
  final dynamic me;
  final String catName;
  final bool refreshing;
  final VoidCallback onRefresh;
  final VoidCallback onLogout;
  final bool isSuper;
  final VoidCallback onChangeCategory;

  @override
  Widget build(BuildContext context) {
    final items = [
      _NavItem(CatTab.home, 'الرئيسية', '🏠'),
      _NavItem(CatTab.orders, 'الطلبات', '📦', badge: pending),
      _NavItem(CatTab.products, 'منتجات القسم', '🛍️'),
      _NavItem(CatTab.addProduct, 'إضافة منتج', '➕'),
      _NavItem(CatTab.notifications, 'الإشعارات', '🔔', badge: unread),
      _NavItem(CatTab.reports, 'التقارير', '📊'),
      _NavItem(CatTab.settings, 'الإعدادات', '⚙️'),
    ];
    final displayName = asString(me?.name ?? 'مدير القسم');
    final email = asString(me?.email ?? '');
    return Container(
      width: 252,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF120E2E), Color(0xFF0A0825)],
        ),
        border: Border(
          left: BorderSide(color: ChzColors.borderSoft),
        ),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
              child: Row(
                children: [
                  const ChzLogo(size: 42, radius: 12, withShadow: true),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ChzGradientText(
                          'CHIZEN',
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 2,
                          ),
                        ),
                        const Text(
                          'CAT MANAGER',
                          style: TextStyle(
                            fontFamily: 'Tajawal',
                            fontSize: 9,
                            letterSpacing: 2.5,
                            fontWeight: FontWeight.w700,
                            color: ChzColors.violet,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Container(height: 1, color: ChzColors.borderSoft),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                decoration: BoxDecoration(
                  gradient: ChzColors.brandGradient,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Text('🏷️', style: TextStyle(fontSize: 15)),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        'قسم $catName',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Tajawal',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (isSuper)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                child: _ChangeCategoryPill(onTap: onChangeCategory, expanded: true),
              ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                children: [
                  for (final item in items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: _SidebarTile(
                        item: item,
                        active: tab == item.tab,
                        onTap: () => onSelect(item.tab),
                      ),
                    ),
                ],
              ),
            ),
            Container(height: 1, color: ChzColors.borderSoft),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      _Avatar(initial: initialOf(displayName)),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: 'Tajawal',
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                            Text(
                              email,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textDirection: TextDirection.ltr,
                              style: TextStyle(
                                fontFamily: 'Tajawal',
                                fontSize: 10.5,
                                color: ChzColors.violet.withValues(alpha: 0.85),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: GradientButton(
                          label: 'تحديث',
                          icon: refreshing ? null : Icons.refresh_rounded,
                          busy: refreshing,
                          fontSize: 12,
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          elevated: false,
                          gradient: const LinearGradient(
                            colors: [Color(0xFF251A4A), Color(0xFF1A1230)],
                          ),
                          onPressed: refreshing ? null : onRefresh,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: GradientButton(
                          label: 'خروج',
                          icon: Icons.logout_rounded,
                          fontSize: 12,
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          elevated: false,
                          gradient: const LinearGradient(
                            colors: [Color(0xFF7F1D1D), Color(0xFF450A0A)],
                          ),
                          onPressed: onLogout,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.initial, this.size = 34});
  final String initial;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        gradient: ChzColors.brandGradient,
        shape: BoxShape.circle,
      ),
      child: Text(
        initial,
        style: TextStyle(
          fontFamily: 'Tajawal',
          fontSize: size * 0.42,
          fontWeight: FontWeight.w900,
          color: Colors.white,
        ),
      ),
    );
  }
}

class _SidebarTile extends StatelessWidget {
  const _SidebarTile({required this.item, required this.active, required this.onTap});

  final _NavItem item;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(12);
    return Material(
      color: Colors.transparent,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          gradient: active ? ChzColors.brandGradient : null,
          color: active ? null : Colors.transparent,
          borderRadius: radius,
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: Row(
              children: [
                Text(item.icon, style: const TextStyle(fontSize: 17)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Tajawal',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: active ? Colors.white : ChzColors.violetSoft,
                    ),
                  ),
                ),
                if (item.badge > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: active
                          ? Colors.white.withValues(alpha: 0.25)
                          : const Color(0xFFEC4899),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      item.badge > 99 ? '99+' : '${item.badge}',
                      style: const TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 10.5,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BottomNav extends StatelessWidget {
  const _BottomNav({
    required this.index,
    required this.pending,
    required this.unread,
    required this.onSelect,
  });

  final int index;
  final int pending;
  final int unread;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final items = [
      ('🏠', 'الرئيسية', 0),
      ('📦', 'الطلبات', pending),
      ('🛍️', 'المنتجات', 0),
      ('🔔', 'الإشعارات', unread),
      ('➕', 'المزيد', 0),
    ];
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF0D0A27),
        border: Border(top: BorderSide(color: ChzColors.borderSoft)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 62,
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: InkWell(
                    onTap: () => onSelect(i),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                gradient:
                                    i == index ? ChzColors.brandGradient : null,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Text(
                                items[i].$1,
                                style: const TextStyle(fontSize: 17),
                              ),
                            ),
                            if (items[i].$3 > 0)
                              Positioned(
                                top: -3,
                                right: -6,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5,
                                    vertical: 1.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: ChzColors.pink,
                                    borderRadius: BorderRadius.circular(9),
                                  ),
                                  child: Text(
                                    items[i].$3 > 99 ? '99+' : '${items[i].$3}',
                                    style: const TextStyle(
                                      fontFamily: 'Tajawal',
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w900,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          items[i].$2,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Tajawal',
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: i == index ? Colors.white : ChzColors.violet,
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
    );
  }
}

class _MoreMenu extends StatelessWidget {
  const _MoreMenu({required this.onSelect, required this.onLogout});

  final ValueChanged<CatTab> onSelect;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final c = CatScope.of(context);
    final me = c.me;
    Widget tile({
      required String icon,
      required String title,
      required String subtitle,
      required VoidCallback onTap,
      Gradient gradient = ChzColors.darkGradient,
    }) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration: BoxDecoration(
              gradient: gradient,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: ChzColors.border),
            ),
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Text(icon, style: const TextStyle(fontSize: 22)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              fontFamily: 'Tajawal',
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            subtitle,
                            style: const TextStyle(
                              fontFamily: 'Tajawal',
                              fontSize: 11,
                              color: ChzColors.violetSoft,
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.arrow_back_ios_new_rounded,
                      size: 14,
                      color: ChzColors.violet,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 28),
      children: [
        ChzCard(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              _Avatar(initial: initialOf(me?.name ?? 'مدير القسم'), size: 44),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      me?.name ?? 'مدير القسم',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'قسم ${c.catName} · ${me?.email ?? ''}',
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
            ],
          ),
        ),
        const SizedBox(height: 12),
        tile(
          icon: '➕',
          title: 'إضافة منتج',
          subtitle: 'إضافة منتج جديد لقسم ${c.catName}',
          onTap: () => onSelect(CatTab.addProduct),
        ),
        tile(
          icon: '📊',
          title: 'التقارير',
          subtitle: 'إحصائيات وإيرادات وأكثر المنتجات طلباً',
          onTap: () => onSelect(CatTab.reports),
        ),
        tile(
          icon: '⚙️',
          title: 'الإعدادات',
          subtitle: 'الملف الشخصي، الإشعارات، إعادة تعيين كلمة السر',
          onTap: () => onSelect(CatTab.settings),
        ),
        tile(
          icon: '🚪',
          title: 'تسجيل الخروج',
          subtitle: 'الخروج من حساب مدير القسم',
          gradient: const LinearGradient(
            colors: [Color(0xFF3B0D1A), Color(0xFF1F0A12)],
          ),
          onTap: onLogout,
        ),
      ],
    );
  }
}

/// زر «تغيير القسم» — يظهر للمدير العام فقط (في الشريط الجانبي والترويسة).
class _ChangeCategoryPill extends StatelessWidget {
  const _ChangeCategoryPill({required this.onTap, this.expanded = false});

  final VoidCallback onTap;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0x26F59E0B),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: Color(0x55F59E0B)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: const [
              Icon(Icons.category_rounded, size: 14, color: ChzColors.amberLight),
              SizedBox(width: 6),
              Text(
                'تغيير القسم',
                style: TextStyle(
                  fontFamily: 'Tajawal',
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: ChzColors.amberLight,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
