import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/konkor_decryptor.dart';
import '../core/progress_service.dart';
import '../models/content_models.dart';
import '../widgets/active_recall_widget.dart';

class DescriptiveModule extends StatefulWidget {
  final List<DescriptiveQuestion> items;
  final VoidCallback? onProgressChanged;
  const DescriptiveModule({super.key, required this.items, this.onProgressChanged});

  @override
  State<DescriptiveModule> createState() => _DescriptiveModuleState();
}

class _DescriptiveModuleState extends State<DescriptiveModule> {
  final Set<String> _revealed = {};
  Set<String> _learned = {};
  String? _mediaCachePath;

  @override
  void initState() {
    super.initState();
    _initData();
  }

  Future<void> _initData() async {
    final prefs = await SharedPreferences.getInstance();
    final Set<String> done = {};
    for (final q in widget.items) {
      if (prefs.getBool('desc_done_${q.code}') == true) done.add(q.code);
    }
    String? cachePath;
    if (!kIsWeb) {
      final dir = await getTemporaryDirectory();
      cachePath = '${dir.path}/konkor_secure_media';
    }
    if (mounted) {
      setState(() {
        _learned = done;
        _mediaCachePath = cachePath;
      });
    }
  }

  Future<void> _toggleLearned(String code) async {
    final prefs = await SharedPreferences.getInstance();
    final nextVal = !_learned.contains(code);
    await prefs.setBool('desc_done_$code', nextVal);
    if (nextVal) ProgressService.recordDailyActivity(weight: 1);
    setState(() {
      if (nextVal) {
        _learned.add(code);
      } else {
        _learned.remove(code);
      }
    });
    widget.onProgressChanged?.call();
  }

  Widget _buildImage(String fileName) {
    if (fileName.trim().isEmpty) return const SizedBox.shrink();
    final memBytes = KonkorDecryptor.memoryMediaBytes[fileName.trim()];
    if (memBytes != null) {
      return ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.memory(memBytes, fit: BoxFit.contain));
    }
    if (!kIsWeb && _mediaCachePath != null) {
      final f = File('$_mediaCachePath/${fileName.trim()}');
      if (f.existsSync()) {
        return ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.file(f, fit: BoxFit.contain));
      }
    }
    return const SizedBox.shrink();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) {
      return const Center(child: Text("هنوز نمونه سوال تشریحی امتحانی برای این پودمان ثبت نشده است."));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: widget.items.length,
      itemBuilder: (context, idx) {
        final q = widget.items[idx];
        final isShown = _revealed.contains(q.code);
        final isDone = _learned.contains(q.code);

        return Card(
          margin: const EdgeInsets.only(bottom: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: isDone ? Colors.greenAccent : Colors.indigoAccent.withOpacity(0.45), width: 1.4),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(color: Colors.amber.withOpacity(0.18), borderRadius: BorderRadius.circular(8)),
                      child: Text("سوال ${idx + 1}  •  بارم: ${q.score}", style: const TextStyle(fontSize: 11.5, color: Colors.amber, fontWeight: FontWeight.bold)),
                    ),
                    Icon(isDone ? Icons.check_circle : Icons.edit_note_rounded, color: isDone ? Colors.greenAccent : Colors.grey),
                  ],
                ),
                const SizedBox(height: 12),
                Text(q.questionText, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, height: 1.7)),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1E3A8A)),
                      onPressed: () {
                        setState(() {
                          if (isShown) {
                            _revealed.remove(q.code);
                          } else {
                            _revealed.add(q.code);
                          }
                        });
                      },
                      icon: Icon(isShown ? Icons.visibility_off : Icons.visibility, size: 17, color: Colors.white),
                      label: Text(isShown ? "مخفی کردن پاسخ" : "مشاهده پاسخ تشریحی", style: const TextStyle(color: Colors.white, fontSize: 12)),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(side: const BorderSide(color: Color(0xFF38BDF8))),
                      onPressed: () => showActiveRecallDialog(
                        context,
                        title: q.questionText,
                        referenceText: q.answerText,
                      ),
                      icon: const Icon(Icons.record_voice_over_rounded, size: 16, color: Color(0xFF38BDF8)),
                      label: const Text("بازگویی با صدای بلند", style: TextStyle(fontSize: 12, color: Color(0xFF38BDF8))),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _toggleLearned(q.code),
                      icon: Icon(isDone ? Icons.done_all : Icons.check, size: 16, color: isDone ? Colors.green : Colors.amber),
                      label: Text(isDone ? "یاد گرفتم" : "ثبت یادگیری", style: TextStyle(fontSize: 12, color: isDone ? Colors.green : Colors.amber)),
                    ),
                  ],
                ),
                if (isShown) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.green.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: const Border(right: BorderSide(color: Colors.green, width: 4)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text("پاسخ تشریحی استاندارد:", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green, fontSize: 13)),
                        const SizedBox(height: 6),
                        Text(q.answerText, style: const TextStyle(fontSize: 13.5, height: 1.7)),
                        if (q.imageFileName.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          _buildImage(q.imageFileName),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
