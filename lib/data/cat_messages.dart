import 'cat_cats.dart';
import 'models.dart';

String _fmtNum(num n) {
  if (n == n.roundToDouble()) return n.round().toString();
  return n.toString();
}

/// رسالة واتساب للعميل عند عدم توفر بعض الأصناف.
String buildUnavailableMessage({
  required String customerName,
  required String orderId,
  required List<Map<String, dynamic>> okItems,
  required List<Map<String, dynamic>> noItems,
  required double total,
}) {
  final b = StringBuffer();
  b.writeln('مرحباً $customerName 🌹');
  b.writeln();
  b.writeln('بخصوص طلبك #$orderId:');
  b.writeln();

  if (okItems.isNotEmpty) {
    b.writeln('✅ الأصناف المتوفرة:');
    for (var i = 0; i < okItems.length; i++) {
      final item = okItems[i];
      final name = asString(item['name']).trim().isEmpty ? 'منتج' : asString(item['name']).trim();
      final brand = asString(item['brand']).trim();
      final qtyRaw = asDouble(item['qty'] ?? item['quantity']);
      final qty = qtyRaw <= 0 ? 1 : qtyRaw.round();
      final specs = itemSpecsText(item);
      var line = '   ${i + 1}. $name';
      if (brand.isNotEmpty) line += ' ($brand)';
      line += ' — الكمية: $qty';
      if (specs.isNotEmpty) line += ' — $specs';
      b.writeln(line);
    }
    b.writeln();
  }

  b.writeln('❌ الأصناف غير المتوفرة حالياً:');
  for (var i = 0; i < noItems.length; i++) {
    final item = noItems[i];
    final name = asString(item['name']).trim().isEmpty ? 'منتج' : asString(item['name']).trim();
    final brand = asString(item['brand']).trim();
    final qtyRaw = asDouble(item['qty'] ?? item['quantity']);
    final qty = qtyRaw <= 0 ? 1 : qtyRaw.round();
    final specs = itemSpecsText(item);
    var line = '   ${i + 1}. $name';
    if (brand.isNotEmpty) line += ' ($brand)';
    line += ' — الكمية المطلوبة: $qty';
    if (specs.isNotEmpty) line += ' — $specs';
    b.writeln(line);
  }
  b.writeln();
  b.writeln('──────────────────');
  b.writeln();
  b.writeln('نعتذر عن عدم توفر بعض الأصناف.');
  b.writeln();
  b.writeln('هل تريد:');
  b.writeln('1️⃣ استبدال الصنف غير المتوفر بصنف آخر');
  b.writeln('2️⃣ إلغاء الصنف غير المتوفر (استكمال الطلب بدونه)');
  b.writeln('3️⃣ تأجيل الطلب حتى يتوفر الصنف');
  b.writeln();
  b.writeln('يرجى الرد برقم الخيار المناسب.');
  b.writeln();
  b.writeln('💰 الإجمالي الحالي: ${total.toStringAsFixed(0)} ر.س');
  b.writeln();
  b.writeln('شكراً لتفهمك 🌸');
  b.write('شيزن — خدمة العملاء');
  return b.toString();
}

String customerUnavailableBody(String orderId, List<Map<String, dynamic>> noItems) {
  final names = noItems
      .map((it) => asString(it['name']).trim().isEmpty ? 'منتج' : asString(it['name']).trim())
      .take(3)
      .join('، ');
  final suffix = orderId.length > 6 ? orderId.substring(orderId.length - 6) : orderId;
  final more = noItems.length > 3 ? ' وغيرها' : '';
  return 'طلب #$suffix: $names$more — سنتواصل معك لتحديد الخيار المناسب.';
}

/// رسالة واتساب للمورد لطلب واحد.
String buildSupplierOrderMessage({
  required String orderId,
  required List<Map<String, dynamic>> items,
}) {
  final b = StringBuffer();
  b.writeln('السلام عليكم ورحمة الله 🌹');
  b.writeln();
  b.writeln('نرجو تجهيز الطلب التالي:');
  b.writeln();
  b.writeln('📦 رقم الطلب: $orderId');
  b.writeln();
  for (var i = 0; i < items.length; i++) {
    final item = items[i];
    final name = asString(item['name']).trim().isEmpty ? 'منتج' : asString(item['name']).trim();
    final brand = asString(item['brand']).trim();
    final qtyRaw = asDouble(item['qty'] ?? item['quantity']);
    final qty = qtyRaw <= 0 ? 1 : qtyRaw.round();
    final price = asDouble(item['price']);
    b.writeln('${i + 1}. $name');
    if (brand.isNotEmpty) b.writeln('   🏷️ $brand');
    b.writeln('   🔢 الكمية: $qty');
    b.writeln('   💰 السعر: ${_fmtNum(price)} ر.س');
    final specs = itemSpecsText(item);
    if (specs.isNotEmpty) b.writeln('   $specs');
    b.writeln();
  }
  b.writeln('──────────────');
  b.writeln('📦 عدد الأصناف: ${items.length}');
  b.writeln();
  b.write('شكراً لتعاونكم 🌸');
  return b.toString();
}

class BulkSupplierOrderEntry {
  const BulkSupplierOrderEntry({required this.orderId, required this.items});
  final String orderId;
  final List<Map<String, dynamic>> items;
}

/// رسالة واتساب جماعية لمورد تضم أصنافه من كل الطلبات المعلقة.
String buildBulkSupplierMessage(List<BulkSupplierOrderEntry> entries) {
  final b = StringBuffer();
  b.writeln('السلام عليكم ورحمة الله 🌹');
  b.writeln();
  b.writeln('نرجو تجهيز الطلبات التالية:');
  b.writeln();
  var totalItems = 0;
  for (final entry in entries) {
    b.writeln('📦 طلب #${entry.orderId}:');
    for (var i = 0; i < entry.items.length; i++) {
      totalItems++;
      final item = entry.items[i];
      final name = asString(item['name']).trim().isEmpty ? 'منتج' : asString(item['name']).trim();
      final brand = asString(item['brand']).trim();
      final qtyRaw = asDouble(item['qty'] ?? item['quantity']);
      final qty = qtyRaw <= 0 ? 1 : qtyRaw.round();
      final price = asDouble(item['price']);
      b.writeln('   ${i + 1}. $name');
      if (brand.isNotEmpty) b.writeln('      🏷️ $brand');
      b.writeln('      🔢 الكمية: $qty');
      b.writeln('      💰 السعر: ${_fmtNum(price)} ر.س');
      final specs = itemSpecsText(item);
      if (specs.isNotEmpty) b.writeln('      $specs');
    }
    b.writeln();
  }
  b.writeln('──────────────');
  b.writeln('📊 الإجمالي: ${entries.length} طلب • $totalItems صنف');
  b.writeln();
  b.write('شكراً لتعاونكم 🌸');
  return b.toString();
}
