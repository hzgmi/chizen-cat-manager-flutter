import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../data/cat_form_specs.dart';
import '../../data/models.dart';
import '../more/more_widgets.dart';

/// ───────────────────────── مساعدات عرض المنتج (مشتركة) ─────────────────────────

String productImgUrlOf(dynamic v) {
  if (v == null) return '';
  if (v is String) return v.trim();
  if (v is Map) {
    return asString(v['url'] ?? v['src'] ?? v['image'] ?? v['path']).trim();
  }
  return '';
}

List<String> normalizeProductImages(Map<String, dynamic> p) {
  final out = <String>[];
  for (final v in asList(p['images'])) {
    final u = productImgUrlOf(v);
    if (u.isNotEmpty && !out.contains(u)) out.add(u);
  }
  final main = productImgUrlOf(p['img']);
  if (main.isNotEmpty && !out.contains(main)) out.insert(0, main);
  return out;
}

/// مواصفات المنتج كقائمة أزواج (تدعم Map أو List من {key,value} أو نصوص).
List<Map<String, String>> productSpecList(dynamic raw) {
  final out = <Map<String, String>>[];
  void add(String k, String v) {
    final key = k.trim();
    final val = v.trim();
    if (key.isNotEmpty && val.isNotEmpty) {
      out.add(<String, String>{'key': key, 'value': val});
    }
  }

  if (raw is Map) {
    raw.forEach((k, v) => add(k.toString(), v == null ? '' : v.toString()));
  } else if (raw is List) {
    for (final s in raw) {
      if (s is Map) {
        add(
          asString(s['key'] ?? s['name'] ?? s['label']),
          asString(s['value'] ?? s['val'] ?? ''),
        );
      } else if (s is String) {
        final m = RegExp(r'[:：]').firstMatch(s);
        if (m != null && m.start > 0) {
          add(s.substring(0, m.start), s.substring(m.end));
        }
      }
    }
  }
  return out;
}

List<String> productFeatureList(dynamic raw) {
  final out = <String>[];
  void add(String s) {
    final t = s.trim();
    if (t.isNotEmpty) out.add(t);
  }

  if (raw is List) {
    for (final x in raw) {
      if (x != null) add(x.toString());
    }
  } else if (raw is String) {
    for (final line in raw.split(RegExp(r'[\n;•]+'))) {
      add(line);
    }
  }
  return out;
}

String normalizeHexColor(String raw, {String fallback = '#000000'}) {
  var s = raw.trim();
  if (s.startsWith('#')) s = s.substring(1);
  s = s.replaceAll(RegExp(r'[^0-9a-fA-F]'), '');
  if (s.length == 3) {
    s = '${s[0]}${s[0]}${s[1]}${s[1]}${s[2]}${s[2]}';
  } else if (s.length > 6) {
    s = s.substring(0, 6);
  }
  if (s.length != 6) return fallback;
  return '#${s.toLowerCase()}';
}

Color colorFromHex(String raw, {Color fallback = Colors.black}) {
  final s = normalizeHexColor(raw, fallback: '');
  if (s.isEmpty) return fallback;
  final v = int.tryParse(s.substring(1), radix: 16);
  if (v == null) return fallback;
  return Color(0xFF000000 | v);
}

class ProductColorItem {
  const ProductColorItem({
    required this.name,
    required this.hex,
    this.imageUrl = '',
  });

  final String name;
  final String hex;
  final String imageUrl;
}

ProductColorItem? _parseColorLink(dynamic colorRaw, {String imageUrl = ''}) {
  if (colorRaw == null) return null;
  if (colorRaw is String) {
    final hex = normalizeHexColor(colorRaw, fallback: '');
    if (hex.isEmpty) return null;
    return ProductColorItem(name: hex, hex: hex, imageUrl: imageUrl);
  }
  if (colorRaw is Map) {
    final rawHex = asString(colorRaw['hex'] ?? colorRaw['value'] ?? '');
    final hex = normalizeHexColor(rawHex, fallback: '');
    if (hex.isEmpty) return null;
    var name = asString(colorRaw['name'] ?? colorRaw['label']).trim();
    if (name.isEmpty) name = hex;
    return ProductColorItem(name: name, hex: hex, imageUrl: imageUrl);
  }
  return null;
}

