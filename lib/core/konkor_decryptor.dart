import 'dart:convert';
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart' as enc;
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'security_service.dart';

class PackageLockedException implements Exception {
  final String packId;
  final String packTitle;
  PackageLockedException(this.packId, this.packTitle);

  @override
  String toString() => 'بسته «$packTitle» قفل است. ابتدا کد فعال‌سازی اختصاصی این بسته را وارد کنید.';
}

class KonkorDecryptor {
  static const String _masterPassword = "Kasra_PE_Konkur_2026_SecureKey32";
  static final Map<String, Uint8List> memoryMediaBytes = {};

  static Map<String, Uint8List> _deriveKeyAndIV(String password, Uint8List salt) {
    final passBytes = utf8.encode(password);
    List<int> concatenatedHashes = [];
    List<int> currentHash = [];

    while (concatenatedHashes.length < 48) {
      final data = <int>[...currentHash, ...passBytes, ...salt];
      currentHash = md5.convert(data).bytes;
      concatenatedHashes.addAll(currentHash);
    }

    return {
      'key': Uint8List.fromList(concatenatedHashes.sublist(0, 32)),
      'iv': Uint8List.fromList(concatenatedHashes.sublist(32, 48)),
    };
  }

  static String decryptCryptoJsString(String base64CipherText, String password) {
    final rawBytes = base64.decode(base64CipherText.trim());
    final salt = rawBytes.sublist(8, 16);
    final cipherBytes = rawBytes.sublist(16);

    final keyIv = _deriveKeyAndIV(password, salt);
    final key = enc.Key(keyIv['key']!);
    final iv = enc.IV(keyIv['iv']!);

    final encrypter = enc.Encrypter(enc.AES(key, mode: enc.AESMode.cbc, padding: 'PKCS7'));
    return encrypter.decrypt(enc.Encrypted(cipherBytes), iv: iv);
  }

  static Future<Map<String, dynamic>?> loadSavedMergedDatabase() async {
    final prefs = await SharedPreferences.getInstance();
    final savedJson = prefs.getString('merged_konkor_db_json');
    if (savedJson != null) {
      return json.decode(savedJson) as Map<String, dynamic>;
    }
    return null;
  }

  static Future<Map<String, dynamic>> importSecuredKonkorPackage({
    String? externalKonkorPath,
    Uint8List? externalKonkorBytes,
  }) async {
    Uint8List? zipBytes = externalKonkorBytes;
    if (zipBytes == null && !kIsWeb && externalKonkorPath != null && File(externalKonkorPath).existsSync()) {
      zipBytes = await File(externalKonkorPath).readAsBytes();
    }
    if (zipBytes == null) {
      throw Exception("فایل .konkor خوانده نشد.");
    }

    final archive = ZipDecoder().decodeBytes(zipBytes);
    final manifestFile = archive.findFile('manifest.json');
    String packId = 'GRADE12';
    String packTitle = 'بسته آموزشی';

    if (manifestFile != null) {
      final mJson = json.decode(utf8.decode(manifestFile.content as List<int>)) as Map<String, dynamic>;
      packId = (mJson['packId']?.toString() ?? 'GRADE12').toUpperCase();
      packTitle = mJson['packTitle']?.toString() ?? packId;
    }

    // بسته‌های مشاوره تحصیلی (COUNSELING) و بسته صوتی مجزا (AUDIO) بدون قفل اضافه باز می‌شوند
    if (packId != 'COUNSELING' && packId != 'AUDIO') {
      final isUnlocked = await SecurityService.isPackUnlocked(packId);
      if (!isUnlocked) {
        throw PackageLockedException(packId, packTitle);
      }
    }

    final dbFile = archive.findFile('content.db.enc');
    if (dbFile == null) {
      throw Exception("ساختار فایل .konkor نامعتبر است.");
    }

    final encryptedContent = utf8.decode(dbFile.content as List<int>);
    final packSecret = "${_masterPassword}_$packId";
    String decryptedJsonString;
    try {
      decryptedJsonString = decryptCryptoJsString(encryptedContent, packSecret);
    } catch (_) {
      decryptedJsonString = decryptCryptoJsString(encryptedContent, _masterPassword);
    }

    final Map<String, dynamic> incomingDb = json.decode(decryptedJsonString);
    final prefs = await SharedPreferences.getInstance();

    Map<String, dynamic> finalDb = incomingDb;
    final prevJson = prefs.getString('merged_konkor_db_json');
    if (prevJson != null) {
      final Map<String, dynamic> oldDb = json.decode(prevJson);
      finalDb = _mergeDatabases(oldDb, incomingDb);
    }

    await prefs.setString('merged_konkor_db_json', json.encode(finalDb));

    Directory? secureMediaDir;
    if (!kIsWeb) {
      final cacheDir = await getTemporaryDirectory();
      secureMediaDir = Directory('${cacheDir.path}/konkor_secure_media');
      if (!await secureMediaDir.exists()) {
        await secureMediaDir.create(recursive: true);
      }
    }

    for (final file in archive.files) {
      if (file.isFile && file.name.startsWith('media/') && file.name.endsWith('.enc')) {
        final encBase64Media = utf8.decode(file.content as List<int>);
        String rawBase64Media;
        try {
          rawBase64Media = decryptCryptoJsString(encBase64Media, packSecret);
        } catch (_) {
          rawBase64Media = decryptCryptoJsString(encBase64Media, _masterPassword);
        }
        final mediaBytes = base64.decode(rawBase64Media);
        final cleanName = file.name.replaceFirst('media/', '').replaceAll('.enc', '');
        memoryMediaBytes[cleanName] = mediaBytes;

        if (!kIsWeb && secureMediaDir != null) {
          final outFile = File('${secureMediaDir.path}/$cleanName');
          await outFile.writeAsBytes(mediaBytes, flush: true);
        }
      }
    }

    return finalDb;
  }

