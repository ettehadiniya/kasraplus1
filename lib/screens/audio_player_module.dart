import 'dart:async';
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

  late final StreamSubscription<PlayerState> _stateSub;
  late final StreamSubscription<Duration> _durSub;
  late final StreamSubscription<Duration> _posSub;
  late final StreamSubscription<void> _completeSub;

  String _selectedBook = 'همه دروس';
  String _selectedModule = 'همه پودمان‌ها';

  List<Map<String, dynamic>> _activeQueue = [];
  int _currentIndex = -1;
  bool _autoPlayNext = true;
  bool _isLoadingAudio = false;
  PlayerState _playerState = PlayerState.stopped;
  Duration _duration = Duration.zero;
  Duration _position = Duration.zero;
  double _speed = 1.0;

  @override
  void initState() {
    super.initState();
    _stateSub = _player.onPlayerStateChanged.listen((state) {
      if (mounted) setState(() => _playerState = state);
    });
    _durSub = _player.onDurationChanged.listen((d) {
      if (mounted) setState(() => _duration = d);
    });
    _posSub = _player.onPositionChanged.listen((p) {
      if (mounted) setState(() => _position = p);
    });
    _completeSub = _player.onPlayerComplete.listen((_) {
      _handleTrackCompleted();
    });
  }

  @override
  void dispose() {
    _stateSub.cancel();
    _durSub.cancel();
    _posSub.cancel();
    _completeSub.cancel();
    _player.dispose();
    super.dispose();
  }

  String _itemTitle(Map<String, dynamic> item) {
    final t = item['عنوان درس']?.toString().trim() ??
        item['عنوان']?.toString().trim() ??
        '';
    return t.isNotEmpty ? t : 'فایل صوتی آموزشی';
  }

  String _itemSource(Map<String, dynamic> item) {
    return (item['نام فایل صوتی']?.toString() ??
            item['لینک صوت']?.toString() ??
            '')
        .trim();
  }

  String _itemBook(Map<String, dynamic> item) {
    return (item['نام کتاب']?.toString() ?? '').trim();
  }

  String _itemModule(Map<String, dynamic> item) {
    final m = (item['پودمان']?.toString() ?? '').trim();
    return m.isEmpty ? 'عمومی' : m;
  }

  List<String> get _availableBooks {
    final set = widget.audios
        .map(_itemBook)
        .where((b) => b.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    return ['همه دروس', ...set];
  }

  List<String> get _availableModules {
    final base = _selectedBook == 'همه دروس'
        ? widget.audios
        : widget.audios.where((a) => _itemBook(a) == _selectedBook);
    final set = base.map(_itemModule).toSet().toList()
      ..sort((a, b) {
        final na = int.tryParse(a);
        final nb = int.tryParse(b);
        if (na != null && nb != null) return na.compareTo(nb);
        return a.compareTo(b);
      });
    return ['همه پودمان‌ها', ...set];
  }

  List<Map<String, dynamic>> get _filteredAudios {
    final list = widget.audios.where((item) {
      if (_selectedBook != 'همه دروس' && _itemBook(item) != _selectedBook) {
        return false;
      }
      if (_selectedModule != 'همه پودمان‌ها' &&
          _itemModule(item) != _selectedModule) {
        return false;
      }
      return true;
    }).toList();

    list.sort((a, b) {
      final bCmp = _itemBook(a).compareTo(_itemBook(b));
      if (bCmp != 0) return bCmp;
      final ma = _itemModule(a);
      final mb = _itemModule(b);
      final na = int.tryParse(ma);
      final nb = int.tryParse(mb);
      if (na != null && nb != null && na != nb) return na.compareTo(nb);
      return ma.compareTo(mb);
    });
    return list;
  }

  /// گروه‌بندی فایل‌های صوتی فیلترشده به تفکیک کتاب و پودمان
  List<({String groupKey, String book, String module, List<Map<String, dynamic>> items})>
      _buildModuleGroups(List<Map<String, dynamic>> items) {
    final Map<String, List<Map<String, dynamic>>> grouped = {};
    final Map<String, ({String book, String module})> meta = {};

    for (final item in items) {
      final book = _itemBook(item);
      final mod = _itemModule(item);
      final key = '$book|||$mod';
      grouped.putIfAbsent(key, () => []).add(item);
      meta[key] = (book: book, module: mod);
    }

    return grouped.entries.map((e) {
      final m = meta[e.key]!;
      return (
        groupKey: e.key,
        book: m.book,
        module: m.module,
        items: e.value,
      );
    }).toList();
  }

  Future<void> _handleTrackCompleted() async {
    if (!_autoPlayNext) {
      if (mounted) {
        setState(() {
          _playerState = PlayerState.completed;
          _position = _duration;
        });
      }
      return;
    }

    if (_currentIndex >= 0 && _currentIndex + 1 < _activeQueue.length) {
      await _playQueueIndex(_currentIndex + 1);
    } else if (mounted) {
      setState(() {
        _playerState = PlayerState.completed;
        _position = _duration;
      });
    }
  }

  Future<void> _startPlaylist(
    List<Map<String, dynamic>> queue, {
    int startIndex = 0,
  }) async {
    if (queue.isEmpty) return;
    final safeIdx = startIndex.clamp(0, queue.length - 1);
    setState(() {
      _activeQueue = List<Map<String, dynamic>>.from(queue);
    });
    await _playQueueIndex(safeIdx);
  }

  Future<void> _playQueueIndex(int index) async {
    if (index < 0 || index >= _activeQueue.length) return;
    final item = _activeQueue[index];
    final trimmed = _itemSource(item);
    if (trimmed.isEmpty) return;

    setState(() {
      _isLoadingAudio = true;
      _currentIndex = index;
      _position = Duration.zero;
      _duration = Duration.zero;
    });

    try {
      await _player.stop();
      if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
        await _player.play(UrlSource(trimmed));
      } else if (kIsWeb) {
        final bytes = KonkorDecryptor.memoryMediaBytes[trimmed];
        if (bytes == null) {
          throw Exception("فایل صوتی $trimmed در بسته آفلاین یافت نشد.");
        }
        await _player.play(BytesSource(bytes));
      } else {
        final memBytes = KonkorDecryptor.memoryMediaBytes[trimmed];
        final cacheDir = await getTemporaryDirectory();
        final path = '${cacheDir.path}${Platform.pathSeparator}konkor_secure_media${Platform.pathSeparator}$trimmed';
        if (File(path).existsSync()) {
          await _player.play(DeviceFileSource(path));
        } else if (memBytes != null) {
          await _player.play(BytesSource(memBytes));
        } else {
          throw Exception("فایل صوتی $trimmed هنوز بارگذاری نشده است.");
        }
      }
      await _player.setPlaybackRate(_speed);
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

  Future<void> _togglePlayPause() async {
    if (_currentIndex < 0 || _currentIndex >= _activeQueue.length) return;
    if (_playerState == PlayerState.playing) {
      await _player.pause();
    } else if (_playerState == PlayerState.paused) {
      await _player.resume();
    } else {
      await _playQueueIndex(_currentIndex);
    }
  }

  Future<void> _seekRelative(int seconds) async {
    if (_duration == Duration.zero) return;
    final nextMs = (_position.inMilliseconds + seconds * 1000)
        .clamp(0, _duration.inMilliseconds);
    await _player.seek(Duration(milliseconds: nextMs));
  }

  Future<void> _cycleSpeed() async {
    const speeds = [0.75, 1.0, 1.25, 1.5, 2.0];
    final idx = speeds.indexOf(_speed);
    final nextSpeed = speeds[(idx + 1) % speeds.length];
    await _player.setPlaybackRate(nextSpeed);
    if (mounted) setState(() => _speed = nextSpeed);
  }

  String _formatDuration(Duration d) {
    final totalSec = d.inSeconds;
    final mins = (totalSec ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSec % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  bool _isCurrentItem(Map<String, dynamic> item) {
    if (_currentIndex < 0 || _currentIndex >= _activeQueue.length) return false;
    final cur = _activeQueue[_currentIndex];
    return _itemSource(cur) == _itemSource(item) &&
        _itemTitle(cur) == _itemTitle(item);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.audios.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            "هنوز فایل صوتی بارگذاری نشده است.\nمی‌توانید بسته صوتی (.konkor) را از دکمه + بالای صفحه وارد کنید یا مطالب آنلاین را دریافت نمایید.",
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey, height: 1.7),
          ),
        ),
      );
    }

    final books = _availableBooks;
    if (!books.contains(_selectedBook)) _selectedBook = 'همه دروس';
    final mods = _availableModules;
    if (!mods.contains(_selectedModule)) _selectedModule = 'همه پودمان‌ها';

    final filtered = _filteredAudios;
    final groups = _buildModuleGroups(filtered);
    final showFilters = books.length > 2 || mods.length > 2;
    final currentTrack =
        (_currentIndex >= 0 && _currentIndex < _activeQueue.length)
            ? _activeQueue[_currentIndex]
            : null;

    return Column(
      children: [
        if (_isLoadingAudio) const LinearProgressIndicator(color: Colors.amber),

        // نوار فیلتر درس و پودمان + دکمه پخش پشت سر هم
        Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            border: Border(
              bottom: BorderSide(color: Colors.amber.withOpacity(0.28)),
            ),
          ),
          child: Column(
            children: [
              if (showFilters) ...[
                Row(
                  children: [
                    if (books.length > 2)
                      Expanded(
                        flex: 3,
                        child: DropdownButtonFormField<String>(
                          value: _selectedBook,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: "انتخاب درس",
                            contentPadding: EdgeInsets.symmetric(
                                horizontal: 10, vertical: 8),
                            border: OutlineInputBorder(),
                          ),
                          items: books
                              .map((b) => DropdownMenuItem(
                                    value: b,
                                    child: Text(
                                      b,
                                      style: const TextStyle(fontSize: 12),
                                      overflow: TextOverflow.ellipsis,
                                    ),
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
                    if (books.length > 2 && mods.length > 2)
                      const SizedBox(width: 8),
                    if (mods.length > 2)
                      Expanded(
                        flex: 2,
                        child: DropdownButtonFormField<String>(
                          value: _selectedModule,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: "پودمان",
                            contentPadding: EdgeInsets.symmetric(
                                horizontal: 10, vertical: 8),
                            border: OutlineInputBorder(),
                          ),
                          items: mods
                              .map((m) => DropdownMenuItem(
                                    value: m,
                                    child: Text(
                                      m == 'همه پودمان‌ها'
                                          ? m
                                          : (m == 'عمومی' ? m : 'پودمان $m'),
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
                const SizedBox(height: 10),
              ],
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF059669),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: filtered.isEmpty
                          ? null
                          : () => _startPlaylist(filtered, startIndex: 0),
                      icon: const Icon(Icons.playlist_play_rounded, size: 22),
                      label: Text(
                        _selectedModule == 'همه پودمان‌ها'
                            ? "پخش پشت سر هم همه (${filtered.length} فایل)"
                            : "پخش پشت سر هم پودمان $_selectedModule (${filtered.length} فایل)",
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilterChip(
                    selected: _autoPlayNext,
                    selectedColor: const Color(0xFF1E3A8A),
                    checkmarkColor: Colors.amber,
                    label: Text(
                      "پخش خودکار بعدی",
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: _autoPlayNext ? Colors.white : null,
                      ),
                    ),
                    onSelected: (v) => setState(() => _autoPlayNext = v),
                  ),
                ],
              ),
            ],
          ),
        ),

        // لیست گروه‌بندی‌شده به تفکیک پودمان‌ها
        Expanded(
          child: filtered.isEmpty
              ? const Center(
                  child: Text(
                    "در این فیلتر فایل صوتی یافت نشد.",
                    style: TextStyle(color: Colors.grey, fontSize: 13.5),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(14),
                  itemCount: groups.length,
                  itemBuilder: (_, gIdx) {
                    final group = groups[gIdx];
                    final headerTitle =
                        "${group.book.isNotEmpty ? '${group.book} • ' : ''}${group.module == 'عمومی' ? 'عمومی' : 'پودمان ${group.module}'}";

                    return Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Colors.amber.withOpacity(0.32),
                          width: 1.2,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // هدر هر پودمان همراه با دکمه پخش پشت سر هم همان پودمان
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF0F172A), Color(0xFF1E3A8A)],
                              ),
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(15),
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.library_music_rounded,
                                    color: Colors.amber, size: 18),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    "$headerTitle (${group.items.length} فایل)",
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                TextButton.icon(
                                  style: TextButton.styleFrom(
                                    foregroundColor: Colors.amber,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 4),
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  onPressed: () => _startPlaylist(
                                    group.items,
                                    startIndex: 0,
                                  ),
                                  icon: const Icon(Icons.play_arrow_rounded,
                                      size: 18),
                                  label: const Text(
                                    "پخش پودمان",
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // آیتم‌های صوتی این پودمان
                          ...group.items.asMap().entries.map((entry) {
                            final localIdx = entry.key;
                            final item = entry.value;
                            final title = _itemTitle(item);
                            final src = _itemSource(item);
                            final isOnline = src.startsWith('http');
                            final isActive = _isCurrentItem(item);
                            final isPlayingThis =
                                isActive && _playerState == PlayerState.playing;

                            return Container(
                              decoration: BoxDecoration(
                                color: isActive
                                    ? Colors.amber.withOpacity(0.10)
                                    : null,
                                border: localIdx == 0
                                    ? null
                                    : Border(
                                        top: BorderSide(
                                          color: Colors.grey.withOpacity(0.18),
                                        ),
                                      ),
                              ),
                              child: ListTile(
                                dense: true,
                                leading: CircleAvatar(
                                  radius: 17,
                                  backgroundColor: isActive
                                      ? const Color(0xFF059669)
                                      : (isOnline
                                          ? const Color(0xFF0284C7)
                                          : const Color(0xFF881337)),
                                  child: Icon(
                                    isPlayingThis
                                        ? Icons.graphic_eq_rounded
                                        : (isOnline
                                            ? Icons.cloud_queue_rounded
                                            : Icons.play_arrow_rounded),
                                    color: Colors.white,
                                    size: 19,
                                  ),
                                ),
                                title: Text(
                                  "${localIdx + 1}. $title",
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                    color: isActive ? Colors.amber : null,
                                  ),
                                ),
                                subtitle: Text(
                                  isOnline ? "پخش آنلاین" : "پخش آفلاین",
                                  style: const TextStyle(fontSize: 11),
                                ),
                                trailing: Icon(
                                  isPlayingThis
                                      ? Icons.pause_circle_filled_rounded
                                      : Icons.play_circle_outline_rounded,
                                  color: Colors.amber,
                                  size: 26,
                                ),
                                onTap: () {
                                  if (isActive) {
                                    _togglePlayPause();
                                  } else {
                                    _startPlaylist(
                                      group.items,
                                      startIndex: localIdx,
                                    );
                                  }
                                },
                              ),
                            );
                          }),
                        ],
                      ),
                    );
                  },
                ),
        ),

        // پلیر داخلی کامل در پایین صفحه
        if (currentTrack != null)
          Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            decoration: BoxDecoration(
              color: const Color(0xFF0B1120),
              border: Border(
                top: BorderSide(color: Colors.amber.withOpacity(0.55), width: 1.4),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    const Icon(Icons.headphones_rounded,
                        color: Colors.amber, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _itemTitle(currentTrack),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.amber,
                              fontSize: 12.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            "فایل ${_currentIndex + 1} از ${_activeQueue.length}${_itemBook(currentTrack).isNotEmpty ? ' • ${_itemBook(currentTrack)}' : ''} • پودمان ${_itemModule(currentTrack)}",
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 10.8,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: _cycleSpeed,
                      style: TextButton.styleFrom(
                        minimumSize: const Size(44, 32),
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                      ),
                      child: Text(
                        "${_speed}x",
                        style: const TextStyle(
                          color: Colors.greenAccent,
                          fontWeight: FontWeight.bold,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.close_rounded,
                          color: Colors.redAccent, size: 20),
                      onPressed: () async {
                        await _player.stop();
                        if (mounted) {
                          setState(() {
                            _currentIndex = -1;
                            _activeQueue = [];
                            _position = Duration.zero;
                            _duration = Duration.zero;
                          });
                        }
                      },
                    ),
                  ],
                ),

                // نوار زمان قابل جابه‌جایی
                Row(
                  children: [
                    Text(
                      _formatDuration(_position),
                      style: const TextStyle(color: Colors.white70, fontSize: 10.5),
                    ),
                    Expanded(
                      child: SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 3,
                          thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 6),
                        ),
                        child: Slider(
                          activeColor: Colors.amber,
                          inactiveColor: Colors.white24,
                          min: 0,
                          max: _duration.inMilliseconds > 0
                              ? _duration.inMilliseconds.toDouble()
                              : 1.0,
                          value: _position.inMilliseconds
                              .clamp(
                                0,
                                _duration.inMilliseconds > 0
                                    ? _duration.inMilliseconds
                                    : 1,
                              )
                              .toDouble(),
                          onChanged: (val) async {
                            await _player
                                .seek(Duration(milliseconds: val.round()));
                          },
                        ),
                      ),
                    ),
                    Text(
                      _formatDuration(_duration),
                      style: const TextStyle(color: Colors.white70, fontSize: 10.5),
                    ),
                  ],
                ),

                // دکمه‌های کنترل پخش (قبلی، ۱۰ ثانیه عقب، پخش/مکث، ۱۰ ثانیه جلو، بعدی)
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      tooltip: "فایل قبلی",
                      icon: const Icon(Icons.skip_previous_rounded,
                          color: Colors.white),
                      onPressed: _currentIndex > 0
                          ? () => _playQueueIndex(_currentIndex - 1)
                          : null,
                    ),
                    IconButton(
                      tooltip: "۱۰ ثانیه عقب",
                      icon: const Icon(Icons.replay_10_rounded,
                          color: Colors.white70),
                      onPressed: () => _seekRelative(-10),
                    ),
                    const SizedBox(width: 6),
                    CircleAvatar(
                      radius: 22,
                      backgroundColor: const Color(0xFF059669),
                      child: IconButton(
                        icon: Icon(
                          _playerState == PlayerState.playing
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          color: Colors.white,
                          size: 26,
                        ),
                        onPressed: _togglePlayPause,
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      tooltip: "۱۰ ثانیه جلو",
                      icon: const Icon(Icons.forward_10_rounded,
                          color: Colors.white70),
                      onPressed: () => _seekRelative(10),
                    ),
                    IconButton(
                      tooltip: "فایل بعدی",
                      icon: const Icon(Icons.skip_next_rounded,
                          color: Colors.white),
                      onPressed: _currentIndex + 1 < _activeQueue.length
                          ? () => _playQueueIndex(_currentIndex + 1)
                          : null,
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}
