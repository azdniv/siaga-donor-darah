import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/strings.dart';
import '../models/admin_stats.dart';
import '../services/api_client.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';
import '../widgets/motion.dart';
import '../widgets/request_widgets.dart';

/// Statistik ringkas untuk admin.
class AdminStatsTab extends StatefulWidget {
  const AdminStatsTab({super.key});

  @override
  State<AdminStatsTab> createState() => _AdminStatsTabState();
}

class _AdminStatsTabState extends State<AdminStatsTab> {
  late final ApiClient _api;
  AdminStats? _stats;
  bool _loading = true;
  String? _error;

  static const _statusOrder = [
    'pending_verification',
    'active',
    'fulfilled',
    'rejected',
    'expired',
    'cancelled',
  ];

  @override
  void initState() {
    super.initState();
    _api = context.read<ApiClient>();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _stats == null;
      _error = null;
    });
    try {
      final data = await _api.get('/admin/stats') as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _stats = AdminStats.fromJson(data);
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

  Color _statusColor(String status) {
    final p = context.palette;
    final scheme = Theme.of(context).colorScheme;
    switch (status) {
      case 'active':
        return p.info;
      case 'fulfilled':
        return p.success;
      case 'pending_verification':
        return p.warning;
      case 'rejected':
        return scheme.error;
      default:
        return scheme.outline;
    }
  }

  Widget _numberCard(String label, int value, IconData icon) {
    final p = context.palette;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [p.heroStart, p.heroEnd],
          ),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          children: [
            Icon(icon, color: Colors.white.withValues(alpha: 0.9)),
            const SizedBox(height: 6),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: value.toDouble()),
              duration: const Duration(milliseconds: 800),
              curve: Curves.easeOutCubic,
              builder: (_, v, __) => Text('${v.round()}',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      fontWeight: FontWeight.w800)),
            ),
            const SizedBox(height: 2),
            Text(label,
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.9),
                    fontSize: 12)),
          ],
        ),
      ),
    );
  }

  Widget _barRow(String label, int value, int max, Color color) {
    final fraction = max == 0 ? 0.0 : value / max;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
              width: 120,
              child: Text(label,
                  maxLines: 1, overflow: TextOverflow.ellipsis)),
          Expanded(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: fraction),
              duration: const Duration(milliseconds: 700),
              curve: Curves.easeOutCubic,
              builder: (_, v, __) => ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: v,
                  minHeight: 12,
                  color: color,
                  backgroundColor: color.withValues(alpha: 0.15),
                ),
              ),
            ),
          ),
          SizedBox(
            width: 36,
            child: Text('$value',
                textAlign: TextAlign.end,
                style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  Widget _section(String title, List<Widget> children) => AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style:
                    const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      );

  Widget _content(AdminStats s) {
    final scheme = Theme.of(context).colorScheme;
    final statusMax = s.requestsByStatus.values.fold(0, (a, b) => a > b ? a : b);
    final typeEntries = s.donorsByBloodType.entries.toList();
    final typeMax = s.donorsByBloodType.values.fold(0, (a, b) => a > b ? a : b);

    final blocks = <Widget>[
      Row(
        children: [
          _numberCard(context.tr('st_users'), s.users, Icons.people_outline),
          const SizedBox(width: 10),
          _numberCard(context.tr('st_donors_available'), s.donorsAvailable,
              Icons.volunteer_activism),
          const SizedBox(width: 10),
          _numberCard(context.tr('st_donations'), s.donations,
              Icons.favorite_rounded),
        ],
      ),
      _section(context.tr('st_by_status', {'n': s.totalRequests}), [
        if (s.requestsByStatus.isEmpty) Text(context.tr('st_no_requests')),
        for (final status in _statusOrder)
          if (s.requestsByStatus.containsKey(status))
            _barRow(requestStatusText(context, status),
                s.requestsByStatus[status]!, statusMax, _statusColor(status)),
      ]),
      _section(context.tr('st_by_type', {'n': s.totalDonors}), [
        if (typeEntries.isEmpty) Text(context.tr('st_no_donors')),
        for (final e in typeEntries)
          _barRow(e.key, e.value, typeMax, scheme.primary),
      ]),
    ];

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: blocks.length,
      separatorBuilder: (_, __) => const SizedBox(height: 14),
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
      body = _content(_stats!);
    }
    return RefreshIndicator(onRefresh: _load, child: body);
  }
}
