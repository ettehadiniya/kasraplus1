import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import '../core/konkor_decryptor.dart';
import '../core/progress_service.dart';
import '../core/voice_service.dart';
import '../models/content_models.dart';
import '../services/study_planner_service.dart';
import '../widgets/active_recall_widget.dart';

class NotesModule extends StatefulWidget {
  final List<GoldenNote> notes;
  final VoidCallback? onProgressChanged;
  const NotesModule({super.key, required this.notes, this.onProgressChanged});

  @override
  State<NotesModule> createState() => _NotesModuleState();
}

class _NotesModuleState extends State<NotesModule> {
  Set<String> _readNotes = {};
  Set<String> _difficultNotes = {};
  String? _mediaCachePath;

  String _selectedBook = 'همه دروس';
  String _selectedModule = 'همه پودمان‌ها';
  String _readFilter = 'همه'; // 'همه' | 'مطالعه‌نشده' | 'مطالعه‌شده'

  @override
  void initState() {
    super.initState();
    _initData();
  }

  @override
  void dispose() {
    VoiceService.stop();
    super.dispose();
  }

  Future<void> _initData() async {
    await VoiceService.loadSavedVoice();
    final readSet = await ProgressService.loadReadNotes(widget.notes);
    final diffSet = await StudyPlannerService.loadDifficultNoteCodes();
    String? cachePath;
    if (!kIsWeb) {
      final dir = await getTemporaryDirectory();
      cachePath = '${dir.path}/konkor_secure_media';
    }
    if (mounted) {
      setState(() {
        _readNotes = readSet;
        _difficultNotes = diffSet;
        _mediaCachePath = cachePath;
      });
    }
  }

  Future<void> _toggleRead(GoldenNote note) async {
    final nextVal = !_readNotes.contains(note.code);
    await ProgressService.toggleNoteRead(note.code, nextVal);
    await StudyPlannerService.enrollOrRemoveNoteInReviewTable(note, nextVal);
    setState(() {
      if (nextVal) {
        _readNotes.add(note.code);
      } else {
        _readNotes.remove(note.code);
      }
    });
    widget.onProgressChanged?.call();
  }

