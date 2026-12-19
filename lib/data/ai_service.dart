import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;

/// رابط عامل رفع الصور (نفس المستخدم في لوحة الإدارة والموقع).
const String kUploadWorkerUrl = 'https://chizen-uploader.hazimchat.workers.dev';

/// استثناءات واضحة بالعربية لعرضها في نموذج المنتج.
class ImageProcessingException implements Exception {
  const ImageProcessingException(this.message);
  final String message;

  @override
  String toString() => message;
}

class ImageUploadException implements Exception {
  const ImageUploadException(this.message);
  final String message;

  @override
  String toString() => message;
}

class AiNotConfiguredException implements Exception {
  const AiNotConfiguredException();
}

class AiException implements Exception {
  const AiException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// تصغير الصورة وتحويلها إلى JPEG — يعمل في isolate حتى لا تتجمد الواجهة.
Future<Uint8List> compressProductImage(
  Uint8List input, {
  int maxDim = 1600,
  int quality = 85,
}) async {
  final res = await compute(_resizeEncodeWorker, <String, dynamic>{
    'bytes': input,
    'maxDim': maxDim,
    'quality': quality,
  });
  final out = res['bytes'];
  if (out is Uint8List) return out;
  throw ImageProcessingException(
    (res['error'] ?? 'تعذّر تجهيز الصورة').toString(),
  );
}

Map<String, dynamic> _resizeEncodeWorker(Map<String, dynamic> args) {
  try {
    final raw = args['bytes'] as Uint8List;
    final decoded = img.decodeImage(raw);
    if (decoded == null) {
      return <String, dynamic>{
        'error': 'صيغة الصورة غير مدعومة (استخدم JPG أو PNG أو WEBP)',
      };
    }
    var im = decoded;
    try {
      if (im.exif.imageIfd.hasOrientation &&
          im.exif.imageIfd.orientation != 1) {
        im = img.bakeOrientation(im);
      }
    } catch (_) {
      // بعض الصور بلا EXIF — نكمل بدون تدوير.
    }
    final maxDim = args['maxDim'] as int;
    if (im.width > maxDim || im.height > maxDim) {
      int w = im.width;
      int h = im.height;
      if (w >= h) {
        h = (h * maxDim / w).round();
        w = maxDim;
      } else {
        w = (w * maxDim / h).round();
        h = maxDim;
      }
      if (w < 1) w = 1;
      if (h < 1) h = 1;
      im = img.copyResize(
        im,
        width: w,
        height: h,
        interpolation: img.Interpolation.average,
      );
    }
    final quality = args['quality'] as int;
    final out = img.encodeJpg(im, quality: quality);
    return <String, dynamic>{'bytes': out};
  } catch (_) {
    return <String, dynamic>{'error': 'تعذّر قراءة الصورة أو ضغطها'};
  }
}

/// تنزيل صورة موجودة (منتج قديم) لاستخدامها في التوليد الذكي.
Future<Uint8List> fetchRemoteImageBytes(String url) async {
  final u = url.trim();
  if (u.isEmpty) throw const ImageProcessingException('رابط الصورة فارغ');
  try {
    final res = await http
        .get(Uri.parse(u))
        .timeout(const Duration(seconds: 30));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw ImageProcessingException('تعذّر تنزيل الصورة (HTTP ${res.statusCode})');
    }
    if (res.bodyBytes.isEmpty) {
      throw const ImageProcessingException('الصورة فارغة');
    }
    return res.bodyBytes;
  } on ImageProcessingException {
    rethrow;
  } catch (_) {
    throw const ImageProcessingException('تعذّر تنزيل الصورة');
  }
}

