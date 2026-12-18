import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/theme.dart';
import '../state/cat_controller.dart';
import 'common.dart';

/// يعرض نتيجة فتح واتساب: نجاح، أو نافذة نسخ الرسالة عند تعذر الفتح.
Future<void> showWhatsAppOutcome(
  BuildContext context,
  WaResult wa, {
  String? successMessage,
}) async {
  if (!context.mounted) return;
  if (wa.opened) {
    showChzSnack(context, successMessage ?? '📱 تم فتح واتساب');
    return;
  }
  final copiedNote = wa.copied
      ? 'تم نسخ الرسالة تلقائياً — يمكنك لصقها في واتساب.'
      : 'انسخ الرسالة وأرسلها عبر واتساب.';
  await showChzDialog<void>(
    context,
    title: '📱 فتح واتساب',
    maxWidth: 520,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'تعذر فتح واتساب تلقائياً. $copiedNote',
          style: const TextStyle(
            fontFamily: 'Tajawal',
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: ChzColors.violetSoft,
            height: 1.6,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          constraints: const BoxConstraints(maxHeight: 240),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xB30A0825),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: ChzColors.border),
          ),
          child: SingleChildScrollView(
            child: SelectableText(
              wa.message,
              textDirection: TextDirection.rtl,
              style: const TextStyle(
                fontFamily: 'Tajawal',
                fontSize: 12.5,
                color: Colors.white,
                height: 1.6,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        SelectableText(
          wa.url,
          textDirection: TextDirection.ltr,
          style: const TextStyle(
            fontFamily: 'Tajawal',
            fontSize: 10.5,
            color: ChzColors.violet,
          ),
        ),
        const SizedBox(height: 14),
        GradientButton(
          label: '📋 نسخ الرسالة',
          expand: true,
          onPressed: () async {
            try {
              await Clipboard.setData(ClipboardData(text: wa.message));
            } catch (_) {}
            if (!context.mounted) return;
            showChzSnack(context, '✅ تم نسخ الرسالة');
          },
        ),
      ],
    ),
  );
}

/// يعرض نتيجة عملية (خطأ أو رسالة نجاح)، ثم نافذة واتساب إن وُجدت.
Future<void> showCatOpResult(
  BuildContext context,
  CatOpResult result, {
  bool showSuccess = true,
}) async {
  if (!context.mounted) return;
  final err = result.error;
  if (err != null) {
    showChzSnack(context, '❌ $err', error: true);
    return;
  }
  final wa = result.wa;
  if (wa != null) {
    await showWhatsAppOutcome(context, wa, successMessage: result.message);
    return;
  }
  if (showSuccess && result.message != null && result.message!.isNotEmpty) {
    showChzSnack(context, result.message!);
  }
}
