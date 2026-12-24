class BnFormatter {
  static const List<String> bnDigits = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];
  static const Map<String, String> bnToEnMap = {
    '০': '0', '১': '1', '২': '2', '৩': '3', '৪': '4',
    '৫': '5', '৬': '6', '৭': '7', '৮': '8', '৯': '9',
  };

  static String toBnNumber(dynamic input) => toBn(input);

  static String toBn(dynamic input) {
    if (input == null) return '';
    final str = input.toString();
    return str.split('').map((char) {
      final code = char.codeUnitAt(0);
      if (code >= 48 && code <= 57) {
        return bnDigits[code - 48];
      }
      return char;
    }).join('');
  }

  static String toEn(dynamic input) {
    if (input == null) return '';
    final str = input.toString();
    return str.split('').map((char) => bnToEnMap[char] ?? char).join('');
  }

  static String toBnTimer(int totalSeconds) => formatSecondsToMinutes(totalSeconds);

  static String formatSecondsToMinutes(int totalSeconds) {
    final m = totalSeconds ~/ 60;
    final s = totalSeconds % 60;
    final mStr = m.toString().padLeft(2, '0');
    final sStr = s.toString().padLeft(2, '0');
    return '${toBn(mStr)}:${toBn(sStr)}';
  }

  static String formatCurrency(double amount) {
    return '৳${toBn(amount.toStringAsFixed(amount.truncateToDouble() == amount ? 0 : 2))}';
  }
  static String formatDateTime(String? dateStr) {
    if (dateStr == null || dateStr.trim().isEmpty) return '';
    try {
      final dt = DateTime.parse(dateStr).toLocal();
      const months = [
        'জানুয়ারি', 'ফেব্রুয়ারি', 'মার্চ', 'এপ্রিল', 'মে', 'জুন',
        'জুলাই', 'আগস্ট', 'সেপ্টেম্বর', 'অক্টোবর', 'নভেম্বর', 'ডিসেম্বর'
      ];
      final day = toBn(dt.day);
      final month = months[dt.month - 1];
      
      final hour = dt.hour;
      String period = 'রাত';
      if (hour >= 4 && hour < 6) {
        period = 'ভোর';
      } else if (hour >= 6 && hour < 12) {
        period = 'সকাল';
      } else if (hour >= 12 && hour < 15) {
        period = 'দুপুর';
      } else if (hour >= 15 && hour < 18) {
        period = 'বিকাল';
      } else if (hour >= 18 && hour < 20) {
        period = 'সন্ধ্যা';
      }
      
      int displayHour = hour % 12;
      if (displayHour == 0) displayHour = 12;
      final minStr = dt.minute.toString().padLeft(2, '0');
      
      return '$day $month, $period ${toBn(displayHour)}:${toBn(minStr)}';
    } catch (_) {
      return dateStr;
    }
  }

  static String toBnDate(dynamic input) {
    if (input == null) return '';
    return formatDateTime(input.toString());
  }


  /// Safe parse dynamic value (string, int, double) to double without crashing
  static double parseDouble(dynamic value, [double defaultValue = 0.0]) {
    if (value == null) return defaultValue;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString().trim()) ?? defaultValue;
  }

  /// Safe parse dynamic value (string, int, double) to int without crashing
  static int parseInt(dynamic value, [int defaultValue = 0]) {
    if (value == null) return defaultValue;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString().trim()) ?? defaultValue;
  }
}