  /// ادغام امن محتوای آنلاین (مطالب عمومی، مشاوره و پادکست‌های ابری) بدون تغییر در پیشرفت هنرجو
  static Future<Map<String, dynamic>> mergeCloudPayload({
    List<Map<String, dynamic>> cloudNotes = const [],
    List<Map<String, dynamic>> cloudAudios = const [],
  }) async {
    final prefs = await SharedPreferences.getInstance();
    Map<String, dynamic> oldDb = {};
    final prevJson = prefs.getString('merged_konkor_db_json');
    if (prevJson != null) {
      oldDb = json.decode(prevJson) as Map<String, dynamic>;
    }
    final incoming = <String, dynamic>{
      'meta': oldDb['meta'] ?? {'version': 'cloud'},
      'tests': <dynamic>[],
      'descriptive': <dynamic>[],
      'flashcards': <dynamic>[],
      'notes': cloudNotes,
      'audios': cloudAudios,
    };
    final merged = _mergeDatabases(oldDb, incoming);
    await prefs.setString('merged_konkor_db_json', json.encode(merged));
    return merged;
  }

  static Map<String, dynamic> _mergeDatabases(Map<String, dynamic> oldDb, Map<String, dynamic> newDb) {
    List<dynamic> mergeList(List<dynamic> oldList, List<dynamic> newList, String idKey) {
      final Map<String, dynamic> map = {};
      for (final item in oldList) {
        final id = item[idKey]?.toString() ?? item.hashCode.toString();
        map[id] = item;
      }
      for (final item in newList) {
        final id = item[idKey]?.toString() ?? item.hashCode.toString();
        map[id] = item;
      }
      return map.values.toList();
    }

    return {
      'meta': newDb['meta'] ?? oldDb['meta'],
      'tests': mergeList(oldDb['tests'] ?? [], newDb['tests'] ?? [], 'کد سوال'),
      'descriptive': mergeList(oldDb['descriptive'] ?? [], newDb['descriptive'] ?? [], 'کد سوال تشریحی'),
      'flashcards': mergeList(oldDb['flashcards'] ?? [], newDb['flashcards'] ?? [], 'کد کارت'),
      'notes': mergeList(oldDb['notes'] ?? [], newDb['notes'] ?? [], 'کد نکته'),
      'audios': mergeList(oldDb['audios'] ?? [], newDb['audios'] ?? [], 'کد صوت'),
    };
  }
}