  List<String> get _availableBooks {
    final set = widget.notes
        .map((n) => n.bookName.trim())
        .where((b) => b.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    return ['همه دروس', ...set];
  }

  List<String> get _availableModules {
    final base = _selectedBook == 'همه دروس'
        ? widget.notes
        : widget.notes.where((n) => n.bookName.trim() == _selectedBook);
    final set = base
        .map((n) => n.moduleNumber.trim())
        .where((m) => m.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    return ['همه پودمان‌ها', ...set];
  }

  List<GoldenNote> get _filteredNotes {
    return widget.notes.where((n) {
      final okBook = _selectedBook == 'همه دروس' || n.bookName.trim() == _selectedBook;
      if (!okBook) return false;
      final okMod = _selectedModule == 'همه پودمان‌ها' || n.moduleNumber.trim() == _selectedModule;
      if (!okMod) return false;
      final isRead = _readNotes.contains(n.code);
      if (_readFilter == 'مطالعه‌شده' && !isRead) return false;
      if (_readFilter == 'مطالعه‌نشده' && isRead) return false;
      return true;
    }).toList();
  }

  Widget _buildNoteImage(String fileName) {
    if (fileName.trim().isEmpty) return const SizedBox.shrink();

    final memBytes = KonkorDecryptor.memoryMediaBytes[fileName.trim()];
    if (memBytes != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.memory(memBytes, fit: BoxFit.contain),
      );
    }

    if (!kIsWeb && _mediaCachePath != null) {
      final f = File('$_mediaCachePath/${fileName.trim()}');
      if (f.existsSync()) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.file(f, fit: BoxFit.contain),
        );
      }
    }

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.amber.withOpacity(0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text("تصویر ($fileName) در بسته یافت نشد.", style: const TextStyle(fontSize: 12, color: Colors.amber)),
    );
  }

  Widget _filterChip(String value, String label) {
    final sel = _readFilter == value;
    return ChoiceChip(
      visualDensity: VisualDensity.compact,
      selected: sel,
      selectedColor: const Color(0xFF1E3A8A),
      label: Text(label, style: TextStyle(color: sel ? Colors.white : null, fontSize: 11.5, fontWeight: FontWeight.bold)),
      onSelected: (_) => setState(() => _readFilter = value),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.notes.isEmpty) {
      return const Center(
        child: Text("هنوز خلاصه یا نکته طلایی برای این بخش ثبت نشده است.", style: TextStyle(fontSize: 14)),
      );
    }

    final books = _availableBooks;
    if (!books.contains(_selectedBook)) _selectedBook = 'همه دروس';
    final mods = _availableModules;
    if (!mods.contains(_selectedModule)) _selectedModule = 'همه پودمان‌ها';

    final showBookModFilter = books.length > 2 || mods.length > 2;
    final visibleNotes = _filteredNotes;

    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor.withOpacity(0.85),
            border: Border(bottom: BorderSide(color: const Color(0xFF34D399).withOpacity(0.25))),
          ),
          child: ValueListenableBuilder<TtsVoiceGender>(
            valueListenable: VoiceService.voiceGender,
            builder: (context, gender, _) {
              return Row(
                children: [
                  const Icon(Icons.record_voice_over_rounded, size: 17, color: Color(0xFF34D399)),
                  const SizedBox(width: 6),
                  const Text(
                    "گوینده صوتی:",
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    visualDensity: VisualDensity.compact,
                    selected: gender == TtsVoiceGender.female,
                    selectedColor: const Color(0xFF059669),
                    label: Text(
                      "زن (دلارام)",
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        color: gender == TtsVoiceGender.female ? Colors.white : null,
                      ),
                    ),
                    onSelected: (_) => VoiceService.setVoiceGender(TtsVoiceGender.female),
                  ),
                  const SizedBox(width: 6),
                  ChoiceChip(
                    visualDensity: VisualDensity.compact,
                    selected: gender == TtsVoiceGender.male,
                    selectedColor: const Color(0xFF1E3A8A),
                    label: Text(
                      "مرد (فرید)",
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        color: gender == TtsVoiceGender.male ? Colors.white : null,
                      ),
                    ),
                    onSelected: (_) => VoiceService.setVoiceGender(TtsVoiceGender.male),
                  ),
                ],
              );
            },
          ),
        ),
        if (showBookModFilter)
          Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              border: Border(bottom: BorderSide(color: Colors.amber.withOpacity(0.28))),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: DropdownButtonFormField<String>(
                        value: _selectedBook,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: "انتخاب درس",
                          contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          border: OutlineInputBorder(),
                        ),
                        items: books
                            .map((b) => DropdownMenuItem(
                                  value: b,
                                  child: Text(b, style: const TextStyle(fontSize: 12), overflow: TextOverflow.ellipsis),
                                ))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) {
                            setState(() {
                              _selectedBook = v;
                              _selectedModule = 'همه پودمان‌ها';
                            });
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: DropdownButtonFormField<String>(
                        value: _selectedModule,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: "پودمان",
                          contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          border: OutlineInputBorder(),
                        ),
                        items: mods
                            .map((m) => DropdownMenuItem(
                                  value: m,
                                  child: Text(
                                    m == 'همه پودمان‌ها' ? m : 'پودمان $m',
                                    style: const TextStyle(fontSize: 12),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) {
                            setState(() => _selectedModule = v);
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _filterChip('همه', 'همه (${visibleNotes.length})'),
                            const SizedBox(width: 6),
                            _filterChip('مطالعه‌نشده', 'مطالعه‌نشده'),
                            const SizedBox(width: 6),
                            _filterChip('مطالعه‌شده', 'مطالعه‌شده'),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

        Expanded(
          child: visibleNotes.isEmpty
              ? const Center(
                  child: Text(
                    "در این فیلتر خلاصه درسی یافت نشد.",
                    style: TextStyle(fontSize: 14, color: Colors.grey),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: visibleNotes.length,
                  itemBuilder: (context, idx) {
                    final note = visibleNotes[idx];
                    final isRead = _readNotes.contains(note.code);

                    return Card(
                      margin: const EdgeInsets.only(bottom: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(color: isRead ? Colors.greenAccent : Colors.amber.withOpacity(0.5), width: 1.4),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (showBookModFilter && note.bookName.isNotEmpty) ...[
                              Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                decoration: BoxDecoration(
                                  color: Colors.amber.withOpacity(0.14),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  "${note.bookName}${note.moduleNumber.isNotEmpty ? ' • پودمان ${note.moduleNumber}' : ''}",
                                  style: const TextStyle(fontSize: 11, color: Colors.amber, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(note.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.amber, height: 1.5)),
                                ),
                                Icon(isRead ? Icons.check_circle : Icons.bookmark_border, color: isRead ? Colors.greenAccent : Colors.grey),
                              ],
                            ),
                            const SizedBox(height: 10),
                            if (note.content.isNotEmpty)
                              Text(note.content, style: const TextStyle(fontSize: 17, height: 1.95)),
                            if (note.imageFileName.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              _buildNoteImage(note.imageFileName),
                            ],
                            const SizedBox(height: 14),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              alignment: WrapAlignment.end,
                              children: [
                                ValueListenableBuilder<String?>(
                                  valueListenable: VoiceService.activeSpeakingId,
                                  builder: (context, activeId, _) {
                                    final ttsKey = 'note_${note.code}_${idx}';
                                    final isSpeakingThis = activeId == ttsKey;
                                    final speechText = '${note.title}. ${note.content}'.trim();
                                    return OutlinedButton.icon(
                                      style: OutlinedButton.styleFrom(
                                        side: BorderSide(color: isSpeakingThis ? Colors.amber : const Color(0xFF34D399)),
                                        backgroundColor: isSpeakingThis ? Colors.amber.withOpacity(0.12) : null,
                                      ),
                                      onPressed: speechText.isEmpty
                                          ? null
                                          : () async {
                                              final ok = await VoiceService.toggleSpeak(
                                                itemId: ttsKey,
                                                text: speechText,
                                                lang: 'fa',
                                                noteCode: note.code,
                                              );
                                              if (!ok && context.mounted) {
                                                ScaffoldMessenger.of(context).showSnackBar(
                                                  const SnackBar(
                                                    content: Text("فایل صوتی آفلاین این خلاصه هنوز بارگذاری نشده است (بسته صوتی .konkor را از دکمه + وارد کنید)."),
                                                    duration: Duration(milliseconds: 2400),
                                                  ),
                                                );
                                              }
                                            },
                                      icon: Icon(
                                        isSpeakingThis ? Icons.stop_circle_rounded : Icons.volume_up_rounded,
                                        size: 16,
                                        color: isSpeakingThis ? Colors.amber : const Color(0xFF34D399),
                                      ),
                                      label: Text(
                                        isSpeakingThis ? "توقف خوانش" : "خوانش صوتی",
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: isSpeakingThis ? Colors.amber : const Color(0xFF34D399),
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    side: const BorderSide(color: Color(0xFF38BDF8)),
                                  ),
                                  onPressed: () => showActiveRecallDialog(
                                    context,
                                    title: note.title,
                                    referenceText: note.content,
                                  ),
                                  icon: const Icon(Icons.record_voice_over_rounded, size: 16, color: Color(0xFF38BDF8)),
                                  label: const Text(
                                    "توضیح با صدای بلند",
                                    style: TextStyle(fontSize: 11.5, color: Color(0xFF38BDF8)),
                                  ),
                                ),
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    side: BorderSide(color: _difficultNotes.contains(note.code) ? Colors.orangeAccent : Colors.grey),
                                  ),
                                  onPressed: () async {
                                    await StudyPlannerService.toggleDifficultNote(note.code);
                                    final updatedDiff = await StudyPlannerService.loadDifficultNoteCodes();
                                    setState(() => _difficultNotes = updatedDiff);
                                    if (mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text(updatedDiff.contains(note.code)
                                              ? "به باکس اشتباهات و مطالب دشوار اضافه شد."
                                              : "از باکس مطالب دشوار خارج شد."),
                                          duration: const Duration(milliseconds: 1400),
                                        ),
                                      );
                                    }
                                  },
                                  icon: Icon(
                                    _difficultNotes.contains(note.code) ? Icons.bookmark_added_rounded : Icons.priority_high_rounded,
                                    size: 16,
                                    color: _difficultNotes.contains(note.code) ? Colors.orangeAccent : Colors.grey,
                                  ),
                                  label: Text(
                                    _difficultNotes.contains(note.code) ? "مطلب دشوار" : "افزودن به دشوارها",
                                    style: TextStyle(fontSize: 11.5, color: _difficultNotes.contains(note.code) ? Colors.orangeAccent : Colors.grey),
                                  ),
                                ),
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: isRead ? const Color(0xFF059669) : const Color(0xFF881337),
                                  ),
                                  onPressed: () => _toggleRead(note),
                                  icon: Icon(isRead ? Icons.done_all : Icons.check, size: 17, color: Colors.white),
                                  label: Text(
                                    isRead ? "مطالعه شد (در جدول مرور)" : "ثبت مطالعه و ارسال به جدول مرور",
                                    style: const TextStyle(color: Colors.white, fontSize: 11.5),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