/// ألوان المنتج: من imageColors أولاً ثم colors (مع إزالة التكرار).
List<ProductColorItem> productColors(Map<String, dynamic> p) {
  final out = <ProductColorItem>[];
  final seen = <String>{};

  void add(ProductColorItem? item) {
    if (item == null) return;
    final sig = '${item.hex.toLowerCase()}|${item.name}';
    if (!seen.add(sig)) return;
    out.add(item);
  }

  final links = p['imageColors'];
  if (links is List) {
    for (final e in links) {
      if (e is Map) {
        final url = asString(e['url'] ?? e['image'] ?? '').trim();
        add(_parseColorLink(e['color'] ?? e, imageUrl: url));
      } else if (e is String) {
        add(_parseColorLink(e));
      }
    }
  } else if (links is Map) {
    links.forEach((url, color) {
      add(_parseColorLink(color, imageUrl: url.toString()));
    });
  }

  final rawColors = p['colors'];
  if (rawColors is List) {
    for (final c in rawColors) {
      add(_parseColorLink(c));
    }
  } else if (rawColors is Map) {
    rawColors.forEach((name, hex) {
      if (hex is String) {
        add(
          _parseColorLink(<String, dynamic>{'name': name, 'hex': hex}),
        );
      }
    });
  }
  return out;
}

String productCurrencyCode(Map<String, dynamic> p) {
  final c = asString(p['currency'] ?? p['baseCurrency']).toUpperCase();
  if (c.contains('USD')) return 'USD';
  if (c.contains('SAR')) return 'SAR';
  if (c.contains('YER')) return 'YER';
  return p['priceYER'] != null ? 'YER' : 'SAR';
}

double productOldPriceYer(Map<String, dynamic> p, ExchangeRates rates) {
  final raw = asDouble(p['oldPrice'] ?? p['old'] ?? 0);
  if (raw <= 0) return 0;
  switch (productCurrencyCode(p)) {
    case 'SAR':
      return raw * rates.sar;
    case 'USD':
      return raw * rates.usd;
    default:
      return raw;
  }
}

int? productDiscountPercent(Map<String, dynamic> p, ExchangeRates rates) {
  final oldYer = productOldPriceYer(p, rates);
  final priceYer = adminProductYer(p, rates);
  if (oldYer <= 0 || priceYer <= 0 || oldYer <= priceYer) return null;
  final pct = ((oldYer - priceYer) / oldYer * 100).round();
  return pct < 1 ? 1 : pct;
}

DateTime? parseProductDate(dynamic v) {
  if (v == null) return null;
  if (v is Timestamp) return v.toDate();
  if (v is DateTime) return v;
  if (v is String) {
    final s = v.trim();
    if (s.isEmpty) return null;
    return DateTime.tryParse(s.replaceFirst(' ', 'T'));
  }
  if (v is num) {
    final n = v.toInt();
    if (n <= 0) return null;
    if (n > 100000000000) {
      return DateTime.fromMillisecondsSinceEpoch(n);
    }
    return DateTime.fromMillisecondsSinceEpoch(n * 1000);
  }
  if (v is Map) {
    final sec = v['seconds'] ?? v['_seconds'] ?? v['second'];
    if (sec is num) {
      final nanos = v['nanoseconds'] ?? v['_nanoseconds'];
      final ms = sec.toInt() * 1000 + (nanos is num ? nanos ~/ 1000000 : 0);
      return DateTime.fromMillisecondsSinceEpoch(ms);
    }
    final s = asString(v['value'] ?? v['date'] ?? '').trim();
    if (s.isNotEmpty) return parseProductDate(s);
  }
  return null;
}

