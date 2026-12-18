import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme.dart';
import '../../widgets/common.dart';

/// يحوّل نصاً إلى رقم (يقبل الفواصل).
double moreNum(dynamic v, [double fallback = 0]) {
  if (v is num) return v.toDouble();
  if (v == null) return fallback;
  final s = v.toString().replaceAll(',', '').trim();
  if (s.isEmpty) return fallback;
  return double.tryParse(s) ?? fallback;
}

int moreInt(dynamic v, [int fallback = 0]) {
  final d = moreNum(v, fallback.toDouble());
  return d.round();
}

Color moreHexColor(String hex, {Color fallback = ChzColors.purple}) {
  var h = hex.trim();
  if (h.startsWith('#')) h = h.substring(1);
  if (h.length == 6) h = 'FF$h';
  if (h.length != 8) return fallback;
  final val = int.tryParse(h, radix: 16);
  if (val == null) return fallback;
  return Color(val);
}

bool moreTruthy(dynamic v) {
  if (v == null) return false;
  if (v is bool) return v;
  if (v is num) return v != 0;
  final s = v.toString().trim().toLowerCase();
  return s == 'true' || s == '1' || s == 'yes';
}

String moreText(dynamic v) => v == null ? '' : v.toString();

String moreFmtNum(num? n) {
  if (n == null) return '';
  final r = (n * 100).round() / 100;
  if (r == r.roundToDouble()) return r.round().toString();
  return r.toString();
}

class MoreLoading extends StatelessWidget {
  const MoreLoading({super.key, this.label = 'جاري التحميل...'});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2.4, color: ChzColors.violet),
          ),
          const SizedBox(height: 12),
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: ChzColors.violet,
            ),
          ),
        ],
      ),
    );
  }
}

class MoreActionButton extends StatelessWidget {
  const MoreActionButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.color = ChzColors.violetSoft,
    this.background = const Color(0x269B4DFF),
    this.borderColor = ChzColors.border,
    this.expand = false,
    this.busy = false,
    this.fontSize = 11.5,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final Color color;
  final Color background;
  final Color borderColor;
  final bool expand;
  final bool busy;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null && !busy;
    final radius = BorderRadius.circular(9);
    final row = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (busy)
          const SizedBox(
            width: 12,
            height: 12,
            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
          )
        else if (icon != null)
          Icon(icon, size: 14, color: color),
        if (busy || icon != null) const SizedBox(width: 5),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Tajawal',
              fontSize: fontSize,
              fontWeight: FontWeight.w800,
              color: color,
              height: 1.3,
            ),
          ),
        ),
      ],
    );
    final btn = Material(
      color: background,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: row,
        ),
      ),
    );
    final wrapped = Opacity(opacity: enabled || busy ? 1 : 0.5, child: btn);
    if (expand) return SizedBox(width: double.infinity, child: wrapped);
    return wrapped;
  }
}

class MoreSearchField extends StatelessWidget {
  const MoreSearchField({
    super.key,
    required this.controller,
    required this.hint,
    this.onChanged,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      style: chzInputStyle,
      textInputAction: TextInputAction.search,
      decoration: chzInput(
        hint: hint,
        prefixIcon: const Icon(Icons.search_rounded, size: 18, color: ChzColors.violet),
      ),
    );
  }
}

class MoreFieldLabel extends StatelessWidget {
  const MoreFieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5, top: 2),
      child: Text(text, style: chzFieldLabel),
    );
  }
}

class MoreEmpty extends StatelessWidget {
  const MoreEmpty({super.key, required this.icon, required this.text});

  final String icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return EmptyState(
      icon: icon,
      text: text,
      padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 12),
    );
  }
}

