import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/format.dart';
import '../../state/cat_controller.dart';
import '../../widgets/common.dart';
import '../more/more_widgets.dart';

class SettingsView extends StatefulWidget {
  const SettingsView({super.key});

  @override
  State<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<SettingsView> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _phone = TextEditingController();
  bool _notifOrders = true;
  bool _loaded = false;
  bool _saving = false;
  bool _sendingReset = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loaded) {
      final c = CatScope.read(context);
      final me = c.me;
      if (me != null) {
        _loaded = true;
        _name.text = me.name;
        _phone.text = me.phone;
        _notifOrders = me.notifOrders;
      }
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final c = CatScope.read(context);
    final name = _name.text.trim();
    if (name.isEmpty) {
      showChzSnack(context, '⚠️ أدخل الاسم', error: true);
      return;
    }
    setState(() => _saving = true);
    final err = await c.saveProfile(
      name: name,
      phone: _phone.text.trim(),
      notifOrders: _notifOrders,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (err != null) {
      showChzSnack(context, '❌ $err', error: true);
      return;
    }
    showChzSnack(context, '✅ تم حفظ البيانات');
  }

  Future<void> _resetPassword() async {
    final c = CatScope.read(context);
    final me = c.me;
    if (me == null || me.email.trim().isEmpty) {
      showChzSnack(context, '⚠️ لا يوجد بريد إلكتروني للحساب', error: true);
      return;
    }
    setState(() => _sendingReset = true);
    final err = await c.sendPasswordReset(me.email);
    if (!mounted) return;
    setState(() => _sendingReset = false);
    if (err == null) {
      showChzSnack(
        context,
        '✅ تم إرسال رابط إعادة تعيين كلمة السر إلى ${me.email}',
        duration: const Duration(seconds: 4),
      );
    } else {
      showChzSnack(context, '❌ $err', error: true);
    }
  }

  Future<void> _logout() async {
    final c = CatScope.read(context);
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
    final me = c.me;
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < 700;
    final pad = compact ? 14.0 : 22.0;
    final displayName = me?.name ?? 'مدير القسم';

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(pad, 4, pad, 28),
      children: [
        const Text(
          '⚙️ الإعدادات',
          style: TextStyle(
            fontFamily: 'Tajawal',
            fontSize: 16,
            fontWeight: FontWeight.w900,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 2),
        const Text(
          'بيانات الحساب الشخصية وإعدادات الإشعارات',
          style: TextStyle(
            fontFamily: 'Tajawal',
            fontSize: 11.5,
            color: ChzColors.violet,
          ),
        ),
        const SizedBox(height: 14),
        ChzCard(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 56,
                height: 56,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  gradient: ChzColors.brandGradient,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  initialOf(displayName),
                  style: const TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 12),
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
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      me?.email ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 11.5,
                        color: ChzColors.violet,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Wrap(
                      spacing: 6,
                      runSpacing: 5,
                      children: [
                        const ToneBadge(label: '🏷️ مدير قسم', tone: 'violet'),
                        ToneBadge(
                          label: 'قسم ${c.catName}',
                          tone: 'green',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const SectionTitle('👤 البيانات الشخصية'),
        const SizedBox(height: 10),
        ChzCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const MoreFieldLabel('الاسم'),
              MoreInput(controller: _name, hint: 'اسم مدير القسم'),
              const SizedBox(height: 10),
              const MoreFieldLabel('رقم الهاتف / واتساب'),
              MoreInput(
                controller: _phone,
                hint: 'مثال: 9677xxxxxxx',
                textDirection: TextDirection.ltr,
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0x660A0825),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: ChzColors.border),
                ),
                child: Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '🔔 إشعارات الطلبات',
                            style: TextStyle(
                              fontFamily: 'Tajawal',
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'استلام تنبيهات الطلبات الجديدة على قسمك',
                            style: TextStyle(
                              fontFamily: 'Tajawal',
                              fontSize: 10.5,
                              color: ChzColors.violet,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: _notifOrders,
                      activeColor: ChzColors.purple,
                      onChanged: (v) => setState(() => _notifOrders = v),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              const Row(
                children: [
                  Icon(Icons.lock_outline_rounded, size: 15, color: ChzColors.violet),
                  SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'القسم والدور معيّنان من المدير العام ولا يمكن تغييرهما من هنا.',
                      style: TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 10.5,
                        color: ChzColors.violet,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              GradientButton(
                label: '💾 حفظ البيانات',
                icon: Icons.save_rounded,
                gradient: ChzColors.greenGradient,
                expand: true,
                busy: _saving,
                onPressed: _saving ? null : _save,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const SectionTitle('🔐 الأمان والحساب'),
        const SizedBox(height: 10),
        ChzCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GradientButton(
                label: _sendingReset
                    ? 'جاري الإرسال...'
                    : '📧 إرسال رابط إعادة تعيين كلمة السر',
                icon: Icons.email_outlined,
                expand: true,
                busy: _sendingReset,
                elevated: false,
                gradient: const LinearGradient(
                  colors: [Color(0xFF251A4A), Color(0xFF1A1230)],
                ),
                onPressed: _sendingReset ? null : _resetPassword,
              ),
              const SizedBox(height: 10),
              GradientButton(
                label: '🚪 تسجيل الخروج',
                icon: Icons.logout_rounded,
                gradient: ChzColors.redGradient,
                expand: true,
                elevated: false,
                onPressed: _logout,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const ChzCard(
          padding: EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'ℹ️ عن التطبيق',
                style: TextStyle(
                  fontFamily: 'Tajawal',
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
              SizedBox(height: 6),
              Text(
                'CHIZEN Cat Manager — تطبيق مدير القسم المستقل\nالإصدار 1.0.0\nإدارة طلبات قسمك، تأكيد توفر الأصناف، إبلاغ العملاء والموردين عبر واتساب، إدارة منتجات القسم، الإشعارات والتقارير.',
                style: TextStyle(
                  fontFamily: 'Tajawal',
                  fontSize: 11.5,
                  color: ChzColors.violetSoft,
                  height: 1.7,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
