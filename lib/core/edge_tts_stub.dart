import 'dart:typed_data';

/// پیاده‌سازی جایگزین برای محیط وب (بازگشت به TTS استاندارد)
Future<Uint8List?> synthesizeEdgeTts({
  required String text,
  required String voiceName,
  required String xmlLang,
  String rate = '+0%',
}) async {
  return null;
}

Future<String?> writeTempMp3(Uint8List bytes, String fileName) async {
  return null;
}

Future<String?> findOfflineAudioPath(List<String> candidateNames) async {
  return null;
}
