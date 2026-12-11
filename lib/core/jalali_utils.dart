class JalaliUtils {
  /// تبدیل تاریخ شمسی (سال، ماه، روز) به میلادی برای محاسبه دقیق روزشمار کنکور
  static DateTime? jalaliToGregorian(int jy, int jm, int jd) {
    if (jy < 1390 || jy > 1450 || jm < 1 || jm > 12 || jd < 1 || jd > 31) {
      return null;
    }
    int gy;
    if (jy > 979) {
      gy = 1600;
      jy -= 979;
    } else {
      gy = 621;
    }
    int days = (365 * jy) +
        ((jy ~/ 33) * 8) +
        (((jy % 33) + 3) ~/ 4) +
        78 +
        jd +
        (jm < 7 ? (jm - 1) * 31 : ((jm - 7) * 30) + 186);
    gy += 400 * (days ~/ 146097);
    days %= 146097;
    if (days > 36524) {
      gy += 100 * (--days ~/ 36524);
      days %= 36524;
      if (days >= 365) days++;
    }
    gy += 4 * (days ~/ 1461);
    days %= 1461;
    if (days > 365) {
      gy += (days - 1) ~/ 365;
      days = (days - 1) % 365;
    }
    int gd = days + 1;
    final salA = [
      0,
      31,
      ((gy % 4 == 0 && gy % 100 != 0) || (gy % 400 == 0)) ? 29 : 28,
      31,
      30,
      31,
      30,
      31,
      31,
      30,
      31,
      30,
      31
    ];
    int gm = 0;
    for (int i = 1; i <= 12; i++) {
      if (gd <= salA[i]) {
        gm = i;
        break;
      }
      gd -= salA[i];
    }
    return DateTime(gy, gm, gd);
  }

  /// تبدیل تاریخ میلادی به شمسی (YYYY/MM/DD)
  static String gregorianToJalali(DateTime dt) {
    int gy = dt.year;
    int gm = dt.month;
    int gd = dt.day;
    const gdm = [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334];
    int gy2 = (gm > 2) ? (gy + 1) : gy;
    int days = 355666 +
        (365 * gy) +
        ((gy2 + 3) ~/ 4) -
        ((gy2 + 99) ~/ 100) +
        ((gy2 + 399) ~/ 400) +
        gd +
        gdm[gm - 1];
    int jy = -1595 + (33 * (days ~/ 12053));
    days %= 12053;
    jy += 4 * (days ~/ 1461);
    days %= 1461;
    if (days > 365) {
      jy += (days - 1) ~/ 365;
      days = (days - 1) % 365;
    }
    int jm;
    int jd;
    if (days < 186) {
      jm = 1 + (days ~/ 31);
      jd = 1 + (days % 31);
    } else {
      jm = 7 + ((days - 186) ~/ 30);
      jd = 1 + ((days - 186) % 30);
    }
    final mStr = jm.toString().padLeft(2, '0');
    final dStr = jd.toString().padLeft(2, '0');
    return '$jy/$mStr/$dStr';
  }

  static String formatNowJalaliWithTime() {
    final now = DateTime.now();
    final jDate = gregorianToJalali(now);
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    return '$jDate — ساعت $hh:$mm';
  }

  static int? daysRemainingFromJalaliString(String jalaliStr) {
    final clean = jalaliStr
        .replaceAll('۰', '0')
        .replaceAll('۱', '1')
        .replaceAll('۲', '2')
        .replaceAll('۳', '3')
        .replaceAll('۴', '4')
        .replaceAll('۵', '5')
        .replaceAll('۶', '6')
        .replaceAll('۷', '7')
        .replaceAll('۸', '8')
        .replaceAll('۹', '9')
        .replaceAll('-', '/')
        .trim();
    final parts = clean.split('/');
    if (parts.length != 3) return null;
    final jy = int.tryParse(parts[0]);
    final jm = int.tryParse(parts[1]);
    final jd = int.tryParse(parts[2]);
    if (jy == null || jm == null || jd == null) return null;
    final target = jalaliToGregorian(jy, jm, jd);
    if (target == null) return null;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return target.difference(today).inDays;
  }
}
