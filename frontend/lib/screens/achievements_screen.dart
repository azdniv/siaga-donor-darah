import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/strings.dart';
import '../models/donor_profile.dart';
import '../models/donor_stats.dart';
import '../providers/auth_provider.dart';
import '../services/api_client.dart';
import '../services/donor_service.dart';
import '../services/invitation_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';
import '../widgets/donor_card.dart';
import '../widgets/motion.dart';
import '../widgets/request_widgets.dart';

/// Kartu donor, level, lencana, dan papan peringkat.
class AchievementsScreen extends StatefulWidget {
  const AchievementsScreen({super.key});

  @override
  State<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends State<AchievementsScreen> {
  late final DonorService _service;
  late final InvitationService _invitations;
  DonorStats? _stats;
  Leaderboard? _board;
  DonorProfile? _profile;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  static const _badgeIcons = {
    'first_donation': Icons.favorite_rounded,
    'five_donations': Icons.workspace_premium_rounded,
    'ten_donations': Icons.military_tech_rounded,
    'quick_responder': Icons.bolt_rounded,
    'critical_hero': Icons.emergency_rounded,
    'reliable': Icons.verified_rounded,
  };

  @override
  void initState() {
    super.initState();
    final api = context.read<ApiClient>();
    _service = DonorService(api);
    _invitations = InvitationService(api);
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _stats == null;
      _error = null;
    });
    try {
      final r = await Future.wait([
        _service.stats(),
        _service.leaderboard(),
        _invitations.profile(),
      ]);
      if (!mounted) return;
      setState(() {
        _stats = r[0] as DonorStats;
        _board = r[1] as Leaderboard;
        _profile = r[2] as DonorProfile?;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  Future<void> _toggleAnonymous(bool value) async {
    setState(() => _saving = true);
    try {
      await _service.setAnonymous(value);
      await _load();
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _sectionTitle(String text, {String? trailing}) => Row(
        children: [
          Expanded(
            child: Text(text,
                style:
                    const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          ),
          if (trailing != null)
            Text(trailing,
                style: TextStyle(
                    fontSize: 12.5,
                    color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ],
      );

  Widget _levelCard(DonorStats s) {
    final scheme = Theme.of(context).colorScheme;
    final lvl = s.level;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: scheme.primaryContainer,
                child: Text('${lvl.number}',
                    style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 18,
                        color: scheme.onPrimaryContainer)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.tr('lv_${lvl.number}'),
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 17)),
                    Text(
                      lvl.maxLevel
                          ? context.tr('ach_max')
                          : context.tr('ach_next', {
                              'n': lvl.remaining,
                              'level': context.tr('lv_${lvl.number + 1}'),
                            }),
                      style: TextStyle(
                          fontSize: 12.5, color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: lvl.fraction(s.donations)),
            duration: const Duration(milliseconds: 800),
            curve: Curves.easeOutCubic,
            builder: (_, v, __) => ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(value: v, minHeight: 10),
            ),
          ),
        ],
      ),
    );
  }

  void _showBadge(DonorBadge b) {
    final scheme = Theme.of(context).colorScheme;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _BadgeMedal(
                icon: _badgeIcons[b.key] ?? Icons.star_rounded,
                earned: b.earned,
                size: 84),
            const SizedBox(height: 14),
            Text(ctx.tr('bd_${b.key}'),
                style:
                    const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(ctx.tr('bd_${b.key}_desc'),
                textAlign: TextAlign.center,
                style: TextStyle(color: scheme.onSurfaceVariant)),
            const SizedBox(height: 14),
            Text(
              b.earned
                  ? ctx.tr('ach_done')
                  : ctx.tr('ach_progress',
                      {'a': b.current, 'b': b.target}),
              style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: b.earned ? ctx.palette.success : scheme.primary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _badges(DonorStats s) {
    final scheme = Theme.of(context).colorScheme;
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 0.86,
      children: [
        for (final b in s.badges)
          AppCard(
            padding: const EdgeInsets.all(10),
            onTap: () => _showBadge(b),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _BadgeMedal(
                    icon: _badgeIcons[b.key] ?? Icons.star_rounded,
                    earned: b.earned),
                const SizedBox(height: 8),
                Text(context.tr('bd_${b.key}'),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: b.earned
                            ? scheme.onSurface
                            : scheme.onSurfaceVariant)),
                if (!b.earned)
                  Text('${b.current}/${b.target}',
                      style: TextStyle(
                          fontSize: 11, color: scheme.onSurfaceVariant)),
              ],
            ),
          ),
      ],
    );
  }

  Widget _rankBadge(int rank) {
    final scheme = Theme.of(context).colorScheme;
    const medals = {
      1: Color(0xFFFFB300),
      2: Color(0xFF9E9E9E),
      3: Color(0xFFB8733B),
    };
    final color = medals[rank];
    return Container(
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color ?? scheme.surfaceContainerHighest,
      ),
      child: color != null
          ? const Icon(Icons.emoji_events_rounded,
              size: 19, color: Colors.white)
          : Text('$rank',
              style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: scheme.onSurfaceVariant)),
    );
  }

  Widget _boardRow(LeaderboardEntry e) {
    final scheme = Theme.of(context).colorScheme;
    final shownName = e.name ?? context.tr('lb_anonymous');
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: e.isMe
            ? scheme.primaryContainer.withValues(alpha: 0.6)
            : scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: e.isMe ? scheme.primary : scheme.outlineVariant),
      ),
      child: Row(
        children: [
          _rankBadge(e.rank),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(shownName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontStyle: e.name == null
                                  ? FontStyle.italic
                                  : FontStyle.normal)),
                    ),
                    if (e.isMe) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: scheme.primary,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(context.tr('lb_you'),
                            style: TextStyle(
                                color: scheme.onPrimary,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800)),
                      ),
                    ],
                  ],
                ),
                Text(context.tr('lv_${e.level}'),
                    style: TextStyle(
                        fontSize: 12, color: scheme.onSurfaceVariant)),
              ],
            ),
          ),
          Text(context.tr('lb_times', {'n': e.total}),
              style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }

  Widget _leaderboard(DonorStats s) {
    final board = _board!;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppCard(
          padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(context.tr('lb_anon_title'),
                style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(context.tr('lb_anon_desc'),
                style: TextStyle(
                    fontSize: 12.5, color: scheme.onSurfaceVariant)),
            value: s.anonymous,
            onChanged: _saving ? null : _toggleAnonymous,
          ),
        ),
        const SizedBox(height: 12),
        if (board.items.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Center(
              child: Text(context.tr('lb_empty'),
                  style: TextStyle(color: scheme.onSurfaceVariant)),
            ),
          )
        else
          for (final e in board.items) _boardRow(e),
        if (board.meOutsideTop != null) ...[
          Center(
              child: Icon(Icons.more_vert_rounded, color: scheme.outline)),
          _boardRow(board.meOutsideTop!),
        ],
      ],
    );
  }

  Widget _content() {
    final s = _stats!;
    final user = context.read<AuthProvider>().user;
    final blocks = <Widget>[
      DonorCard(
        name: user?.name ?? '-',
        bloodLabel: _profile?.bloodLabel ?? '-',
        memberId: user?.id ?? 0,
        levelName: context.tr('lv_${s.level.number}'),
        levelNumber: s.level.number,
        donations: s.donations,
        lastDonation: s.lastDonatedAt,
      ),
      _levelCard(s),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(context.tr('ach_badges'),
              trailing: context.tr('ach_earned',
                  {'a': s.earnedCount, 'b': s.badges.length})),
          const SizedBox(height: 12),
          _badges(s),
        ],
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(context.tr('lb_title'),
              trailing: s.rank == null
                  ? context.tr('lb_no_rank')
                  : '${context.tr('lb_your_rank')}: #${s.rank}'),
          const SizedBox(height: 12),
          _leaderboard(s),
        ],
      ),
    ];
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      itemCount: blocks.length,
      separatorBuilder: (_, __) => const SizedBox(height: 20),
      itemBuilder: (_, i) => FadeSlideIn(
          delay: Duration(milliseconds: 70 * i), child: blocks[i]),
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget body;
    if (_loading) {
      body = const CardSkeletonList();
    } else if (_error != null && _stats == null) {
      body = ListView(children: [LoadError(message: _error!, onRetry: _load)]);
    } else {
      body = _content();
    }
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('ach_title'))),
      body: RefreshIndicator(onRefresh: _load, child: body),
    );
  }
}

/// Medali lencana: berwarna bila sudah diraih, abu-abu bila belum.
class _BadgeMedal extends StatelessWidget {
  final IconData icon;
  final bool earned;
  final double size;

  const _BadgeMedal({required this.icon, required this.earned, this.size = 52});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: earned
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [palette.heroStart, palette.heroEnd],
              )
            : null,
        color: earned ? null : scheme.surfaceContainerHighest,
        boxShadow: earned
            ? [
                BoxShadow(
                  color: palette.heroStart.withValues(alpha: 0.35),
                  blurRadius: 12,
                  offset: const Offset(0, 5),
                ),
              ]
            : null,
      ),
      child: Icon(icon,
          size: size * 0.5,
          color: earned ? Colors.white : scheme.outline),
    );
  }
}
