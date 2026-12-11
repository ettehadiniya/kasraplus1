import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:path_provider/path_provider.dart';

const String _trustedClientToken = '6A5AA1D4EAFF4E9FB37E23D68491D6F4';
const String _secMsGecVersion = '1-143.0.3650.75';

String? lastEdgeTtsError;

String _generateSecMsGec() {
  final unixSeconds = DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000;
  final winSeconds = unixSeconds + 11644473600;
  final roundedSeconds = winSeconds - (winSeconds % 300);
  final ticks = roundedSeconds * 10000000;
  final strToHash = '$ticks$_trustedClientToken';
  return sha256.convert(utf8.encode(strToHash)).toString().toUpperCase();
}

String _randomHex32({bool upper = false}) {
  final rnd = Random.secure();
  final buf = StringBuffer();
  for (int i = 0; i < 32; i++) {
    buf.write(rnd.nextInt(16).toRadixString(16));
  }
  final res = buf.toString();
  return upper ? res.toUpperCase() : res;
}

String _escapeXml(String input) {
  return input
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&apos;');
}

/// تبدیل متن به صوت MP3 با سرویس رایگان Microsoft Edge Neural TTS
Future<Uint8List?> synthesizeEdgeTts({
  required String text,
  required String voiceName,
  required String xmlLang,
  String rate = '+0%',
}) async {
  lastEdgeTtsError = null;
  WebSocket? ws;
  try {
    final connId = _randomHex32();
    final reqId = _randomHex32();
    final muid = _randomHex32(upper: true);
    final gec = _generateSecMsGec();
    final url =
        'wss://speech.platform.bing.com/consumer/speech/synthesize/readaloud/edge/v1'
        '?TrustedClientToken=$_trustedClientToken'
        '&Sec-MS-GEC=$gec'
        '&Sec-MS-GEC-Version=$_secMsGecVersion'
        '&ConnectionId=$connId';

    ws = await WebSocket.connect(
      url,
      headers: {
        'Pragma': 'no-cache',
        'Cache-Control': 'no-cache',
        'Origin': 'chrome-extension://jdiccldimpdaibmpdkjnbmckianbfold',
        'User-Agent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/143.0.0.0 Safari/537.36 Edg/143.0.0.0',
        'Accept-Encoding': 'gzip, deflate, br, zstd',
        'Accept-Language': 'en-US,en;q=0.9',
        'Cookie': 'muid=$muid;',
      },
    ).timeout(const Duration(seconds: 12));

    final timestamp = DateTime.now().toUtc().toIso8601String();
    final configMsg =
        'X-Timestamp:$timestamp\r\n'
        'Content-Type:application/json; charset=utf-8\r\n'
        'Path:speech.config\r\n\r\n'
        '{"context":{"synthesis":{"audio":{"metadataoptions":{"sentenceBoundaryEnabled":"false","wordBoundaryEnabled":"false"},"outputFormat":"audio-24khz-48kbitrate-mono-mp3"}}}}\r\n';
    ws.add(configMsg);

    final escaped = _escapeXml(text);
    final ssml =
        "<speak version='1.0' xmlns='http://www.w3.org/2001/10/synthesis' xml:lang='$xmlLang'>"
        "<voice name='$voiceName'>"
        "<prosody pitch='+0Hz' rate='$rate' volume='+0%'>$escaped</prosody>"
        "</voice></speak>";

    final ssmlMsg =
        'X-RequestId:$reqId\r\n'
        'Content-Type:application/ssml+xml\r\n'
        'X-Timestamp:$timestamp\r\n'
        'Path:ssml\r\n\r\n'
        '$ssml';
    ws.add(ssmlMsg);

    final audioBuilder = BytesBuilder(copy: false);
    final completer = Completer<Uint8List?>();

    ws.listen(
      (dynamic data) {
        if (data is String) {
          if (data.contains('Path:turn.end')) {
            if (!completer.isCompleted) {
              final bytes = audioBuilder.takeBytes();
              completer.complete(bytes.isEmpty ? null : bytes);
            }
          }
        } else if (data is List<int>) {
          if (data.length > 2) {
            final headerLen = (data[0] << 8) | data[1];
            if (data.length > 2 + headerLen) {
              final headerStr = utf8.decode(
                data.sublist(2, 2 + headerLen),
                allowMalformed: true,
              );
              if (headerStr.contains('Path:audio')) {
                audioBuilder.add(data.sublist(2 + headerLen));
              }
            }
          }
        }
      },
      onError: (e) {
        lastEdgeTtsError = 'WS stream error: $e';
        if (!completer.isCompleted) completer.complete(null);
      },
      onDone: () {
        if (!completer.isCompleted) {
          final bytes = audioBuilder.takeBytes();
          completer.complete(bytes.isEmpty ? null : bytes);
        }
      },
      cancelOnError: true,
    );

    final result = await completer.future.timeout(
      const Duration(seconds: 22),
      onTimeout: () {
        lastEdgeTtsError = 'Timeout waiting for audio';
        return null;
      },
    );
    await ws.close();
    if (result == null || result.isEmpty) {
      lastEdgeTtsError ??= 'Empty audio response';
    }
    return result;
  } catch (e) {
    lastEdgeTtsError = '$e';
    try {
      await ws?.close();
    } catch (_) {}
    return null;
  }
}

Future<String?> writeTempMp3(Uint8List bytes, String fileName) async {
  try {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}${Platform.pathSeparator}$fileName');
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  } catch (_) {
    return null;
  }
}

Future<String?> findOfflineAudioPath(List<String> candidateNames) async {
  try {
    final cacheDir = await getTemporaryDirectory();
    final mediaDir = '${cacheDir.path}${Platform.pathSeparator}konkor_secure_media';
    for (final name in candidateNames) {
      final f = File('$mediaDir${Platform.pathSeparator}$name');
      if (await f.exists() && await f.length() > 100) {
        return f.path;
      }
    }
  } catch (_) {}
  return null;
}
