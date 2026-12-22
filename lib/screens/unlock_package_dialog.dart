import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/curriculum_data.dart';
import '../core/security_service.dart';
import '../core/support_dialog.dart';

Future<bool> showUnlockPackageDialog(
  BuildContext context, {
  required String initialPackId,
  required Map<String, String> studentProfile,
}) async {
  final purchasablePacks = Map<String, String>.fromEntries(
    CurriculumData.packTitles.entries.where((e) => e.key != 'COUNSELING'),
  );
  final normInitial = CurriculumData.normalizePackId(initialPackId);
  String selectedPack = purchasablePacks.containsKey(normInitial) ? normInitial : 'pack_10';

  final nameCtrl = TextEditingController(
    text: studentProfile['name'] == 'هنرجوی مهمان' ? '' : (studentProfile['name'] ?? ''),
  );
  final phoneCtrl = TextEditingController(text: studentProfile['phone'] ?? '');
  final keyCtrl = TextEditingController();
  final deviceId = studentProfile['deviceId'] ?? await SecurityService.getHardwareDeviceId();
  String? errorMsg;

  Future<void> sendActivationSms(BuildContext ctx) async {
    final name = nameCtrl.text.trim();
    final phone = phoneCtrl.text.trim();
    if (name.isEmpty || phone.isEmpty) {
      ScaffoldMessenger.of(ctx).showSnackBar(
        const SnackBar(content: Text("لطفاً ابتدا نام و نام خانوادگی و شماره همراه خود را وارد کنید.")),
      );
      return;
    }
    final packTitle = purchasablePacks[selectedPack] ?? selectedPack;
    final smsBody =
        "درخواست فعال‌سازی KASRA PLUS (کسری پلاس)\n"
        "نام: $name\n"
        "شماره تماس: $phone\n"
        "بسته: $packTitle ($selectedPack)\n"
        "کد سخت‌افزاری: $deviceId";

    final uri = Uri(
      scheme: 'sms',
      path: kSupportPhone,
      queryParameters: <String, String>{'body': smsBody},
    );

    try {
      final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched) {
        await Clipboard.setData(ClipboardData(text: smsBody));
        if (ctx.mounted) {
          ScaffoldMessenger.of(ctx).showSnackBar(
            const SnackBar(content: Text("متن درخواست کپی شد؛ آن را برای پشتیبانی ($kSupportPhone) ارسال کنید.")),
          );
        }
      }
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: smsBody));
      if (ctx.mounted) {
        ScaffoldMessenger.of(ctx).showSnackBar(
          const SnackBar(content: Text("متن درخواست کپی شد؛ آن را برای پشتیبانی ($kSupportPhone) پیامک کنید.")),
        );
      }
    }
  }

  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModalState) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: Colors.amber.withOpacity(0.55)),
        ),
        title: const Row(
          children: [
            Icon(Icons.vpn_key_rounded, color: Colors.amber),
            SizedBox(width: 8),
            Expanded(child: Text("فعال‌سازی امن بسته آموزشی", style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold))),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F172A),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.amber.withOpacity(0.45)),
                ),
                child: Column(
                  children: [
                    const Text("کد سخت‌افزاری دستگاه شما:", style: TextStyle(fontSize: 11, color: Colors.amber)),
                    const SizedBox(height: 6),
                    SelectableText(deviceId, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold, letterSpacing: 1.4, color: Colors.white)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      children: [
                        TextButton.icon(
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: deviceId));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text("کد سخت‌افزاری کپی شد.")),
                            );
                          },
                          icon: const Icon(Icons.copy, size: 15, color: Colors.greenAccent),
                          label: const Text("کپی کد", style: TextStyle(color: Colors.greenAccent, fontSize: 12)),
                        ),
                        TextButton.icon(
                          onPressed: () => showSupportDialog(context),
                          icon: const Icon(Icons.support_agent_rounded, size: 15, color: Colors.amber),
                          label: const Text("پشتیبانی: $kSupportPhone", style: TextStyle(color: Colors.amber, fontSize: 12)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: selectedPack,
                isExpanded: true,
                decoration: const InputDecoration(labelText: "۱. انتخاب بسته مورد نظر", border: OutlineInputBorder()),
                items: purchasablePacks.entries
                    .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value, style: const TextStyle(fontSize: 12.5))))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setModalState(() => selectedPack = v);
                },
              ),
              const SizedBox(height: 10),
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: "۲. نام و نام خانوادگی", border: OutlineInputBorder())),
              const SizedBox(height: 10),
              TextField(controller: phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: "۳. شماره موبایل", border: OutlineInputBorder())),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFF38BDF8)),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                  ),
                  onPressed: () => sendActivationSms(ctx),
                  icon: const Icon(Icons.sms_rounded, color: Color(0xFF38BDF8), size: 18),
                  label: const Text(
                    "ارسال پیامک خودکار درخواست لایسنس به پشتیبانی",
                    style: TextStyle(color: Color(0xFF38BDF8), fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(controller: keyCtrl, decoration: const InputDecoration(labelText: "۴. کد فعال‌سازی دریافتی (KSR-...)", border: OutlineInputBorder())),
              if (errorMsg != null) ...[
                const SizedBox(height: 10),
                Text(errorMsg!, style: const TextStyle(color: Colors.redAccent, fontSize: 12.5)),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("انصراف")),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF059669), foregroundColor: Colors.white),
            onPressed: () async {
              if (nameCtrl.text.trim().isEmpty || phoneCtrl.text.trim().isEmpty || keyCtrl.text.trim().isEmpty) {
                setModalState(() => errorMsg = "لطفاً تمام فیلدها را تکمیل کنید.");
                return;
              }
              final ok = await SecurityService.verifyAndUnlockPackage(
                studentName: nameCtrl.text,
                studentPhone: phoneCtrl.text,
                targetPackId: selectedPack,
                enteredLicenseKey: keyCtrl.text,
              );
              if (ok && ctx.mounted) {
                Navigator.pop(ctx, true);
              } else {
                setModalState(() => errorMsg = "کد فعال‌سازی نامعتبر است یا متعلق به این دستگاه/بسته نیست!");
              }
            },
            icon: const Icon(Icons.lock_open_rounded, size: 17),
            label: const Text("تایید و باز کردن قفل"),
          ),
        ],
      ),
    ),
  );

  return result == true;
}
