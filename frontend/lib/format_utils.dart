import 'dart:typed_data';

import 'package:image/image.dart' as img;

// Pure string/date/price formatting helpers — no network or storage
// dependency of any kind. Split out of the old firebase_service.dart,
// which was otherwise entirely direct-Firestore CRUD superseded by the
// NestJS API (see api_client.dart).
class FormatUtils {
  // image_picker's own imageQuality/maxWidth resizing is a no-op on
  // Flutter Web (documented upstream limitation), so every picked photo
  // used to arrive at full camera resolution (often several MB) and get
  // rejected by the caller's own size-cap check. Re-encoding through
  // package:image (pure Dart, works on web) actually shrinks it.
  static Uint8List? compressImageBytes(
    Uint8List bytes, {
    int maxDimension = 900,
    int quality = 45,
  }) {
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return null;
    final needsResize = decoded.width > maxDimension || decoded.height > maxDimension;
    final resized = needsResize
        ? img.copyResize(
            decoded,
            width: decoded.width >= decoded.height ? maxDimension : null,
            height: decoded.height > decoded.width ? maxDimension : null,
          )
        : decoded;
    return Uint8List.fromList(img.encodeJpg(resized, quality: quality));
  }
  static String phoneLocalPart(String phone) {
    var digits = phone.toString().replaceAll(RegExp(r'[^0-9]'), '').trim();

    // يدعم الأرقام القديمة المخزنة مع +970 / +972 أو بدون مفتاح دولة
    if (digits.startsWith('970') || digits.startsWith('972')) {
      digits = digits.substring(3);
    }

    // يدعم الإدخال المحلي لو المستخدم كتب 059xxxxxxx أو 056xxxxxxx
    if (digits.length == 10 && digits.startsWith('0')) {
      digits = digits.substring(1);
    }

    if (digits.length > 9) {
      digits = digits.substring(digits.length - 9);
    }

    return digits;
  }

  static bool isValidLocalPhone(String phone) {
    final local = phoneLocalPart(phone);
    return RegExp(r'^(59|56)\d{7}$').hasMatch(local);
  }

  static String localPhoneErrorText() =>
      'رقم الجوال يجب أن يبدأ بـ 059 أو 056 ويتكون من 10 أرقام';

  static String normalizePhone(String phone) => phoneLocalPart(phone);

  static String safePhoneId(String phone) => normalizePhone(phone);

  static String readableDocumentPart(dynamic value) {
    return (value ?? '')
        .toString()
        .trim()
        .replaceAll('/', '_')
        .replaceAll('\\', '_')
        .replaceAll(RegExp(r'\s+'), '_');
  }

  static String readableDocumentId(List<dynamic> parts) {
    return parts
        .map(readableDocumentPart)
        .where((part) => part.isNotEmpty)
        .join('_');
  }

  static String formatPhoneForDisplay(String phone) {
    final local = phoneLocalPart(phone);
    if (local.isEmpty) return phone;
    // العرض للمستخدم يكون بالشكل المحلي الكامل مع الصفر: 059xxxxxxx أو 056xxxxxxx
    if (RegExp(r'^(59|56)\d{7}$').hasMatch(local)) {
      return '‎0$local';
    }
    return '‎$local';
  }

  static num parseNumber(dynamic value) {
    final text = (value ?? '').toString().replaceAll('شيكل', '').replaceAll('جنيه', '').trim();
    return num.tryParse(text) ?? 0;
  }

  static String servicePrice(Map<String, dynamic> doctor, String serviceType) {
    dynamic v;
    if (serviceType == 'phone') v = doctor['phonePrice'];
    if (serviceType == 'home') v = doctor['homeVisitPrice'];
    if (serviceType == 'clinic') v = doctor['clinicVisitPrice'];
    v ??= doctor['price'];
    final text = (v ?? '0').toString().replaceAll('جنيه', '').replaceAll('شيكل', '').trim();
    return text.isEmpty ? '0' : text;
  }

  static DateTime nextDateForArabicDay(String day) {
    final clean = day.trim();
    final map = <String, int>{
      'الإثنين': DateTime.monday,
      'الاثنين': DateTime.monday,
      'الثلاثاء': DateTime.tuesday,
      'الأربعاء': DateTime.wednesday,
      'الاربعاء': DateTime.wednesday,
      'الخميس': DateTime.thursday,
      'الجمعة': DateTime.friday,
      'السبت': DateTime.saturday,
      'الأحد': DateTime.sunday,
      'الاحد': DateTime.sunday,
    };
    final now = DateTime.now();
    final target = map[clean];
    if (target == null) return now;
    var diff = target - now.weekday;
    if (diff < 0) diff += 7;
    return DateTime(now.year, now.month, now.day).add(Duration(days: diff));
  }

  static String dateStringForSelectedTime(Map<String, String> selectedTime) {
    final existing = selectedTime['date']?.trim();
    if (existing != null && existing.isNotEmpty) return existing;
    final d = nextDateForArabicDay(selectedTime['day'] ?? '');
    return '${d.day}/${d.month}/${d.year}';
  }

  static String timeStringForSelectedTime(Map<String, String> selectedTime) {
    final day = (selectedTime['day'] ?? '').trim();
    final from = (selectedTime['from'] ?? '').trim();
    final to = (selectedTime['to'] ?? '').trim();
    if (day.isEmpty && from.isEmpty && to.isEmpty) return 'لم يحدد';
    return '$day من $from إلى $to'.trim();
  }
}
