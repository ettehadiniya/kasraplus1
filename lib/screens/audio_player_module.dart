import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import '../core/konkor_decryptor.dart';

class AudioPlayerModule extends StatefulWidget {
  final List<Map<String, dynamic>> audios;
  const AudioPlayerModule({super.key, required this.audios});

  @override
  State<AudioPlayerModule> createState() => _AudioPlayerModuleState();
}

class _AudioPlayerModuleState extends State<AudioPlayerModule> {
  final AudioPlayer _player = AudioPlayer();
  String? _playingTitle;
  bool _isLoadingAudio = false;
  double _speed = 1.0;

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<void> _playAudio(String fileOrUrl, String title) async {
    final trimmed = fileOrUrl.trim();
    if (trimmed.isEmpty) return;

    setState(() => _isLoadingAudio = true);
    try {
      await _player.stop();
      if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
        // پخش آنلاین از فضای ابری
        await _player.play(UrlSource(trimmed));
      } else if (kIsWeb) {
        final bytes = KonkorDecryptor.memoryMediaBytes[trimmed];
        if (bytes == null) {
          throw Exception("فایل صوتی $trimmed در بسته آفلاین یافت نشد.");
        }
        await _player.play(BytesSource(bytes));
      } else {
        final cacheDir = await getTemporaryDirectory();
        final path = '${cacheDir.path}/konkor_secure_media/$trimmed';
        if (!File(path).existsSync()) {
          throw Exception("فایل صوتی $trimmed هنوز بارگذاری نشده است.");
        }
        await _player.play(DeviceFileSource(path));
      }
      await _player.setPlaybackRate(_speed);
      if (mounted) setState(() => _playingTitle = title);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("خطا در پخش صوت: $e")),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoadingAudio = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.audios.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            "هنوز فایل صوتی بارگذاری نشده است.\nمی‌توانید بسته صوتی (.konkor) را وارد کنید یا از دکمه «آپدیت محتوا» فایل‌های صوتی آنلاین را دریافت نمایید.",
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey, height: 1.7),
          ),
        ),
      );
    }

    return Column(
      children: [
        if (_isLoadingAudio) const LinearProgressIndicator(color: Colors.amber),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: widget.audios.length,
            itemBuilder: (_, idx) {
              final item = widget.audios[idx];
              final title = item['عنوان درس']?.toString() ?? 'پادکست آموزشی';
              final fileOrUrl = item['نام فایل صوتی']?.toString() ?? item['لینک صوت']?.toString() ?? '';
              final isOnline = fileOrUrl.trim().startsWith('http');
              final book = item['نام کتاب']?.toString() ?? '';
              final mod = item['پودمان']?.toString() ?? '';

              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: isOnline ? const Color(0xFF0284C7) : const Color(0xFF881337),
                    child: Icon(isOnline ? Icons.cloud_queue_rounded : Icons.play_arrow_rounded, color: Colors.white),
                  ),
                  title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
                  subtitle: Text(
                    "${book.isNotEmpty ? '$book • ' : ''}${mod.isNotEmpty ? 'پودمان $mod • ' : ''}${isOnline ? 'پخش آنلاین ابری' : 'پخش آفلاین'}",
                    style: const TextStyle(fontSize: 11.5),
                  ),
                  trailing: const Icon(Icons.play_circle_outline_rounded, color: Colors.amber),
                  onTap: () => _playAudio(fileOrUrl, title),
                ),
              );
            },
          ),
        ),
        if (_playingTitle != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            color: const Color(0xFF0B1120),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(child: Text("🎧 در حال پخش: $_playingTitle", style: const TextStyle(color: Colors.amber, fontSize: 12.5))),
                TextButton(
                  onPressed: () async {
                    final nextSpeed = _speed == 1.0 ? 1.5 : (_speed == 1.5 ? 2.0 : 1.0);
                    await _player.setPlaybackRate(nextSpeed);
                    setState(() => _speed = nextSpeed);
                  },
                  child: Text("${_speed}x", style: const TextStyle(color: Colors.greenAccent, fontWeight: FontWeight.bold)),
                ),
                IconButton(
                  icon: const Icon(Icons.stop_circle, color: Colors.redAccent),
                  onPressed: () async {
                    await _player.stop();
                    setState(() => _playingTitle = null);
                  },
                ),
              ],
            ),
          ),
      ],
    );
  }
}
