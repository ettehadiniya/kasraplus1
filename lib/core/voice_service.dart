import 'dart:async';
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'edge_tts_stub.dart' if (dart.library.io) 'edge_tts_io.dart' as edge_tts;
import 'konkor_decryptor.dart';

enum TtsVoiceGender { female, male }

/// سرویس خوانش صوتی عصبی (Microsoft Edge Neural TTS) با قابلیت انتخاب گوینده زن/مرد
/// و پشتیبان خودکار Google TTS با دانلود مستقیم MP3 (سازگار با اندروید، ویندوز و وب)
class VoiceService {
  static const String _prefGenderKey = 'kasra_tts_voice_gender';
  static final AudioPlayer _player = AudioPlayer();
  static final ValueNotifier<String?> activeSpeakingId = ValueNotifier<String?>(null);
  static final ValueNotifier<TtsVoiceGender> voiceGender =
      ValueNotifier<TtsVoiceGender>(TtsVoiceGender.female);

  static bool _stopRequested = false;
  static bool _loadedPrefs = false;
  static int _chunkCounter = 0;

  static Future<void> loadSavedVoice() async {
    if (_loadedPrefs) return;
    _loadedPrefs = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefGenderKey);
      if (saved == 'male') {
        voiceGender.value = TtsVoiceGender.male;
      } else {
        voiceGender.value = TtsVoiceGender.female;
      }
    } catch (_) {}
  }

  static Future<void> setVoiceGender(TtsVoiceGender gender) async {
    voiceGender.value = gender;
    _loadedPrefs = true;
    await stop();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefGenderKey,
        gender == TtsVoiceGender.male ? 'male' : 'female',
      );
    } catch (_) {}
  }

  static String _resolveEdgeVoice(String lang, TtsVoiceGender gender) {
    if (lang.toLowerCase().startsWith('en')) {
      return gender == TtsVoiceGender.male ? 'en-US-GuyNeural' : 'en-US-JennyNeural';
    }
    return gender == TtsVoiceGender.male ? 'fa-IR-FaridNeural' : 'fa-IR-DilaraNeural';
  }

  static String _resolveXmlLang(String lang) {
    return lang.toLowerCase().startsWith('en') ? 'en-US' : 'fa-IR';
  }

  /// پاک‌سازی ایموجی‌ها، بولت‌ها و علائم اضافه برای خوانش روان و طبیعی
  static String _sanitizeForSpeech(String raw) {
    var clean = raw
        .replaceAll(RegExp(r'[•▪▫●○◆◇■□✅❌🔥🎯💡🔊🎧📘📙📒📕🔑⭐★☆⚠️🔒🔓📌🧠❤️🏃‍♂️🤸‍♂️🤾‍♂️⚽🏛️☮️⚖️🤝📈🥊🐎🛡️🤼‍♂️🏹💼📊👨‍👩‍👧‍👦]'), ' ')
        .replaceAll('|', '، ')
        .replaceAll('≠', ' متفاوت است با ')
        .replaceAll('←', ' به ')
        .replaceAll('→', ' به ')
        .replaceAll(RegExp(r'[_*#`~]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return clean;
  }

  /// تقسیم متن طولانی به قطعات مناسب بدون بریدن وسط کلمات
  static List<String> _splitIntoChunks(String text, {int maxLen = 600}) {
    final clean = _sanitizeForSpeech(text);
    if (clean.isEmpty) return [];

    final rawSentences = clean.split(RegExp(r'(?<=[.!؟\n؛:])\s+'));
    final List<String> chunks = [];
    final current = StringBuffer();

    for (final s in rawSentences) {
      final sentence = s.trim();
      if (sentence.isEmpty) continue;

      if (sentence.length > maxLen) {
        if (current.isNotEmpty) {
          chunks.add(current.toString().trim());
          current.clear();
        }
        final words = sentence.split(' ');
        final buf = StringBuffer();
        for (final w in words) {
          if (buf.length + w.length + 1 > maxLen && buf.isNotEmpty) {
            chunks.add(buf.toString().trim());
            buf.clear();
          }
          if (buf.isNotEmpty) buf.write(' ');
          buf.write(w);
        }
        if (buf.isNotEmpty) chunks.add(buf.toString().trim());
      } else if (current.length + sentence.length + 1 > maxLen && current.isNotEmpty) {
        chunks.add(current.toString().trim());
        current.clear();
        current.write(sentence);
      } else {
        if (current.isNotEmpty) current.write(' ');
        current.write(sentence);
      }
    }
    if (current.isNotEmpty) {
      chunks.add(current.toString().trim());
    }
    return chunks;
  }

  static Future<void> stop() async {
    _stopRequested = true;
    try {
      await _player.stop();
    } catch (_) {}
    activeSpeakingId.value = null;
  }

  static Future<bool> _playBytes(Uint8List bytes, {int timeoutSeconds = 60}) async {
    if (bytes.isEmpty) return false;
    try {
      _chunkCounter++;
      final uniqueName = 'kasra_tts_${DateTime.now().millisecondsSinceEpoch}_$_chunkCounter.mp3';
      final tempPath = kIsWeb ? null : await edge_tts.writeTempMp3(bytes, uniqueName);
      if (_stopRequested) return false;

      if (tempPath != null) {
        await _playAndWait(DeviceFileSource(tempPath), timeoutSeconds: timeoutSeconds);
        return true;
      }
      await _playAndWait(BytesSource(bytes), timeoutSeconds: timeoutSeconds);
      return true;
    } catch (_) {
      try {
        await _playAndWait(BytesSource(bytes), timeoutSeconds: timeoutSeconds);
        return true;
      } catch (_) {
        return false;
      }
    }
  }

  static Future<void> _playAndWait(Source source, {int timeoutSeconds = 60}) async {
    final completer = Completer<void>();
    late final StreamSubscription<void> sub;
    sub = _player.onPlayerComplete.listen((_) {
      if (!completer.isCompleted) completer.complete();
    });
    try {
      await _player.play(source);
      await completer.future.timeout(Duration(seconds: timeoutSeconds), onTimeout: () {});
    } finally {
      await sub.cancel();
    }
  }

  /// دانلود مستقیم MP3 از Google Translate TTS با هدر مرورگر (رفع خطای 403 و پخش ناموفق در ویندوز/اندروید)
  static Future<Uint8List?> _fetchGoogleTtsBytes(String chunk, String lang) async {
    try {
      final encoded = Uri.encodeComponent(chunk);
      final uri = Uri.parse(
        'https://translate.google.com/translate_tts?ie=UTF-8&client=tw-ob&tl=$lang&q=$encoded',
      );
      final res = await http.get(
        uri,
        headers: {
          'User-Agent':
              'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0.0.0 Safari/537.36',
          'Referer': 'https://translate.google.com/',
          'Accept': 'audio/mpeg,audio/*;q=0.9,*/*;q=0.8',
        },
      ).timeout(const Duration(seconds: 12));
      if (res.statusCode == 200 && res.bodyBytes.length > 100) {
        return res.bodyBytes;
      }
    } catch (_) {}
    return null;
  }

  /// پخش صوتی متن فارسی یا انگلیسی؛ در صورت لمس مجدد همان آیتم، پخش متوقف می‌شود
  static String _safeNoteCode(String code) {
    return code.trim().replaceAll(RegExp(r'[\\/:*?"<>|\s]+'), '_');
  }

  static List<String> _offlineAudioCandidates(String noteCode, TtsVoiceGender gender) {
    final sc = _safeNoteCode(noteCode);
    if (sc.isEmpty) return const [];
    final primary = gender == TtsVoiceGender.male ? 'male' : 'female';
    final secondary = gender == TtsVoiceGender.male ? 'female' : 'male';
    return [
      'tts_note_${sc}_$primary.mp3',
      'tts_note_$sc.mp3',
      'tts_note_${sc}_$secondary.mp3',
      '$sc.mp3',
    ];
  }

  static Future<bool> _tryPlayOfflineNoteAudio(String noteCode, String itemId) async {
    final candidates = _offlineAudioCandidates(noteCode, voiceGender.value);
    if (candidates.isEmpty) return false;

    for (final name in candidates) {
      final memBytes = KonkorDecryptor.memoryMediaBytes[name];
      if (memBytes != null && memBytes.length > 100) {
        if (_stopRequested || activeSpeakingId.value != itemId) return false;
        final ok = await _playBytes(memBytes, timeoutSeconds: 300);
        if (ok) return true;
      }
    }

    if (!kIsWeb) {
      final localPath = await edge_tts.findOfflineAudioPath(candidates);
      if (localPath != null) {
        if (_stopRequested || activeSpeakingId.value != itemId) return false;
        try {
          await _playAndWait(DeviceFileSource(localPath), timeoutSeconds: 300);
          return true;
        } catch (_) {}
      }
    }
    return false;
  }

  static Future<bool> toggleSpeak({
    required String itemId,
    required String text,
    String lang = 'fa',
    String? noteCode,
  }) async {
    if (activeSpeakingId.value == itemId) {
      await stop();
      return true;
    }

    await loadSavedVoice();
    await stop();

    final clean = _sanitizeForSpeech(text);
    if (clean.isEmpty) return false;

    _stopRequested = false;
    activeSpeakingId.value = itemId;

    final voiceName = _resolveEdgeVoice(lang, voiceGender.value);
    final xmlLang = _resolveXmlLang(lang);
    bool playedAnyChunk = false;

    try {
      // اولویت صفر (۱۰۰٪ آفلاین و بدون نیاز به اینترنت): پخش فایل MP3 بسته صوتی (.konkor)
      if (noteCode != null && noteCode.trim().isNotEmpty) {
        final offlineOk = await _tryPlayOfflineNoteAudio(noteCode, itemId);
        if (offlineOk) {
          if (activeSpeakingId.value == itemId) {
            activeSpeakingId.value = null;
          }
          return true;
        }
      }

      // اولویت اول: Microsoft Edge Neural TTS (صدای طبیعی دلارام / فرید)
      if (!kIsWeb) {
        final neuralChunks = _splitIntoChunks(clean, maxLen: 600);
        bool edgeSucceeded = true;

        for (int i = 0; i < neuralChunks.length; i++) {
          if (_stopRequested || activeSpeakingId.value != itemId) break;
          final mp3Bytes = await edge_tts.synthesizeEdgeTts(
            text: neuralChunks[i],
            voiceName: voiceName,
            xmlLang: xmlLang,
          );
          if (_stopRequested || activeSpeakingId.value != itemId) break;

          if (mp3Bytes != null && mp3Bytes.isNotEmpty) {
            final ok = await _playBytes(mp3Bytes, timeoutSeconds: 90);
            if (ok) {
              playedAnyChunk = true;
            } else {
              edgeSucceeded = false;
              break;
            }
          } else {
            edgeSucceeded = false;
            break;
          }
        }

        if (edgeSucceeded && playedAnyChunk) {
          if (activeSpeakingId.value == itemId) {
            activeSpeakingId.value = null;
          }
          return true;
        }
      }

      // پشتیبان خودکار: دانلود مستقیم MP3 از Google TTS
      if (!_stopRequested && activeSpeakingId.value == itemId) {
        final fallbackChunks = _splitIntoChunks(clean, maxLen: 165);
        for (final chunk in fallbackChunks) {
          if (_stopRequested || activeSpeakingId.value != itemId) break;
          if (!kIsWeb) {
            final bytes = await _fetchGoogleTtsBytes(chunk, lang);
            if (_stopRequested || activeSpeakingId.value != itemId) break;
            if (bytes != null && bytes.isNotEmpty) {
              final ok = await _playBytes(bytes, timeoutSeconds: 25);
              if (ok) playedAnyChunk = true;
            }
          } else {
            final encoded = Uri.encodeComponent(chunk);
            final ttsUrl =
                'https://translate.google.com/translate_tts?ie=UTF-8&client=tw-ob&tl=$lang&q=$encoded';
            await _playAndWait(UrlSource(ttsUrl), timeoutSeconds: 22);
            playedAnyChunk = true;
          }
        }
      }

      if (activeSpeakingId.value == itemId) {
        activeSpeakingId.value = null;
      }
      return playedAnyChunk;
    } catch (_) {
      activeSpeakingId.value = null;
      return false;
    }
  }
}
