import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../l10n/strings.dart';
import '../models/donor_profile.dart';
import '../providers/auth_provider.dart';
import '../providers/notification_provider.dart';
import '../services/api_client.dart';
import '../services/invitation_service.dart';
import '../services/request_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/app_widgets.dart';
import '../widgets/blood_drop.dart';
import '../widgets/motion.dart';
import '../widgets/next_event_card.dart';
import 'create_request_screen.dart';
import 'donor_profile_screen.dart';
import 'education_screen.dart';
import 'eligibility_check_screen.dart';
import 'events_screen.dart';

/// Angka ringkas untuk kartu statistik di beranda.
class _Summary {
  final int donations;
  final int pendingInvites;
  final int activeRequests;

  const _Summary(this.donations, this.pendingInvites, this.activeRequests);
}

/// Beranda untuk pengguna biasa: dasbor ringkas.
class HomeTab extends StatefulWidget {
  /// Pindah ke tab lain (0 beranda, 1 permintaan, 2 undangan, 3 profil).
  final void Function(int index) onGoToTab;

  const HomeTab({super.key, required this.onGoToTab});

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  late final InvitationService _invitations;
  late final RequestService _requests;
  late final NotificationProvider _notif;
  int _notifVersion = 0;

  _Summary? _summary;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    final api = context.read<ApiClient>();
    _invitations = InvitationService(api);
    _requests = RequestService(api);
    _notif = context.read<NotificationProvider>();
    _notifVersion = _notif.version;
    _notif.addListener(_onNotif);
    _load();
  }

  @override
  void dispose() {
    _notif.removeListener(_onNotif);
    super.dispose();
  }

  void _onNotif() {
    if (_notif.version != _notifVersion) {
      _notifVersion = _notif.version;
      _load();
    }
  }

  Future<void> _load() async {
    try {
      final invites = await _invitations.invitations();
      final history = await _invitations.history();
      final mine = await _requests.mine();
      if (!mounted) return;
      setState(() {
        _summary = _Summary(
          history.length,
          invites.where((i) => i.canRespond).length,
          mine.where((r) => r.isActive).length,
        );
        _loading = false;
      });
    } on ApiException {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _refresh() async {
    try {
      await context.read<AuthProvider>().refreshUser();
    } on ApiException {
      // Abaikan: data lama tetap ditampilkan.
    }
    await _load();
  }

  Future<void> _openDonorProfile() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => const DonorProfileScreen()),
    );
    if (mounted) _load();
  }

  Future<void> _newRequest() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const CreateRequestScreen()),
    );
    if (created == true) {
      widget.onGoToTab(1);
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    if (user == null) return const SizedBox.shrink();
    final profile = user.donor;

    final ready = profile != null &&
        profile.isAvailable &&
        profile.canDonateNow(AppConfig.donorIntervalDays);

    final tipIndex = DateTime.now().day % 5 + 1;

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          FadeSlideIn(
            child: _Hero(name: user.name, profile: profile, ready: ready),
          ),
          const SizedBox(height: 16),
          FadeSlideIn(
            delay: const Duration(milliseconds: 80),
            child: IntrinsicHeight(
              child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _ActionTile(
                    icon: Icons.add_circle_outline_rounded,
                    label: context.tr('qa_request'),
                    filled: true,
                    onTap: _newRequest,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _ActionTile(
                    icon: Icons.place_outlined,
                    label: context.tr('qa_sites'),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const EventsScreen()),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _ActionTile(
                    icon: Icons.fact_check_outlined,
                    label: context.tr('qa_eligibility'),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                          builder: (_) => const EligibilityCheckScreen()),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _ActionTile(
                    icon: Icons.menu_book_outlined,
                    label: context.tr('qa_education'),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                          builder: (_) => const EducationScreen()),
                    ),
                  ),
                ),
              ],
            ),
            ),
          ),
          const SizedBox(height: 16),
          FadeSlideIn(
            delay: const Duration(milliseconds: 140),
            child: Row(
              children: [
                Expanded(
                  child: _StatTile(
                    icon: Icons.favorite_rounded,
                    value: _summary?.donations,
                    loading: _loading,
                    label: context.tr('stat_donations'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _StatTile(
                    icon: Icons.mail_rounded,
                    value: _summary?.pendingInvites,
                    loading: _loading,
                    label: context.tr('stat_invites'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _StatTile(
                    icon: Icons.water_drop_rounded,
                    value: _summary?.activeRequests,
                    loading: _loading,
                    label: context.tr('stat_requests'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          FadeSlideIn(
            delay: const Duration(milliseconds: 200),
            child: profile == null
                ? _BecomeDonorCard(onTap: _openDonorProfile)
                : profile.bloodKnown
                    ? _EligibilityCard(profile: profile)
                    : _UnknownBloodCard(onTap: _openDonorProfile),
          ),
          const SizedBox(height: 14),
          const FadeSlideIn(
            delay: Duration(milliseconds: 260),
            child: NextEventCard(),
          ),
          const SizedBox(height: 14),
          FadeSlideIn(
            delay: const Duration(milliseconds: 340),
            child: _TipCard(text: context.tr('tip_$tipIndex')),
          ),
        ],
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  final String name;
  final DonorProfile? profile;
  final bool ready;

  const _Hero({required this.name, required this.profile, required this.ready});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final String status;
    final IconData statusIcon;
    if (profile == null) {
      status = '';
      statusIcon = Icons.info_outline;
    } else if (!profile!.bloodKnown) {
      status = context.tr('home_unknown_blood');
      statusIcon = Icons.help_outline_rounded;
    } else if (ready) {
      status = context.tr('home_ready');
      statusIcon = Icons.check_circle_outline;
    } else {
      status = context.tr('home_not_ready');
      statusIcon = Icons.pause_circle_outline;
    }

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [palette.heroStart, palette.heroEnd],
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: palette.heroStart.withValues(alpha: 0.35),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr('hello'),
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 14),
                if (profile != null)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(statusIcon, size: 16, color: Colors.white),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          status,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          BloodDrop(
            label: profile?.bloodLabel ?? '',
            height: 108,
            fill: Colors.white,
            textColor: palette.heroStart,
          ),
        ],
      ),
    );
  }
}

class _BecomeDonorCard extends StatelessWidget {
  final VoidCallback onTap;

  const _BecomeDonorCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AppCard(
      color: scheme.primaryContainer,
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
      child: Row(
        children: [
          Icon(Icons.volunteer_activism, color: scheme.primary, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr('become_donor'),
                  style: TextStyle(
                    color: scheme.onPrimaryContainer,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  context.tr('become_donor_short'),
                  style: TextStyle(
                      color: scheme.onPrimaryContainer, fontSize: 13),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            style: FilledButton.styleFrom(
                minimumSize: const Size(0, 40),
                padding: const EdgeInsets.symmetric(horizontal: 16)),
            onPressed: onTap,
            child: Text(context.tr('complete_short')),
          ),
        ],
      ),
    );
  }
}

/// Untuk pendonor yang belum tahu golongan darahnya.
class _UnknownBloodCard extends StatelessWidget {
  final VoidCallback onTap;

  const _UnknownBloodCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.palette;
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.help_outline_rounded, color: palette.warning),
              const SizedBox(width: 10),
              Expanded(
                child: Text(context.tr('unknown_blood_title'),
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 16)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(context.tr('unknown_blood_desc'),
              style: TextStyle(color: scheme.onSurfaceVariant, height: 1.4)),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: context.tr('unknown_blood_sites'),
                  icon: Icons.place_outlined,
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const EventsScreen()),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              TextButton(
                  onPressed: onTap,
                  child: Text(context.tr('unknown_blood_update'))),
            ],
          ),
        ],
      ),
    );
  }
}

