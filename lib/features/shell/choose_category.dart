import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../data/cat_cats.dart';
import '../../widgets/common.dart';

/// نافذة اختيار القسم — تظهر للمدير العام فقط.
Future<String?> showCatPickerDialog(
  BuildContext context, {
  String current = '',
}) {
  return showChzDialog<String>(
    context,
    title: '🏷️ اختيار القسم',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'المدير العام: اختر القسم الذي تريد إدارته. يمكنك تغييره في أي وقت من زر «تغيير القسم».',
          style: TextStyle(
            fontFamily: 'Tajawal',
            fontSize: 12,
            color: ChzColors.violetSoft,
            height: 1.6,
          ),
        ),
        const SizedBox(height: 12),
        for (final c in kCatChoices)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: CatChoiceTile(
              choice: c,
              compact: true,
              selected: c.key == current,
              subtitle: c.key == current ? 'القسم الحالي' : 'اضغط للاختيار',
              onTap: () => Navigator.of(context).pop(c.key),
            ),
          ),
      ],
    ),
  );
}

/// شاشة اختيار القسم الأولى للمدير العام عند الدخول.
class ChooseCategoryView extends StatelessWidget {
  const ChooseCategoryView({
    super.key,
    required this.name,
    required this.onPick,
    required this.onLogout,
  });

  final String name;
  final ValueChanged<String> onPick;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final displayName = name.trim().isEmpty ? 'مدير عام' : name.trim();
    return Scaffold(
      backgroundColor: ChzColors.bg,
      body: Container(
        decoration: const BoxDecoration(gradient: ChzColors.scaffoldGradient),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
                child: Row(
                  children: [
                    const ChzLogo(size: 38, radius: 10),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'اختيار القسم',
                            style: TextStyle(
                              fontFamily: 'Tajawal',
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            'وضع المدير العام — CHIZEN',
                            style: TextStyle(
                              fontFamily: 'Tajawal',
                              fontSize: 10.5,
                              color: ChzColors.violet,
                            ),
                          ),
                        ],
                      ),
                    ),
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
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
                  children: [
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 860),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ChzCard(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Text('👑', style: TextStyle(fontSize: 20)),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          'مرحباً $displayName',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontFamily: 'Tajawal',
                                            fontSize: 16,
                                            fontWeight: FontWeight.w900,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                      const ToneBadge(label: 'مدير عام', tone: 'amber'),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  const Text(
                                    'حسابك مسجّل كمدير عام، ويمكنك الدخول إلى التطبيق واختيار القسم الذي تريد إدارته: طلباته، منتجاته، إشعاراته وتقاريره.',
                                    style: TextStyle(
                                      fontFamily: 'Tajawal',
                                      fontSize: 12.5,
                                      color: ChzColors.violetSoft,
                                      height: 1.6,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 4),
                              child: Text(
                                'اختر القسم الذي تريد إدارته الآن',
                                style: TextStyle(
                                  fontFamily: 'Tajawal',
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            LayoutBuilder(
                              builder: (context, constraints) {
                                final cols = constraints.maxWidth >= 760
                                    ? 3
                                    : (constraints.maxWidth >= 460 ? 2 : 1);
                                final w = (constraints.maxWidth - (cols - 1) * 12) / cols;
                                return Wrap(
                                  spacing: 12,
                                  runSpacing: 12,
                                  children: [
                                    for (final c in kCatChoices)
                                      SizedBox(
                                        width: w,
                                        child: CatChoiceTile(
                                          choice: c,
                                          onTap: () => onPick(c.key),
                                        ),
                                      ),
                                  ],
                                );
                              },
                            ),
                          ],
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
    );
  }
}

/// بطاقة قسم قابلة للضغط (تُستخدم في شاشة الاختيار ونافذة التغيير).
class CatChoiceTile extends StatelessWidget {
  const CatChoiceTile({
    super.key,
    required this.choice,
    required this.onTap,
    this.selected = false,
    this.compact = false,
    this.subtitle = 'اضغط للإدارة',
  });

  final CatChoice choice;
  final VoidCallback onTap;
  final bool selected;
  final bool compact;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          decoration: BoxDecoration(
            gradient: selected ? ChzColors.brandGradient : ChzColors.cardGradient,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? Colors.white.withValues(alpha: 0.6) : ChzColors.border,
            ),
          ),
          padding: EdgeInsets.symmetric(horizontal: 14, vertical: compact ? 10 : 16),
          child: Row(
            children: [
              Container(
                width: compact ? 40 : 46,
                height: compact ? 40 : 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0x337C3AED),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Text(choice.emoji, style: TextStyle(fontSize: compact ? 19 : 22)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      choice.label,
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
                      subtitle,
                      style: const TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 10.5,
                        color: ChzColors.violetSoft,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                selected ? Icons.check_circle_rounded : Icons.chevron_left_rounded,
                color: selected ? Colors.white : ChzColors.violet,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
