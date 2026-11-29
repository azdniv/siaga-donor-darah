int _toInt(dynamic v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;

/// Level donor beserta progres menuju level berikutnya.
class DonorLevel {
  final int number;
  final int currentMin;
  final int? nextLevelAt;
  final int remaining;
  final bool maxLevel;

  const DonorLevel({
    required this.number,
    required this.currentMin,
    required this.nextLevelAt,
    required this.remaining,
    required this.maxLevel,
  });

  /// Pecahan progres 0..1 di dalam level saat ini.
  double fraction(int donations) {
    if (nextLevelAt == null) return 1;
    final span = nextLevelAt! - currentMin;
    if (span <= 0) return 1;
    return ((donations - currentMin) / span).clamp(0.0, 1.0);
  }

  factory DonorLevel.fromJson(Map<String, dynamic> json) => DonorLevel(
        number: _toInt(json['number']),
        currentMin: _toInt(json['current_min']),
        nextLevelAt:
            json['next_level_at'] == null ? null : _toInt(json['next_level_at']),
        remaining: _toInt(json['remaining']),
        maxLevel: json['max_level'] == true,
      );
}

/// Satu lencana beserta progresnya.
class DonorBadge {
  final String key;
  final int current;
  final int target;
  final bool earned;

  const DonorBadge({
    required this.key,
    required this.current,
    required this.target,
    required this.earned,
  });

  factory DonorBadge.fromJson(Map<String, dynamic> json) => DonorBadge(
        key: json['key'] as String,
        current: _toInt(json['current']),
        target: _toInt(json['target']),
        earned: json['earned'] == true,
      );
}

/// Statistik pencapaian donor.
class DonorStats {
  final int donations;
  final DateTime? lastDonatedAt;
  final DonorLevel level;
  final List<DonorBadge> badges;
  final int? rank;
  final bool anonymous;

  const DonorStats({
    required this.donations,
    required this.lastDonatedAt,
    required this.level,
    required this.badges,
    required this.rank,
    required this.anonymous,
  });

  int get earnedCount => badges.where((b) => b.earned).length;

  factory DonorStats.fromJson(Map<String, dynamic> json) {
    final last = json['last_donated_at'];
    return DonorStats(
      donations: _toInt(json['donations']),
      lastDonatedAt: last is String ? DateTime.parse(last) : null,
      level: DonorLevel.fromJson(json['level'] as Map<String, dynamic>),
      badges: (json['badges'] as List<dynamic>)
          .map((e) => DonorBadge.fromJson(e as Map<String, dynamic>))
          .toList(),
      rank: json['rank'] == null ? null : _toInt(json['rank']),
      anonymous: json['anonymous'] == true,
    );
  }
}

/// Satu baris papan peringkat. [name] kosong bila pemiliknya memilih anonim.
class LeaderboardEntry {
  final int rank;
  final int total;
  final int level;
  final bool isMe;
  final bool anonymous;
  final String? name;

  const LeaderboardEntry({
    required this.rank,
    required this.total,
    required this.level,
    required this.isMe,
    required this.anonymous,
    required this.name,
  });

  factory LeaderboardEntry.fromJson(Map<String, dynamic> json) =>
      LeaderboardEntry(
        rank: _toInt(json['rank']),
        total: _toInt(json['total']),
        level: _toInt(json['level']),
        isMe: json['is_me'] == true,
        anonymous: json['anonymous'] == true,
        name: json['name'] as String?,
      );
}

class Leaderboard {
  final List<LeaderboardEntry> items;
  final LeaderboardEntry? meOutsideTop;

  const Leaderboard({required this.items, required this.meOutsideTop});

  factory Leaderboard.fromJson(Map<String, dynamic> json) {
    final out = json['me_outside_top'];
    return Leaderboard(
      items: (json['items'] as List<dynamic>)
          .map((e) => LeaderboardEntry.fromJson(e as Map<String, dynamic>))
          .toList(),
      meOutsideTop: out is Map<String, dynamic>
          ? LeaderboardEntry.fromJson({
              ...out,
              'is_me': true,
              'anonymous': false,
              'name': null,
            })
          : null,
    );
  }
}
