import 'package:shared_preferences/shared_preferences.dart';

class SettingsService {
  static const String keyDailyNewLimit = 'daily_new_limit';
  static const String keyBox1OverflowLimit = 'box1_overflow_limit';
  static const String keyDailyReviewCount = 'daily_review_count';

  static const int defaultDailyNewLimit = 10;
  static const int defaultBox1OverflowLimit = 30;
  static const int defaultDailyReviewCount = 15;
  static const List<int> defaultIntervals = [1, 2, 4, 8, 16];

  static SharedPreferences? _prefs;

  static Future<SharedPreferences> _getPrefs() async {
    return _prefs ??= await SharedPreferences.getInstance();
  }

  static Future<int> getDailyNewLimit() async {
    final p = await _getPrefs();
    return (p.getInt(keyDailyNewLimit) ?? defaultDailyNewLimit).clamp(1, 500);
  }

  static Future<void> setDailyNewLimit(int value) async {
    final p = await _getPrefs();
    await p.setInt(keyDailyNewLimit, value.clamp(1, 500));
  }

  static Future<int> getBox1OverflowLimit() async {
    final p = await _getPrefs();
    return (p.getInt(keyBox1OverflowLimit) ?? defaultBox1OverflowLimit).clamp(1, 1000);
  }

  static Future<void> setBox1OverflowLimit(int value) async {
    final p = await _getPrefs();
    await p.setInt(keyBox1OverflowLimit, value.clamp(1, 1000));
  }

  static Future<int> getDailyReviewCount() async {
    final p = await _getPrefs();
    return (p.getInt(keyDailyReviewCount) ?? defaultDailyReviewCount).clamp(1, 200);
  }

  static Future<void> setDailyReviewCount(int value) async {
    final p = await _getPrefs();
    await p.setInt(keyDailyReviewCount, value.clamp(1, 200));
  }

  static List<int> get intervals => List<int>.unmodifiable(defaultIntervals);
}
