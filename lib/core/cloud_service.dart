import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'konkor_decryptor.dart';

class CloudCheckResult {
  final bool hasAppUpdate;
  final String latestAppVersion;
  final String appUpdateUrl;
  final String appUpdateNotes;
  final bool hasContentUpdate;
  final String latestContentVersion;
  final List<String> cloudTips;
  final List<String> motivationalQuotes;
  final List<Map<String, dynamic>> cloudNotes;
  final List<Map<String, dynamic>> cloudAudios;

  const CloudCheckResult({
    this.hasAppUpdate = false,
    this.latestAppVersion = '12.0.0',
    this.appUpdateUrl = '',
    this.appUpdateNotes = '',
    this.hasContentUpdate = false,
    this.latestContentVersion = '0',
    this.cloudTips = const [],
    this.motivationalQuotes = const [],
    this.cloudNotes = const [],
    this.cloudAudios = const [],
  });
}

class CloudService {
  static const String currentAppVersion = '12.0.0';

  /// آدرس انتشار مستقیم جدول آنلاین (CSV) برای ارسال آپدیت محتوایی رایگان بدون نیاز به تغییر کد
  static const String defaultFreeSheetCsvUrl = 'https://docs.google.com/spreadsheets/d/e/2PACX-1vR_7KGHLs0erNTTp1rqBhKMs6V6VuTth6oifRpZ7cKsI_bnsgJIzbRysWpqiI7nytfPaqw3fwJd8kwt/pub?output=csv';

  /// آدرس پشتیبان فایل manifest برای اعلان نسخه جدید و محتوای آنلاین
  static const String defaultManifestUrl =
      'https://raw.githubusercontent.com/ettehadiniya/kasraplus1/main/cloud_manifest.json';

  static const String _prefSyncedContentVer = 'kasra_synced_content_version_v12';
  static const String _prefCloudTips = 'kasra_cloud_golden_tips_v12';
  static const String _prefMotivationalQuotes = 'kasra_motivational_quotes_v12';
  static const String _prefLaunchTipIndex = 'kasra_launch_tip_index_v12';

  static const List<String> defaultMotivationalQuotes = [
    'موفقیت حاصل تکرار کارهای کوچک و درست در هر روز است؛ امروزت را بساز!',
    'رتبه برتر بودن اتفاقی نیست؛ نتیجه استمرار وقتی است که دیگران خسته می‌شوند.',
    'هر تستی که امروز تحلیل می‌کنی، یک اشتباه کمتر در جلسه کنکور است.',
    'قهرمان‌ها زمانی ساخته می‌شوند که هیچ‌کس تماشا نمی‌کند؛ ادامه بده!',
    'فاصله بین رویا و واقعیت، فقط یک کلمه است: انضباط.',
    'امروز سخت بخوان تا فردا با افتخار نتیجه زحمتت را ببینی.',
    'مرور منظم و هوشمند، راز تسلط ۱۰۰ درصدی بر دروس تخصصی است.',
    'تو از چیزی که فکر می‌کنی قوی‌تری؛ فقط یک قدم دیگر بردار.',
    'کیفیت مطالعه مهم‌تر از کمیت آن است؛ با تمرکز کامل پیش برو.',
    'هر روز ۱۵ دقیقه مرور لایتنر، حافظه بلندمدت تو را شکست‌ناپذیر می‌کند.',
  ];

  /// افزایش خودکار شاخص با هر بار باز شدن اپلیکیشن
  static Future<int> nextLaunchTipIndex() async {
    final prefs = await SharedPreferences.getInstance();
    final nextVal = (prefs.getInt(_prefLaunchTipIndex) ?? -1) + 1;
    await prefs.setInt(_prefLaunchTipIndex, nextVal);
    return nextVal;
  }