String formatProductDateTime(DateTime? d) {
  if (d == null) return '';
  final l = d.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${l.year}-${two(l.month)}-${two(l.day)} ${two(l.hour)}:${two(l.minute)}';
}

double productFlashPriceYer(Map<String, dynamic> p, ExchangeRates rates) {
  final raw = asDouble(p['flashPrice'] ?? 0);
  if (raw <= 0) return 0;
  switch (productCurrencyCode(p)) {
    case 'SAR':
      return raw * rates.sar;
    case 'USD':
      return raw * rates.usd;
    default:
      return raw;
  }
}

bool productIsFlashActive(Map<String, dynamic> p, {DateTime? now}) {
  final current = now ?? DateTime.now();
  final end = parseProductDate(p['flashEndsAt']);
  final price = asDouble(p['flashPrice'] ?? 0);
  final enabled = moreTruthy(p['flashEnabled']);
  final scheduled = price > 0 && end != null && end.isAfter(current);
  if (!enabled && !scheduled) return false;
  if (price <= 0) return false;
  if (end != null && !end.isAfter(current)) return false;
  final rawLimit = p['flashStock'];
  if (rawLimit != null && rawLimit.toString().trim().isNotEmpty) {
    final n = asDouble(rawLimit);
    if (n <= 0) return false;
  }
  return true;
}

/// خيارات الرام / التخزين المخزنة [{value, price}] (تدعم النصوص القديمة أيضاً).
List<Map<String, dynamic>> productChoiceOptions(dynamic raw) {
  final out = <Map<String, dynamic>>[];
  void add(String value, num price, {String ram = ''}) {
    final v = value.trim();
    if (v.isEmpty) return;
    out.add(<String, dynamic>{
      'value': v,
      'price': price,
      if (ram.trim().isNotEmpty) 'ram': ram.trim(),
    });
  }

  if (raw is List) {
    for (final e in raw) {
      if (e is String || e is num) {
        add(e.toString(), 0);
      } else if (e is Map) {
        final v = asString(e['value'] ?? e['ram'] ?? e['storage'] ?? e['label'])
            .trim();
        add(
          v,
          asDouble(e['price'] ?? 0),
          ram: asString(e['ram'] ?? e['linkedRam'] ?? ''),
        );
      }
    }
  } else if (raw is Map) {
    raw.forEach((k, v) {
      if (v is Map) {
        add(
          k.toString(),
          asDouble(v['price'] ?? 0),
          ram: asString(v['ram'] ?? ''),
        );
      } else {
        add(k.toString(), v is num ? v : 0);
      }
    });
  }
  return out;
}

List<Map<String, dynamic>> productRamOptions(Map<String, dynamic> p) =>
    productChoiceOptions(p['ramOptions'] ?? p['ram'] ?? const <dynamic>[]);

List<Map<String, dynamic>> productStorageOptions(Map<String, dynamic> p) =>
    productChoiceOptions(p['storageOptions'] ?? p['storage'] ?? const <dynamic>[]);

String _weightKey(dynamic raw) {
  if (raw == null) return '';
  if (raw is num) {
    if (raw == raw.roundToDouble()) return raw.toInt().toString();
    return raw.toString();
  }
  final s = raw.toString().replaceAll(RegExp(r'[^0-9.]'), '');
  if (s.isEmpty) return '';
  final n = double.tryParse(s);
  if (n != null && n == n.roundToDouble()) return n.toInt().toString();
  return s;
}