class MoreStatBox extends StatelessWidget {
  const MoreStatBox({
    super.key,
    required this.label,
    required this.value,
    this.color = Colors.white,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0x149B4DFF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ChzColors.borderSoft),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: ChzColors.violet,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                fontFamily: 'Tajawal',
                fontSize: 14.5,
                fontWeight: FontWeight.w900,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// مربع إدخال نصي بسيط منسق.
class MoreInput extends StatelessWidget {
  const MoreInput({
    super.key,
    required this.controller,
    this.hint,
    this.label,
    this.maxLines = 1,
    this.keyboardType,
    this.textDirection,
    this.obscure = false,
    this.inputFormatters,
    this.onChanged,
    this.note,
  });

  final TextEditingController controller;
  final String? hint;
  final String? label;
  final int maxLines;
  final TextInputType? keyboardType;
  final TextDirection? textDirection;
  final bool obscure;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onChanged;
  final String? note;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (label != null) MoreFieldLabel(label!),
        TextField(
          controller: controller,
          obscureText: obscure,
          maxLines: obscure ? 1 : maxLines,
          keyboardType: keyboardType,
          textDirection: textDirection,
          inputFormatters: inputFormatters,
          onChanged: onChanged,
          style: chzInputStyle,
          decoration: chzInput(hint: hint),
        ),
        if (note != null) ...[
          const SizedBox(height: 5),
          Text(
            note!,
            style: const TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 10.5,
              color: Color(0xFF8B7BAA),
              height: 1.5,
            ),
          ),
        ],
      ],
    );
  }
}

/// طلب نص من المستخدم عبر نافذة صغيرة.
Future<String?> showTextPrompt(
  BuildContext context, {
  required String title,
  String label = '',
  String initial = '',
  String hint = '',
  bool required = true,
  int maxLines = 1,
  String? note,
  TextInputType? keyboardType,
}) {
  return showDialog<String>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.72),
    builder: (ctx) => _TextPromptDialog(
      title: title,
      label: label,
      initial: initial,
      hint: hint,
      required: required,
      maxLines: maxLines,
      note: note,
      keyboardType: keyboardType,
    ),
  );
}

class _TextPromptDialog extends StatefulWidget {
  const _TextPromptDialog({
    required this.title,
    required this.label,
    required this.initial,
    required this.hint,
    required this.required,
    required this.maxLines,
    this.note,
    this.keyboardType,
  });

  final String title;
  final String label;
  final String initial;
  final String hint;
  final bool required;
  final int maxLines;
  final String? note;
  final TextInputType? keyboardType;

  @override
  State<_TextPromptDialog> createState() => _TextPromptDialogState();
}

class _TextPromptDialogState extends State<_TextPromptDialog> {
  late final TextEditingController _ctrl;
  String? _error;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initial);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _ctrl.text.trim();
    if (widget.required && text.isEmpty) {
      setState(() => _error = 'هذا الحقل مطلوب');
      return;
    }
    Navigator.of(context).pop(text);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Container(
          decoration: BoxDecoration(
            gradient: ChzColors.cardGradient,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: ChzColors.border),
          ),
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.title,
                style: const TextStyle(
                  fontFamily: 'Tajawal',
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 12),
              if (widget.label.isNotEmpty) MoreFieldLabel(widget.label),
              TextField(
                controller: _ctrl,
                autofocus: true,
                maxLines: widget.maxLines,
                keyboardType: widget.keyboardType,
                style: chzInputStyle,
                onSubmitted: widget.maxLines == 1 ? (_) => _submit() : null,
                decoration: chzInput(hint: widget.hint),
              ),
              if (widget.note != null) ...[
                const SizedBox(height: 8),
                Text(
                  widget.note!,
                  style: const TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 11,
                    color: ChzColors.violet,
                    height: 1.6,
                  ),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 10),
                InlineError(text: _error!),
              ],
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text(
                      'إلغاء',
                      style: TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: ChzColors.violet,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GradientButton(
                    label: 'حفظ',
                    padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 11),
                    onPressed: _submit,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// زر اختيار صغير (شرائح) قابل للاستخدام في النماذج.
class MoreSelectChip extends StatelessWidget {
  const MoreSelectChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.color,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? ChzColors.purple;
    return Material(
      color: selected ? c : const Color(0x590D0A24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(9),
        side: BorderSide(color: selected ? c : ChzColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Text(
            label,
            style: TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: selected ? Colors.white : ChzColors.violet,
            ),
          ),
        ),
      ),
    );
  }
}

/// قائمة منسدلة منسقة.
class MoreDropdown<T> extends StatelessWidget {
  const MoreDropdown({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
    this.hint,
  });

  final T? value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: ChzColors.fieldFill,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ChzColors.border),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isExpanded: true,
          dropdownColor: const Color(0xFF1A1230),
          hint: hint == null
              ? null
              : Text(
                  hint!,
                  style: const TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 13,
                    color: ChzColors.violet,
                  ),
                ),
          style: chzInputStyle,
          icon: const Icon(Icons.expand_more_rounded, color: ChzColors.violet),
          items: items,
          onChanged: onChanged,
        ),
      ),
    );
  }
}