  static Future<List<String>> loadSavedCloudTips() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_prefCloudTips) ?? [];
  }

  static Future<List<String>> loadSavedMotivationalQuotes() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList(_prefMotivationalQuotes);
    if (saved != null && saved.isNotEmpty) return saved;
    return defaultMotivationalQuotes;
  }

  static int _compareVersions(String v1, String v2) {
    final p1 = v1.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    final p2 = v2.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    final len = p1.length > p2.length ? p1.length : p2.length;
    for (int i = 0; i < len; i++) {
      final a = i < p1.length ? p1[i] : 0;
      final b = i < p2.length ? p2[i] : 0;
      if (a != b) return a.compareTo(b);
    }
    return 0;
  }

  static List<List<String>> _parseCsv(String csvText) {
    final List<List<String>> rows = [];
    final lines = const LineSplitter().convert(csvText);
    for (final line in lines) {
      if (line.trim().isEmpty) continue;
      final List<String> cols = [];
      final buf = StringBuffer();
      bool inQuotes = false;
      for (int i = 0; i < line.length; i++) {
        final ch = line[i];
        if (ch == '"') {
          if (inQuotes && i + 1 < line.length && line[i + 1] == '"') {
            buf.write('"');
            i++;
          } else {
            inQuotes = !inQuotes;
          }
        } else if (ch == ',' && !inQuotes) {
          cols.add(buf.toString().trim());
          buf.clear();
        } else {
          buf.write(ch);
        }
      }
      cols.add(buf.toString().trim());
      rows.add(cols);
    }
    return rows;
  }

  static Future<CloudCheckResult?> checkCloudStatus() async {
    final prefs = await SharedPreferences.getInstance();
    final syncedVer = prefs.getString(_prefSyncedContentVer) ?? '0';

    String latestAppVer = currentAppVersion;
    String appUpdateUrl = '';
    String appUpdateNotes = '';
    String latestContentVer = '0';
    final List<String> tips = [];
    final List<String> quotes = [];
    final List<Map<String, dynamic>> notes = [];
    final List<Map<String, dynamic>> audios = [];

    bool anySuccess = false;

    if (defaultFreeSheetCsvUrl.trim().isNotEmpty) {
      try {
        final res = await http.get(Uri.parse(defaultFreeSheetCsvUrl.trim())).timeout(const Duration(seconds: 8));
        if (res.statusCode == 200) {
          anySuccess = true;
          final rows = _parseCsv(utf8.decode(res.bodyBytes));
          int rowCounter = 0;
          for (int i = 1; i < rows.length; i++) {
            final r = rows[i];
            if (r.length < 3) continue;
            final type = r[0].trim().toUpperCase();
            final title = r[1].trim();
            final body = r[2].trim();
            final book = r.length > 3 && r[3].trim().isNotEmpty ? r[3].trim() : 'مشاوره تحصیلی';
            final mod = r.length > 4 && r[4].trim().isNotEmpty ? r[4].trim() : '1';
            rowCounter++;

            if (type == 'VERSION') {
              if (title.isNotEmpty) latestContentVer = title;
            } else if (type == 'APP_UPDATE') {
              if (title.isNotEmpty) latestAppVer = title;
              if (body.isNotEmpty) appUpdateUrl = body;
              if (r.length > 3 && r[3].trim().isNotEmpty) appUpdateNotes = r[3].trim();
            } else if (type == 'TIP' && body.isNotEmpty) {
              tips.add(body);
            } else if (type == 'QUOTE' && body.isNotEmpty) {
              quotes.add(body);
            } else if (type == 'NOTE' && title.isNotEmpty && body.isNotEmpty) {
              notes.add({
                'کد نکته': 'FREE-N-$rowCounter',
                'نام کتاب': book,
                'پودمان': mod,
                'عنوان': title,
                'متن خلاصه': body,
                'نام فایل تصویر': '',
              });
            } else if (type == 'AUDIO' && title.isNotEmpty && body.isNotEmpty) {
              audios.add({
                'کد صوت': 'FREE-A-$rowCounter',
                'نام کتاب': book,
                'پودمان': mod,
                'عنوان درس': title,
                'نام فایل صوتی': body,
              });
            }
          }
          if (latestContentVer == '0' &&
              (tips.isNotEmpty || quotes.isNotEmpty || notes.isNotEmpty || audios.isNotEmpty)) {
            latestContentVer = 'sheet_${tips.length}_${quotes.length}_${notes.length}_${audios.length}';
          }
        }
      } catch (_) {}
    }

    if (!anySuccess && defaultManifestUrl.trim().isNotEmpty) {
      try {
        final response = await http.get(Uri.parse(defaultManifestUrl.trim())).timeout(const Duration(seconds: 8));
        if (response.statusCode == 200) {
          anySuccess = true;
          final data = json.decode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
          latestAppVer = data['latestAppVersion']?.toString() ?? currentAppVersion;
          appUpdateUrl = data['appUpdateUrl']?.toString() ?? '';
          appUpdateNotes = data['appUpdateNotes']?.toString() ?? '';
          latestContentVer = data['contentVersion']?.toString() ?? '0';

          tips.addAll((data['goldenTips'] as List<dynamic>? ?? []).map((e) => e.toString()));
          quotes.addAll((data['motivationalQuotes'] as List<dynamic>? ?? []).map((e) => e.toString()));
          notes.addAll((data['publicNotes'] as List<dynamic>? ?? []).map((e) => Map<String, dynamic>.from(e as Map)));
          audios.addAll((data['publicAudios'] as List<dynamic>? ?? []).map((e) => Map<String, dynamic>.from(e as Map)));
        }
      } catch (_) {}
    }

    if (!anySuccess) return null;

    if (quotes.isNotEmpty) {
      await prefs.setStringList(_prefMotivationalQuotes, quotes);
    }

    return CloudCheckResult(
      hasAppUpdate: _compareVersions(latestAppVer, currentAppVersion) > 0,
      latestAppVersion: latestAppVer,
      appUpdateUrl: appUpdateUrl,
      appUpdateNotes: appUpdateNotes,
      hasContentUpdate: latestContentVer != '0' && latestContentVer != syncedVer,
      latestContentVersion: latestContentVer,
      cloudTips: tips,
      motivationalQuotes: quotes,
      cloudNotes: notes,
      cloudAudios: audios,
    );
  }

  static Future<int> syncCloudContent(CloudCheckResult cloud) async {
    final prefs = await SharedPreferences.getInstance();
    if (cloud.cloudTips.isNotEmpty) {
      await prefs.setStringList(_prefCloudTips, cloud.cloudTips);
    }
    if (cloud.motivationalQuotes.isNotEmpty) {
      await prefs.setStringList(_prefMotivationalQuotes, cloud.motivationalQuotes);
    }
    if (cloud.cloudNotes.isNotEmpty || cloud.cloudAudios.isNotEmpty) {
      await KonkorDecryptor.mergeCloudPayload(
        cloudNotes: cloud.cloudNotes,
        cloudAudios: cloud.cloudAudios,
      );
    }
    await prefs.setString(_prefSyncedContentVer, cloud.latestContentVersion);
    return cloud.cloudNotes.length + cloud.cloudAudios.length + cloud.cloudTips.length + cloud.motivationalQuotes.length;
  }
}
