import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../state/cat_controller.dart';
import '../../widgets/common.dart';

String notifTitleOf(Map<String, dynamic> n) {
  final t = asString(n['title'] ?? n['heading'] ?? n['subject']).trim();
  if (t.isNotEmpty) return t;
  return 'إشعار';
}

String notifBodyOf(Map<String, dynamic> n) {
  return asString(n['body'] ?? n['text'] ?? n['message'] ?? '').trim();
}

String notifToneOf(Map<String, dynamic> n) {
  final type = asString(n['type']).trim().toLowerCase();
  final ev = asString(n['event']).trim().toLowerCase();
  if (type == 'danger' || type == 'error' || ev.contains('reject') || ev.contains('unavailable')) {
    return 'red';
  }
  if (type == 'success') return 'green';
  if (type == 'warning' || type == 'warn') return 'amber';
  if (type == 'order') return 'violet';
  return 'blue';
}

DateTime? notifDateOf(Map<String, dynamic> n) {
  return firstDate([
    n['createdAt'],
    n['sentAt'],
    n['time'],
    n['timestamp'],
  ]);
}

Future<void> _showNotifDetail(BuildContext context, Map<String, dynamic> n) async {
  final title = notifTitleOf(n);
  final body = notifBodyOf(n);
  final icon = asString(n['icon']).trim().isEmpty ? '🔔' : asString(n['icon']).trim();
  await showChzDialog<void>(
    context,
    title: '🔔 تفاصيل الإشعار',
    maxWidth: 480,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(icon, style: const TextStyle(fontSize: 24)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontFamily: 'Tajawal',
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  height: 1.45,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          formatDateTime(notifDateOf(n)),
          style: const TextStyle(
            fontFamily: 'Tajawal',
            fontSize: 11,
            color: ChzColors.violet,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0x660A0825),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: ChzColors.border),
          ),
          child: Text(
            body.isEmpty ? '—' : body,
            style: const TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 13,
              color: Colors.white,
              height: 1.7,
            ),
          ),
        ),
      ],
    ),
  );
}

class NotificationsView extends StatelessWidget {
  const NotificationsView({super.key});

  Future<void> _markAllRead(BuildContext context, CatController c) async {
    final unread = c.notifications.where((n) => !c.isNotificationRead(n)).toList();
    for (final n in unread) {
      await c.markNotificationRead(n);
    }
    if (!context.mounted) return;
    showChzSnack(context, '✅ تم تعليم كل الإشعارات كمقروءة');
  }

  @override
  Widget build(BuildContext context) {
    final c = CatScope.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < 700;
    final pad = compact ? 14.0 : 22.0;
    final list = c.notifications;
    final unread = c.unreadNotifications;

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
                    '🔔 الإشعارات',
                    style: TextStyle(
                      fontFamily: 'Tajawal',
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    unread > 0
                        ? 'لديك $unread إشعار غير مقروء · إجمالي ${list.length}'
                        : 'كل الإشعارات مقروءة · إجمالي ${list.length}',
                    style: const TextStyle(
                      fontFamily: 'Tajawal',
                      fontSize: 11.5,
                      color: ChzColors.violet,
                    ),
                  ),
                ],
              ),
            ),
            if (unread > 0)
              GradientButton(
                label: '✅ قراءة الكل',
                fontSize: 11.5,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                elevated: false,
                gradient: const LinearGradient(
                  colors: [Color(0xFF251A4A), Color(0xFF1A1230)],
                ),
                onPressed: () => _markAllRead(context, c),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (list.isEmpty)
          const ChzCard(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: EmptyState(
              icon: '🔕',
              text: 'لا توجد إشعارات لقسمك حالياً',
            ),
          )
        else
          for (final n in list) ...[
            _NotifCard(notification: n),
            const SizedBox(height: 8),
          ],
      ],
    );
  }
}

class _NotifCard extends StatelessWidget {
  const _NotifCard({required this.notification});

  final Map<String, dynamic> notification;

  @override
  Widget build(BuildContext context) {
    final c = CatScope.of(context);
    final n = notification;
    final read = c.isNotificationRead(n);
    final tone = notifToneOf(n);
    final icon = asString(n['icon']).trim().isEmpty ? '🔔' : asString(n['icon']).trim();
    final title = notifTitleOf(n);
    final body = notifBodyOf(n);
    final date = notifDateOf(n);
    final fg = ToneBadge.fgFor(tone);
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          gradient: ChzColors.darkGradient,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: read ? ChzColors.borderSoft : ToneBadge.bgFor(tone).withValues(alpha: 0.9),
          ),
        ),
        child: InkWell(
          onTap: () async {
            await c.markNotificationRead(n);
            if (!context.mounted) return;
            await _showNotifDetail(context, n);
          },
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: ToneBadge.bgFor(tone),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Text(icon, style: const TextStyle(fontSize: 18)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (!read)
                            Container(
                              width: 8,
                              height: 8,
                              margin: const EdgeInsets.only(left: 6),
                              decoration: BoxDecoration(
                                color: fg,
                                shape: BoxShape.circle,
                              ),
                            ),
                          Expanded(
                            child: Text(
                              title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Tajawal',
                                fontSize: 13,
                                fontWeight: read ? FontWeight.w700 : FontWeight.w900,
                                color: read ? ChzColors.violetSoft : Colors.white,
                                height: 1.4,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          if (date != null)
                            Text(
                              formatDateTime(date),
                              style: const TextStyle(
                                fontFamily: 'Tajawal',
                                fontSize: 10,
                                color: ChzColors.violet,
                              ),
                            ),
                        ],
                      ),
                      if (body.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          body,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Tajawal',
                            fontSize: 11.5,
                            color: ChzColors.violetSoft,
                            height: 1.55,
                          ),
                        ),
                      ],
                    ],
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
