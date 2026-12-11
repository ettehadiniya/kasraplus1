import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

class AppUpdateOutcome {
  final bool success;
  final String message;
  const AppUpdateOutcome({required this.success, required this.message});
}

const MethodChannel _updaterChannel = MethodChannel('kasra_updater');

Future<String?> _resolveDirectBinaryUrl(String rawUrl) async {
  final clean = rawUrl.trim();
  if (clean.isEmpty) return null;

  final lower = clean.toLowerCase();
  if (lower.endsWith('.apk') || lower.endsWith('.exe')) {
    return clean;
  }

  final ghMatch = RegExp(r'github\.com/([^/]+)/([^/]+)/releases').firstMatch(clean);
  if (ghMatch != null) {
    final owner = ghMatch.group(1)!;
    final repo = ghMatch.group(2)!;
    try {
      final apiUri = Uri.parse('https://api.github.com/repos/$owner/$repo/releases/latest');
      final res = await http.get(apiUri, headers: {
        'Accept': 'application/vnd.github+json',
        'User-Agent': 'KASRA-PLUS-Updater',
      }).timeout(const Duration(seconds: 12));

      if (res.statusCode == 200) {
        final data = json.decode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
        final assets = (data['assets'] as List<dynamic>? ?? []);
        String? fallbackMatch;
        for (final a in assets) {
          final map = a as Map<String, dynamic>;
          final name = (map['name']?.toString() ?? '').toLowerCase();
          final dlUrl = map['browser_download_url']?.toString() ?? '';
          if (dlUrl.isEmpty) continue;

          if (Platform.isAndroid && name.endsWith('.apk')) {
            return dlUrl;
          }
          if (Platform.isWindows && name.endsWith('.exe')) {
            if (name.contains('win10') || name.contains('win11') || name.contains('setup')) {
              return dlUrl;
            }
            fallbackMatch ??= dlUrl;
          }
        }
        if (fallbackMatch != null) return fallbackMatch;
      }
    } catch (_) {}
  }

  return clean;
}

Future<AppUpdateOutcome> downloadAndInstallAppUpdate({
  required String updateUrl,
  required void Function(double progress, String statusText) onProgress,
}) async {
  onProgress(0.02, 'در حال یافتن فایل نصبی نسخه جدید...');
  final directUrl = await _resolveDirectBinaryUrl(updateUrl);
  if (directUrl == null || directUrl.isEmpty) {
    return const AppUpdateOutcome(success: false, message: 'آدرس دانلود نسخه جدید یافت نشد.');
  }

  final lower = directUrl.toLowerCase();
  final isBinary = lower.endsWith('.apk') || lower.endsWith('.exe') || lower.contains('releases/download');

  if (!isBinary) {
    await launchUrl(Uri.parse(directUrl), mode: LaunchMode.externalApplication);
    return const AppUpdateOutcome(
      success: true,
      message: 'فایل نصبی مستقیم در ریلیز یافت نشد؛ صفحه دانلود باز شد.',
    );
  }

  final client = http.Client();
  try {
    onProgress(0.05, 'در حال اتصال و دریافت فایل...');
    final req = http.Request('GET', Uri.parse(directUrl));
    req.headers['User-Agent'] = 'KASRA-PLUS-Updater';
    final streamedRes = await client.send(req).timeout(const Duration(seconds: 25));

    if (streamedRes.statusCode != 200) {
      return AppUpdateOutcome(
        success: false,
        message: 'خطا در دریافت فایل (کد ${streamedRes.statusCode}).',
      );
    }

    final totalBytes = streamedRes.contentLength ?? 0;
    final dir = await getTemporaryDirectory();
    final ext = Platform.isAndroid ? 'apk' : (Platform.isWindows ? 'exe' : 'bin');
    final savePath = '${dir.path}${Platform.pathSeparator}kasra_plus_update.$ext';
    final outFile = File(savePath);
    if (await outFile.exists()) {
      try {
        await outFile.delete();
      } catch (_) {}
    }

    final sink = outFile.openWrite();
    int received = 0;
    await for (final chunk in streamedRes.stream) {
      sink.add(chunk);
      received += chunk.length;
      if (totalBytes > 0) {
        final pct = (received / totalBytes).clamp(0.05, 0.98);
        final mbDone = (received / (1024 * 1024)).toStringAsFixed(1);
        final mbTotal = (totalBytes / (1024 * 1024)).toStringAsFixed(1);
        onProgress(pct, 'در حال بارگیری: $mbDone از $mbTotal مگابایت (${(pct * 100).round()}٪)');
      } else {
        final mbDone = (received / (1024 * 1024)).toStringAsFixed(1);
        onProgress(0.5, 'در حال بارگیری: $mbDone مگابایت...');
      }
    }
    await sink.flush();
    await sink.close();

    onProgress(1.0, 'بارگیری کامل شد؛ در حال آماده‌سازی نصب...');

    if (Platform.isWindows) {
      await Process.start(savePath, [], mode: ProcessStartMode.detached);
      return const AppUpdateOutcome(
        success: true,
        message: 'فایل نصبی نسخه جدید اجرا شد. مراحل نصب را دنبال کنید.',
      );
    }

    if (Platform.isAndroid) {
      try {
        await _updaterChannel.invokeMethod('installApk', {'path': savePath});
        return const AppUpdateOutcome(
          success: true,
          message: 'پنجره نصب نسخه جدید باز شد.',
        );
      } catch (_) {
        await launchUrl(Uri.parse(directUrl), mode: LaunchMode.externalApplication);
        return const AppUpdateOutcome(
          success: true,
          message: 'فایل دریافت شد؛ در صورت نیاز مجوز نصب از منابع ناشناس را فعال کنید.',
        );
      }
    }

    return const AppUpdateOutcome(success: true, message: 'فایل به‌روزرسانی با موفقیت ذخیره شد.');
  } catch (e) {
    return AppUpdateOutcome(success: false, message: 'خطا در بارگیری نسخه جدید: $e');
  } finally {
    client.close();
  }
}