class _EligibilityCard extends StatelessWidget {
  final DonorProfile profile;

  const _EligibilityCard({required this.profile});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.palette;
    const interval = AppConfig.donorIntervalDays;

    final next = profile.nextEligibleDate(interval);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final eligible = profile.canDonateNow(interval);
    final daysLeft = eligible || next == null ? 0 : next.difference(today).inDays;
    final progress =
        eligible ? 1.0 : ((interval - daysLeft) / interval).clamp(0.0, 1.0);
    final ringColor = eligible ? palette.success : palette.warning;

    return AppCard(
      child: Row(
        children: [
          SizedBox(
            width: 76,
            height: 76,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: progress),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOutCubic,
              builder: (context, value, _) => Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: 76,
                    height: 76,
                    child: CircularProgressIndicator(
                      value: value,
                      strokeWidth: 8,
                      strokeCap: StrokeCap.round,
                      color: ringColor,
                      backgroundColor: scheme.surfaceContainerHighest,
                    ),
                  ),
                  eligible
                      ? Icon(Icons.check_rounded, size: 34, color: ringColor)
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '$daysLeft',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: scheme.onSurface,
                                height: 1,
                              ),
                            ),
                            Text(
                              'hari',
                              style: TextStyle(
                                fontSize: 11,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  eligible
                      ? context.tr('eligible_now')
                      : context.tr('eligible_in', {'days': daysLeft}),
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  eligible || next == null
                      ? context.tr('eligible_now_desc')
                      : context.tr('eligible_from', {'date': formatDate(next)}),
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final IconData icon;
  final int? value;
  final bool loading;
  final String label;

  const _StatTile({
    required this.icon,
    required this.value,
    required this.loading,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, size: 19, color: scheme.primary),
          ),
          const SizedBox(height: 10),
          if (loading)
            const SkeletonBox(width: 34, height: 26, radius: 8)
          else if (value == null)
            const Text('–',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800))
          else
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: value!.toDouble()),
              duration: const Duration(milliseconds: 800),
              curve: Curves.easeOutCubic,
              builder: (context, v, _) => Text(
                '${v.round()}',
                style: const TextStyle(
                    fontSize: 24, fontWeight: FontWeight.w800, height: 1.1),
              ),
            ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// Aksi utama: latar merah penuh.
  final bool filled;

  const _ActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.filled = false,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AppCard(
      onTap: onTap,
      color: filled ? scheme.primary : null,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 14),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 28, color: filled ? scheme.onPrimary : scheme.primary),
          const SizedBox(height: 8),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: filled ? scheme.onPrimary : null),
          ),
        ],
      ),
    );
  }
}

class _TipCard extends StatelessWidget {
  final String text;

  const _TipCard({required this.text});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final scheme = Theme.of(context).colorScheme;
    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.lightbulb_outline_rounded,
              color: palette.warning, size: 26),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr('tip_title'),
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 15),
                ),
                const SizedBox(height: 4),
                Text(text, style: TextStyle(color: scheme.onSurfaceVariant)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
