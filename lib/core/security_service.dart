import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SecurityService {
  static const String _licenseSaltKey = "Kasra_Sport_Academy_License_Salt_2026";
  static const List<String> allPackIds = ['GRADE10', 'GRADE11', 'GRADE12', 'ENGLISH', 'KONKUR', 'GENERAL'];

  static Future<String> getHardwareDeviceId() async {
    final deviceInfo = DeviceInfoPlugin();
    String rawId = "";

    try {
      if (kIsWeb) {
        final webInfo = await deviceInfo.webBrowserInfo;
        rawId = "${webInfo.userAgent}-${webInfo.platform}-${webInfo.hardwareConcurrency}-${webInfo.language}";
      } else if (defaultTargetPlatform == TargetPlatform.android) {
        final androidInfo = await deviceInfo.androidInfo;
        rawId = "${androidInfo.id}-${androidInfo.brand}-${androidInfo.model}-${androidInfo.hardware}";
      } else if (defaultTargetPlatform == TargetPlatform.windows) {
        final winInfo = await deviceInfo.windowsInfo;
        rawId = "${winInfo.deviceId}-${winInfo.computerName}-${winInfo.numberOfCores}";
      } else if (defaultTargetPlatform == TargetPlatform.iOS) {
        final iosInfo = await deviceInfo.iosInfo;
        rawId = iosInfo.identifierForVendor ?? "IOS-DEVICE";
      } else {
        rawId = "KASRA-DESKTOP-CLIENT";
      }
    } catch (_) {
      rawId = "KASRA-FALLBACK-ID-2026";
    }

    final hash = sha256.convert(utf8.encode(rawId)).toString().toUpperCase();
    return "${hash.substring(0, 4)}-${hash.substring(4, 8)}-${hash.substring(8, 12)}-${hash.substring(12, 16)}";
  }

  static String computeExpectedPackLicense(String deviceId, String phone, String packId) {
    final cleanDevId = deviceId.trim().toUpperCase();
    final cleanPhone = phone.trim();
    final cleanPack = packId.trim().toUpperCase();
    final payload = utf8.encode("$cleanDevId:$cleanPhone:$cleanPack");
    final key = utf8.encode(_licenseSaltKey);

    final hmacSha256 = Hmac(sha256, key);
    final digest = hmacSha256.convert(payload).toString().toUpperCase();

    return "KSR-$cleanPack-${digest.substring(0, 4)}-${digest.substring(4, 8)}-${digest.substring(8, 12)}";
  }

  static Future<bool> verifyAndUnlockPackage({
    required String studentName,
    required String studentPhone,
    required String targetPackId,
    required String enteredLicenseKey,
  }) async {
    final deviceId = await getHardwareDeviceId();
    final entered = enteredLicenseKey.trim().toUpperCase();
    final expectedForPack = computeExpectedPackLicense(deviceId, studentPhone, targetPackId);
    final expectedForAll = computeExpectedPackLicense(deviceId, studentPhone, 'ALL');

    bool matchedAll = (entered == expectedForAll);
    bool matchedSingle = (entered == expectedForPack);

    if (matchedAll || matchedSingle) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('kasra_student_name', studentName.trim());
      await prefs.setString('kasra_student_phone', studentPhone.trim());

      if (matchedAll) {
        await prefs.setString('kasra_pack_key_ALL', expectedForAll);
        for (final pid in allPackIds) {
          await prefs.setString('kasra_pack_key_$pid', expectedForAll);
        }
      } else {
        await prefs.setString('kasra_pack_key_$targetPackId', expectedForPack);
      }
      return true;
    }
    return false;
  }

  static Future<Set<String>> getUnlockedPackages() async {
    final prefs = await SharedPreferences.getInstance();
    final phone = prefs.getString('kasra_student_phone') ?? '';
    if (phone.isEmpty) return {};

    final deviceId = await getHardwareDeviceId();
    final expectedAll = computeExpectedPackLicense(deviceId, phone, 'ALL');
    if (prefs.getString('kasra_pack_key_ALL') == expectedAll) {
      return allPackIds.toSet();
    }

    final Set<String> unlocked = {};
    for (final pid in allPackIds) {
      final savedKey = prefs.getString('kasra_pack_key_$pid') ?? '';
      final expected = computeExpectedPackLicense(deviceId, phone, pid);
      if (savedKey == expected || savedKey == expectedAll) {
        unlocked.add(pid);
      }
    }
    return unlocked;
  }

  static Future<bool> isPackUnlocked(String packId) async {
    final unlocked = await getUnlockedPackages();
    return unlocked.contains(packId.toUpperCase());
  }

  static Future<Map<String, String>> getStudentProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final deviceId = await getHardwareDeviceId();
    return {
      'name': prefs.getString('kasra_student_name') ?? 'هنرجوی مهمان',
      'phone': prefs.getString('kasra_student_phone') ?? '',
      'deviceId': deviceId,
    };
  }
}
