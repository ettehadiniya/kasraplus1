import 'package:url_launcher/url_launcher.dart';

class AppUpdateOutcome {
  final bool success;
  final String message;
  const AppUpdateOutcome({required this.success, required this.message});
}

Future<AppUpdateOutcome> downloadAndInstallAppUpdate({
  required String updateUrl,
  required void Function(double progress, String statusText) onProgress,
}) async {
  onProgress(1.0, 'در حال باز کردن لینک نسخه جدید...');
  if (updateUrl.trim().isNotEmpty) {
    await launchUrl(Uri.parse(updateUrl.trim()), mode: LaunchMode.externalApplication);
    return const AppUpdateOutcome(success: true, message: 'لینک نسخه جدید باز شد.');
  }
  return const AppUpdateOutcome(success: false, message: 'لینک نسخه جدید تنظیم نشده است.');
}
