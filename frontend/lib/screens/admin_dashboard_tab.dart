import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/strings.dart';
import '../providers/auth_provider.dart';
import '../providers/notification_provider.dart';
import '../services/api_client.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';
import '../widgets/motion.dart';
import '../widgets/request_widgets.dart';
import 'admin_users_screen.dart';
import 'events_screen.dart';

int _n(dynamic v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;

/// Beranda admin: ringkasan hari ini, permintaan yang perlu perhatian, pintasan, dan aktivitas terbaru.
class AdminDashboardTab extends StatefulWidget {
  /// Pindah tab (0 beranda, 1 verifikasi, 2 statistik, 3 akun).
  final void Function(int index) onGoToTab;

  const AdminDashboardTab({super.key, required this.onGoToTab});

  @override
  State<AdminDashboardTab> createState() => _AdminDashboardTabState();
}

class _AdminDashboardTabState extends State<AdminDashboardTab> {
  late final ApiClient _api;
  late final NotificationProvider _notif;
  int _notifVersion = 0;
  Map<String, dynamic>? _data;
  String? _error;

  @override
  void initState() {
    super.initState();
    _api = context.read<ApiClient>();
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
      final data = await _api.get('/admin/overview') as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _data = data;
        _error = null;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    }
  }

  String _waiting(int minutes) {
    if (minutes < 1) return context.tr('ad_just_now');
    if (minutes < 60) return context.tr('ad_min', {'n': minutes});
    if (minutes < 1440) return context.tr('ad_hour', {'n': minutes ~/ 60});
    return context.tr('ad_day', {'n': minutes ~/ 1440});
  }

  IconData _logIcon(String action) => switch (action) {
        'user_blocked' => Icons.block_rounded,
        'user_unblocked' => Icons.lock_open_rounded,
        'request_approved' => Icons.check_circle_outline_rounded,
        'request_rejected' => Icons.cancel_outlined,
        'export' => Icons.file_download_outlined,
        _ => Icons.history_rounded,
      };

  Widget _hero(String name, int pending, int pendingCritical) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [p.heroStart, p.heroEnd],
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: p.heroStart.withValues(alpha: 0.35),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.tr('hello'),
              style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.85), fontSize: 15)),
          const SizedBox(height: 2),
          Text(name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.w800)),
          const SizedBox(height: 14),
          GestureDetector(
            onTap: () => widget.onGoToTab(1),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                      pending > 0
                          ? Icons.pending_actions_rounded
                          : Icons.task_alt_rounded,
                      size: 17,
                      color: Colors.white),
                  const SizedBox(width: 7),
                  Flexible(
                    child: Text(
                      pending == 0
                          ? context.tr('ad_all_clear')
                          : pendingCritical > 0
                              ? context.tr('ad_pending_critical',
                                  {'n': pending, 'c': pendingCritical})
                              : pending == 1
                              ? context.tr('ad_pending_one')
                              : context.tr('ad_pending', {'n': pending}),
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tile(IconData icon, int value, String label,
      {VoidCallback? onTap, Color? accent}) {
    final scheme = Theme.of(context).colorScheme;
    final color = accent ?? scheme.primary;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 20, color: color),
          ),
          const SizedBox(height: 10),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: value.toDouble()),
            duration: const Duration(milliseconds: 800),
            curve: Curves.easeOutCubic,
            builder: (_, v, __) => Text('${v.round()}',
                style: const TextStyle(
                    fontSize: 26, fontWeight: FontWeight.w800, height: 1.1)),
          ),
          const SizedBox(height: 2),
          Text(label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant)),
        ],
      ),
    );
  }

  Widget _heading(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(text,
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w800)),
      );

  Widget _shortcut(IconData icon, String title, String sub, VoidCallback onTap) {
    final scheme = Theme.of(context).colorScheme;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: scheme.primary),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 15)),
                Text(sub,
                    style: TextStyle(
                        fontSize: 12.5, color: scheme.onSurfaceVariant)),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: scheme.onSurfaceVariant),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final scheme = Theme.of(context).colorScheme;
    final p = context.palette;
    final d = _data;
    if (d == null) {
      return RefreshIndicator(
        onRefresh: _load,
        child: _error != null
            ? ListView(children: [LoadError(message: _error!, onRetry: _load)])
            : const CardSkeletonList(),
      );
    }
    final oldest = (d['oldest_pending'] as List<dynamic>).cast<Map<String, dynamic>>();
    final logs = (d['recent_activity'] as List<dynamic>).cast<Map<String, dynamic>>();

    final blocks = <Widget>[
      _hero(user?.name ?? '', _n(d['pending']), _n(d['pending_critical'])),
      GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.45,
        children: [
          _tile(Icons.pending_actions_rounded, _n(d['pending']),
              context.tr('ad_tile_pending'),
              accent: p.warning, onTap: () => widget.onGoToTab(1)),
          _tile(Icons.water_drop_rounded, _n(d['active']),
              context.tr('ad_tile_active', {'c': _n(d['active_critical'])}),
              accent: p.info, onTap: () => widget.onGoToTab(2)),
          _tile(Icons.person_add_alt_1_rounded, _n(d['new_users_24h']),
              context.tr('ad_tile_new_users'),
              accent: p.success),
          _tile(Icons.event_available_rounded, _n(d['upcoming_events']),
              context.tr('ad_tile_events'),
              onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const EventsScreen()))),
        ],
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _heading(context.tr('ad_attention')),
          if (oldest.isEmpty)
            AppCard(
              child: Row(
                children: [
                  Icon(Icons.task_alt_rounded, color: p.success),
                  const SizedBox(width: 12),
                  Expanded(child: Text(context.tr('ad_attention_none'))),
                ],
              ),
            )
          else
            for (final r in oldest)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AppCard(
                  onTap: () => widget.onGoToTab(1),
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      BloodBadge('${r['blood_type']}${r['rhesus']}'),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${r['patient_name']}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700, fontSize: 15)),
                            Text(
                                '${r['hospital_name']} • ${context.tr('ad_waiting', {
                                      'time': _waiting(_n(r['waiting_minutes']))
                                    })}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 12.5,
                                    color: scheme.onSurfaceVariant)),
                          ],
                        ),
                      ),
                      UrgencyBadge('${r['urgency']}'),
                    ],
                  ),
                ),
              ),
        ],
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _heading(context.tr('ad_shortcuts')),
          _shortcut(Icons.admin_panel_settings_outlined,
              context.tr('menu_users_admin'),
              context.tr('ad_users_sub', {'n': _n(d['blocked'])}),
              () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => const AdminUsersScreen()))),
          const SizedBox(height: 10),
          _shortcut(Icons.bar_chart_rounded, context.tr('nav_stats'),
              context.tr('ad_stats_sub', {'n': _n(d['donations_7d'])}),
              () => widget.onGoToTab(2)),
        ],
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _heading(context.tr('au_log_head')),
          if (logs.isEmpty)
            Text(context.tr('au_log_empty'))
          else
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Column(
                children: [
                  for (final l in logs)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(_logIcon('${l['action']}'),
                              size: 20, color: scheme.primary),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(context.tr('au_log_${l['action']}')),
                                if ('${l['detail'] ?? ''}'.isNotEmpty)
                                  Text('${l['detail']}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          fontSize: 12.5,
                                          color: scheme.onSurfaceVariant)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    ];

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        itemCount: blocks.length,
        separatorBuilder: (_, __) => const SizedBox(height: 18),
        itemBuilder: (_, i) => FadeSlideIn(
            delay: Duration(milliseconds: 70 * i), child: blocks[i]),
      ),
    );
  }
}
