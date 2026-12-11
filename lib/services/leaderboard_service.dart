import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class LeaderboardEntry {
  final int rank;
  final String studentId;
  final String nickname;
  final int points;
  final int streakDays;
  final double weeklyPercent;
  final double accuracyPercent;
  final String updatedAt;

  const LeaderboardEntry({
    required this.rank,
    required this.studentId,
    required this.nickname,
    required this.points,
    required this.streakDays,
    required this.weeklyPercent,
    required this.accuracyPercent,
    required this.updatedAt,
  });

  factory LeaderboardEntry.fromJson(Map<String, dynamic> json) {
    return LeaderboardEntry(
      rank: (json['rank'] as num?)?.toInt() ?? 0,
      studentId: json['studentId']?.toString() ?? '',
      nickname: json['nickname']?.toString() ?? 'هنرجو',
      points: (json['points'] as num?)?.toInt() ?? 0,
      streakDays: (json['streakDays'] as num?)?.toInt() ?? 0,
      weeklyPercent: (json['weeklyPercent'] as num?)?.toDouble() ?? 0.0,
      accuracyPercent: (json['accuracyPercent'] as num?)?.toDouble() ?? 0.0,
      updatedAt: json['updatedAt']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'rank': rank,
        'studentId': studentId,
        'nickname': nickname,
        'points': points,
        'streakDays': streakDays,
        'weeklyPercent': weeklyPercent,
        'accuracyPercent': accuracyPercent,
        'updatedAt': updatedAt,
      };
}

class LeaderboardService {
  /// آدرس Web App منتشرشده از Google Apps Script را اینجا قرار دهید
  static const String webAppUrl =
      'https://script.google.com/macros/s/AKfycbwBP1CNDKfR2PK6Gg3U_2oslYfeaQtRhvOcNfOoyXdNj0Kc9Vspd3Bqzy3wtG0zEoTV/exec';

  static const String _prefStudentId = 'kasra_league_student_id_v1';
  static const String _prefNickname = 'kasra_league_nickname_v1';
  static const String _prefCachedBoard = 'kasra_league_cached_board_v1';
  static const String _prefCustomUrl = 'kasra_league_custom_url_v1';

  static Future<String> getEffectiveUrl() async {
    final prefs = await SharedPreferences.getInstance();
    final custom = prefs.getString(_prefCustomUrl)?.trim() ?? '';
    if (custom.isNotEmpty) return custom;
    return webAppUrl.trim();
  }

  static Future<void> setCustomUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefCustomUrl, url.trim());
  }

  static Future<String> getOrCreateStudentId() async {
    final prefs = await SharedPreferences.getInstance();
    var id = prefs.getString(_prefStudentId);
    if (id == null || id.trim().isEmpty) {
      id = 'STU_${DateTime.now().millisecondsSinceEpoch}';
      await prefs.setString(_prefStudentId, id);
    }
    return id;
  }

  static Future<String> getNickname() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_prefNickname) ?? 'هنرجوی کسری';
  }

  static Future<void> setNickname(String name) async {
    final clean = name.trim().isEmpty ? 'هنرجوی کسری' : name.trim();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefNickname, clean);
  }

  static int calculateLeaguePoints({
    required int streakDays,
    required double weeklyPercent,
    required double accuracyPercent,
    required int masteredCards,
    required int readNotes,
  }) {
    final streakScore = streakDays * 25;
    final weeklyScore = (weeklyPercent * 3).round();
    final accuracyScore = (accuracyPercent * 2).round();
    final contentScore = (masteredCards * 5) + (readNotes * 3);
    return streakScore + weeklyScore + accuracyScore + contentScore;
  }

  static Future<List<LeaderboardEntry>> submitScoreAndFetchBoard({
    required int points,
    required int streakDays,
    required double weeklyPercent,
    required double accuracyPercent,
    int limit = 50,
  }) async {
    final url = await getEffectiveUrl();
    if (url.contains('REPLACE_WITH_YOUR_DEPLOYMENT_ID') || url.isEmpty) {
      return loadCachedLeaderboard();
    }

    final studentId = await getOrCreateStudentId();
    final nickname = await getNickname();

    try {
      final response = await http
          .post(
            Uri.parse(url),
            headers: {'Content-Type': 'application/json; charset=utf-8'},
            body: json.encode({
              'action': 'submit',
              'student_id': studentId,
              'nickname': nickname,
              'points': points,
              'streak_days': streakDays,
              'weekly_percent': weeklyPercent,
              'accuracy_percent': accuracyPercent,
              'updated_at': DateTime.now().toIso8601String(),
              'limit': limit,
            }),
          )
          .timeout(const Duration(seconds: 12));

      if (response.statusCode == 200 || response.statusCode == 302) {
        final location = response.headers['location'];
        final finalBody = (response.statusCode == 302 && location != null && location.isNotEmpty)
            ? (await http.get(Uri.parse(location)).timeout(const Duration(seconds: 12))).body
            : response.body;

        final decoded = json.decode(finalBody) as Map<String, dynamic>;
        final rawList = (decoded['leaderboard'] as List<dynamic>? ?? const []);
        final entries = rawList
            .map((e) => LeaderboardEntry.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();

        await _cacheLeaderboard(entries);
        return entries;
      }
    } catch (_) {}

    return loadCachedLeaderboard();
  }

  static Future<List<LeaderboardEntry>> fetchLeaderboard({int limit = 50}) async {
    final url = await getEffectiveUrl();
    if (url.contains('REPLACE_WITH_YOUR_DEPLOYMENT_ID') || url.isEmpty) {
      return loadCachedLeaderboard();
    }

    try {
      final uri = Uri.parse(url).replace(queryParameters: {
        'action': 'leaderboard',
        'limit': '$limit',
      });
      final response = await http.get(uri).timeout(const Duration(seconds: 12));
      if (response.statusCode == 200) {
        final decoded = json.decode(response.body) as Map<String, dynamic>;
        final rawList = (decoded['leaderboard'] as List<dynamic>? ?? const []);
        final entries = rawList
            .map((e) => LeaderboardEntry.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        await _cacheLeaderboard(entries);
        return entries;
      }
    } catch (_) {}

    return loadCachedLeaderboard();
  }

  static Future<void> _cacheLeaderboard(List<LeaderboardEntry> entries) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _prefCachedBoard,
      json.encode(entries.map((e) => e.toJson()).toList()),
    );
  }

  static Future<List<LeaderboardEntry>> loadCachedLeaderboard() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefCachedBoard);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = json.decode(raw) as List<dynamic>;
      return list
          .map((e) => LeaderboardEntry.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return const [];
    }
  }
}