/// رفع صورة JPEG مضغوطة إلى عامل CHIZEN وإرجاع الرابط.
Future<String> uploadProductImage(Uint8List jpegBytes) async {
  Object? lastErr;
  for (var attempt = 0; attempt < 2; attempt++) {
    try {
      final res = await http
          .post(
            Uri.parse(kUploadWorkerUrl),
            headers: const <String, String>{'Content-Type': 'image/jpeg'},
            body: jpegBytes,
          )
          .timeout(const Duration(seconds: 45));
      if (res.statusCode >= 200 && res.statusCode < 300) {
        dynamic decoded;
        try {
          decoded = jsonDecode(utf8.decode(res.bodyBytes));
        } catch (_) {
          lastErr = 'استجابة غير صالحة من الخادم';
          decoded = null;
        }
        if (decoded is Map) {
          final url = (decoded['url'] ?? decoded['link'] ?? '').toString().trim();
          if (url.isNotEmpty) return url;
        }
        lastErr = 'لم يُرجع الخادم رابطاً للصورة';
      } else {
        lastErr = 'HTTP ${res.statusCode}';
      }
    } catch (e) {
      lastErr = e;
    }
    if (attempt == 0) {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
  }
  var reason = lastErr?.toString() ?? 'خطأ غير معروف';
  if (reason.length > 90) reason = reason.substring(0, 90);
  throw ImageUploadException('فشل رفع الصورة ($reason)');
}

// ───────────────────────── الذكاء الاصطناعي (Gemini) ─────────────────────────

class AiSpecPair {
  const AiSpecPair(this.key, this.value);
  final String key;
  final String value;
}

class AiProductDraft {
  const AiProductDraft({
    required this.name,
    required this.description,
    required this.features,
    required this.specs,
  });

  final String name;
  final String description;
  final List<String> features;
  final List<AiSpecPair> specs;
}

class AiService {
  static const List<String> fallbackModels = <String>[
    'gemini-3.5-flash-lite',
    'gemini-3.5-flash',
    'gemini-2.5-flash',
    'gemini-2.5-flash-lite',
    'gemini-2.0-flash',
  ];

  static String apiKeyOf(Map<String, dynamic> cfg) {
    return (cfg['geminiKey'] ?? cfg['key'] ?? cfg['apiKey'] ?? '')
        .toString()
        .trim();
  }

  static String modelOf(Map<String, dynamic> cfg) {
    return (cfg['geminiModel'] ?? '').toString().trim();
  }

  /// يقرأ أول 6 صور (تُصغّر إلى 900px) ويولّد مسودة منتج عربية.
  static Future<AiProductDraft> generate({
    required Map<String, dynamic> config,
    required List<Uint8List> images,
    String categoryLabel = '',
    String subcategoryName = '',
    String brand = '',
  }) async {
    final key = apiKeyOf(config);
    if (key.isEmpty) throw const AiNotConfiguredException();

    final inlineParts = <Map<String, dynamic>>[];
    for (final bytes in images.take(6)) {
      if (bytes.isEmpty) continue;
      try {
        final small = await compressProductImage(
          bytes,
          maxDim: 900,
          quality: 80,
        );
        if (small.isEmpty) continue;
        inlineParts.add(<String, dynamic>{
          'inline_data': <String, dynamic>{
            'mime_type': 'image/jpeg',
            'data': base64Encode(small),
          },
        });
      } catch (_) {
        // نتجاوز الصورة التالفة ونكمل بالباقي.
      }
    }
    if (inlineParts.isEmpty) {
      throw const AiException('تعذّر تجهيز الصور لتحليلها');
    }

    final catLine = categoryLabel.trim().isNotEmpty
        ? 'القسم: ${categoryLabel.trim()}\n'
        : '';
    final subLine = subcategoryName.trim().isNotEmpty
        ? 'القسم الفرعي: ${subcategoryName.trim()}\n'
        : '';
    final brandLine =
        brand.trim().isNotEmpty ? 'الماركة إن كانت مطابقة: ${brand.trim()}\n' : '';
    final prompt =
        'أنت كاتب محتوى تسويقي عربي لمتجر CHIZEN في اليمن. حلّل '
        '${inlineParts.length > 1 ? 'صور المنتج (زوايا متعددة لنفس المنتج)' : 'صورة المنتج'} '
        'واكتب بطاقة منتج عربية دقيقة وجاذبة.\n'
        '$catLine$subLine$brandLine'
        'الشروط:\n'
        '1) الاسم: اسم تجاري قصير (3 إلى 10 كلمات)، يذكر الماركة أو النوع أو الموديل إن كان واضحاً في الصورة. بدون سعر وبدون علامات مبالغة.\n'
        '2) الوصف: من جملتين إلى أربع جمل عربية بسيطة وجذابة، تصف المنتج واستخدامه وما يميزه مما يظهر فعلاً في الصور.\n'
        '3) المميزات: من 4 إلى 6 نقاط قصيرة، كل نقطة في عنصر مستقل داخل مصفوفة، واقعية ومستندة إلى الصورة.\n'
        '4) المواصفات: من 4 إلى 8 مواصفات واقعية بصيغة مفتاح/قيمة بالعربية (مثل: البطارية / 5000mAh، الخامة / قطن، المقاس / 30 مل). اعتمد على ما يظهر في الصورة أو ما هو معروف عن هذا النوع، وبدون أرقام مختلقة.\n'
        '5) لا تخترع أرقاماً أو مواصفات غير ظاهرة. إن كانت الصورة غير واضحة فاكتب وصفاً عاماً آمناً واترك القيمة قصيرة.\n'
        'أعد JSON فقط بالحقول: name, description, features, specs. حيث specs مصفوفة من عناصر {key, value}.';

    final payload = <String, dynamic>{
      'contents': <Map<String, dynamic>>[
        <String, dynamic>{
          'parts': <Map<String, dynamic>>[
            <String, dynamic>{'text': prompt},
            ...inlineParts,
          ],
        },
      ],
      'generationConfig': <String, dynamic>{
        'temperature': 0.45,
        'maxOutputTokens': 1600,
        'responseMimeType': 'application/json',
        'responseSchema': <String, dynamic>{
          'type': 'OBJECT',
          'properties': <String, dynamic>{
            'name': <String, dynamic>{'type': 'STRING'},
            'description': <String, dynamic>{'type': 'STRING'},
            'features': <String, dynamic>{
              'type': 'ARRAY',
              'items': <String, dynamic>{'type': 'STRING'},
            },
            'specs': <String, dynamic>{
              'type': 'ARRAY',
              'items': <String, dynamic>{
                'type': 'OBJECT',
                'properties': <String, dynamic>{
                  'key': <String, dynamic>{'type': 'STRING'},
                  'value': <String, dynamic>{'type': 'STRING'},
                },
                'required': <String>['key', 'value'],
              },
            },
          },
          'required': <String>['name', 'description', 'features', 'specs'],
        },
      },
    };

    final models = <String>[];
    void addModel(String m) {
      final v = m.trim();
      if (v.isNotEmpty && !models.contains(v)) models.add(v);
    }

    addModel(modelOf(config));
    for (final m in fallbackModels) {
      addModel(m);
    }

    Object? lastErr;
    for (final model in models) {
      try {
        final raw = await _fetchModel(model, key, payload);
        final obj = _parseJsonObject(raw);
        if (obj == null) throw const AiException('استجابة غير مفهومة من الذكاء الاصطناعي');
        final draft = _draftFromJson(obj);
        if (draft != null) return draft;
        throw const AiException('لم يُرجع الذكاء الاصطناعي بيانات صالحة');
      } catch (e) {
        lastErr = e;
      }
    }
    if (lastErr is AiException) throw lastErr;
    throw const AiException('تعذّر التوليد الآن');
  }

  static Future<String> _fetchModel(
    String model,
    String key,
    Map<String, dynamic> payload,
  ) async {
    late final http.Response res;
    try {
      final uri = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/'
        '${Uri.encodeComponent(model)}:generateContent?key=${Uri.encodeQueryComponent(key)}',
      );
      res = await http
          .post(
            uri,
            headers: const <String, String>{'Content-Type': 'application/json'},
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 45));
    } catch (_) {
      throw const AiException('تعذّر الاتصال بخدمة الذكاء الاصطناعي');
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw AiException('HTTP ${res.statusCode}');
    }
    dynamic data;
    try {
      data = jsonDecode(utf8.decode(res.bodyBytes));
    } catch (_) {
      throw const AiException('استجابة غير صالحة من خدمة الذكاء الاصطناعي');
    }
    if (data is! Map) throw const AiException('استجابة فارغة من خدمة الذكاء الاصطناعي');
    String out = '';
    final candidates = data['candidates'];
    if (candidates is List && candidates.isNotEmpty) {
      final c0 = candidates.first;
      if (c0 is Map) {
        final content = c0['content'];
        if (content is Map) {
          final parts = content['parts'];
          if (parts is List) {
            for (final part in parts) {
              if (part is Map) {
                final t = part['text'];
                if (t != null) out += t.toString();
              }
            }
          }
        }
      }
    }
    if (out.trim().isEmpty) {
      throw const AiException('لم يُرجع الذكاء الاصطناعي نصاً');
    }
    return out;
  }

  static Map<String, dynamic>? _parseJsonObject(String raw) {
    var s = raw.replaceAll('```json', '').replaceAll('```', '').trim();
    final a = s.indexOf('{');
    final b = s.lastIndexOf('}');
    if (a >= 0 && b > a) s = s.substring(a, b + 1);
    try {
      final decoded = jsonDecode(s);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {
      // تجاهل
    }
    return null;
  }

  static AiProductDraft? _draftFromJson(Map<String, dynamic> obj) {
    final name = (obj['name'] ?? obj['title'] ?? '').toString().trim();
    if (name.isEmpty) return null;
    final description = (obj['description'] ?? obj['desc'] ?? '').toString().trim();
    final featsRaw = obj['features'];
    final feats = <String>[];
    if (featsRaw is List) {
      for (final x in featsRaw) {
        final t = x == null ? '' : x.toString().trim();
        if (t.isNotEmpty) feats.add(t);
      }
    } else if (featsRaw is String) {
      for (final x in featsRaw.split(RegExp(r'[\n;•]+'))) {
        final t = x.trim();
        if (t.isNotEmpty) feats.add(t);
      }
    }
    final specs = _specsFrom(obj['specs']);
    return AiProductDraft(
      name: name,
      description: description,
      features: feats,
      specs: specs,
    );
  }

  static List<AiSpecPair> _specsFrom(dynamic raw) {
    final out = <AiSpecPair>[];
    void addPair(String k, String v) {
      final key = k.trim();
      final val = v.trim();
      if (key.isNotEmpty && val.isNotEmpty) out.add(AiSpecPair(key, val));
    }

    if (raw is List) {
      for (final s in raw) {
        if (s == null) continue;
        if (s is String) {
          final m = RegExp(r'[:：]').firstMatch(s);
          if (m != null && m.start > 0) {
            addPair(s.substring(0, m.start), s.substring(m.end));
          }
        } else if (s is Map) {
          final k = (s['key'] ?? s['name'] ?? s['label'] ?? '').toString();
          final v = (s['value'] ?? s['val'] ?? '').toString();
          addPair(k, v);
        }
      }
    } else if (raw is Map) {
      raw.forEach((k, v) => addPair(k.toString(), v == null ? '' : v.toString()));
    }
    return out.take(12).toList(growable: false);
  }
}