/// استخراج الوزن بالكيلوجرام من نص مثل: 250 جم / 500 جرام / 1.5 كجم / 2kg.
double? _kgFromWeightText(String text) {
  final t = text.trim();
  if (t.isEmpty) return null;
  final m = RegExp(r'([0-9]+(?:\.[0-9]+)?)').firstMatch(t);
  if (m == null) return null;
  final n = double.tryParse(m.group(1) ?? '');
  if (n == null) return null;
  final lower = t.toLowerCase();
  final isKg = lower.contains('كجم') ||
      lower.contains('كيلو') ||
      RegExp(r'(^|[^a-z])kg([^a-z]|$)').hasMatch(lower);
  if (isKg) return n;
  final isGrams = lower.contains('جرام') ||
      lower.contains('غرام') ||
      lower.contains('جم') ||
      RegExp(r'(^|[^a-z])g([^a-z]|$)').hasMatch(lower);
  if (isGrams) return n / 1000.0;
  return null;
}

/// أوزان السوبر ماركت [{kg, grams, unit, label, price, image}].
/// يدعم الجرامات (مثل 250 جم = 0.25 كجم) والبيانات القديمة بالكيلو.
List<Map<String, dynamic>> productWeightOptions(Map<String, dynamic> p) {
  final out = <Map<String, dynamic>>[];
  void add(
    dynamic rawKg, {
    num price = 0,
    String image = '',
    String label = '',
    dynamic gramsRaw,
  }) {
    var source = rawKg;
    var lbl = label.trim();
    if (source is String) {
      final parsed = _kgFromWeightText(source);
      if (parsed != null) {
        if (lbl.isEmpty) lbl = source.trim();
        source = parsed;
      }
    }
    final key = _weightKey(source);
    if (key.isEmpty) return;
    final kgNum = double.tryParse(key);
    final kg = int.tryParse(key) ?? kgNum ?? key;
    final explicitGrams = asDouble(gramsRaw);
    final grams = explicitGrams > 0
        ? explicitGrams.round()
        : (kgNum != null ? (kgNum * 1000).round() : null);
    final finalLabel = weightLabelForKey(key, label: lbl);
    out.add(<String, dynamic>{
      'kg': kg,
      'key': key,
      if (grams != null) 'grams': grams,
      if (grams != null) 'unit': grams < 1000 ? 'g' : 'kg',
      'label': finalLabel,
      'price': price,
      'image': image.trim(),
    });
  }

  final raw = p['weightOptions'];
  if (raw is List) {
    for (final e in raw) {
      if (e is Map) {
        final lbl = asString(e['label'] ?? '').trim();
        final gramsRaw = e['grams'];
        dynamic rawKg;
        if (e['kg'] != null) {
          rawKg = e['kg'];
        } else if (asDouble(gramsRaw) > 0) {
          rawKg = asDouble(gramsRaw) / 1000.0;
        } else {
          final src = lbl.isNotEmpty ? lbl : asString(e['value'] ?? '');
          rawKg = _kgFromWeightText(src) ?? e['value'] ?? e['label'];
        }
        add(
          rawKg,
          price: asDouble(e['price'] ?? 0),
          image: asString(e['image'] ?? ''),
          label: lbl,
          gramsRaw: gramsRaw,
        );
      } else {
        add(e);
      }
    }
  } else if (raw is Map) {
    raw.forEach((kg, v) {
      if (v is Map) {
        add(
          kg,
          price: asDouble(v['price'] ?? 0),
          image: asString(v['image'] ?? ''),
          label: asString(v['label'] ?? ''),
          gramsRaw: v['grams'],
        );
      } else {
        add(kg);
      }
    });
  }
  return out;
}

List<Map<String, dynamic>> productAddonList(dynamic raw) {
  final out = <Map<String, dynamic>>[];
  if (raw is! List) return out;
  for (final a in raw) {
    if (a is String) {
      final n = a.trim();
      if (n.isNotEmpty) {
        out.add(<String, dynamic>{'name': n, 'price': 0, 'stock': 0});
      }
    } else if (a is Map) {
      final n = asString(a['name'] ?? a['title']).trim();
      if (n.isEmpty) continue;
      out.add(<String, dynamic>{
        'name': n,
        'price': asDouble(a['price'] ?? 0),
        'stock': (asDouble(a['stock'] ?? 0)).round(),
      });
    }
  }
  return out;
}
