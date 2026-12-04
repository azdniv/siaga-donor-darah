import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/strings.dart';
import '../services/api_client.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';
import '../widgets/motion.dart';
import '../widgets/request_widgets.dart';

int _n(dynamic v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;

/// Statistik admin: periode, ringkasan, tren harian, sebaran, dan golongan yang kekurangan.
class AdminStatsTab extends StatefulWidget {
  const AdminStatsTab({super.key});

  @override
  State<AdminStatsTab> createState() => _AdminStatsTabState();
}

class _AdminStatsTabState extends State<AdminStatsTab> {
  late final ApiClient _api;
  String _period = '30'; // 7 | 30 | all
  Map<String, dynamic>? _data;
  String? _error;
  bool _loading = true;

  static const _statusOrder = [
    'pending_verification',
    'active',
    'fulfilled',
    'expired',
    'rejected',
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
      _error = null;
      _loading = _data == null;
    });
    try {
      final data = await _api.get('/admin/stats?period=$_period')
          as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _data = data;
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

  void _info(String title, String bodyKey) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: Theme.of(ctx)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Text(ctx.tr(bodyKey), style: const TextStyle(height: 1.45)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _kpi(String label, String value, IconData icon, String infoKey,
      {bool hero = false}) {
    final p = context.palette;
    final scheme = Theme.of(context).colorScheme;
    final fg = hero ? Colors.white : scheme.onSurface;
    return Expanded(
      child: GestureDetector(
        onTap: () => _info(label, infoKey),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: hero
                ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [p.heroStart, p.heroEnd])
                : null,
            color: hero ? null : scheme.surface,
            border: hero ? null : Border.all(color: scheme.outlineVariant),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon,
                      size: 20,
                      color: hero
                          ? Colors.white.withValues(alpha: 0.9)
                          : scheme.primary),
                  const Spacer(),
                  Icon(Icons.info_outline_rounded,
                      size: 15,
                      color: hero
                          ? Colors.white.withValues(alpha: 0.7)
                          : scheme.outline),
                ],
              ),
              const SizedBox(height: 10),
              Text(value,
                  style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      height: 1,
                      color: fg)),
              const SizedBox(height: 4),
              Text(label,
                  style: TextStyle(
                      fontSize: 12.5,
                      color: hero
                          ? Colors.white.withValues(alpha: 0.9)
                          : scheme.onSurfaceVariant)),
            ],
          ),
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
              width: 136,
              child: Text(label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14, height: 1.2))),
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

  Widget _section(String title, List<Widget> children, {Widget? trailing}) =>
      AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(title,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 16)),
                ),
                if (trailing != null) trailing,
              ],
            ),
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      );

  Widget _legend(Color color, String text) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 5),
          Text(text, style: const TextStyle(fontSize: 12)),
        ],
      );

  String _shortDate(String iso) {
    final p = iso.split('-');
    return p.length == 3 ? '${p[2]}/${p[1]}' : iso;
  }

  Widget _trendCard(List<dynamic> trend) {
    final scheme = Theme.of(context).colorScheme;
    final p = context.palette;
    final req = [for (final t in trend) _n((t as Map)['requests'])];
    final don = [for (final t in trend) _n(t['donations'])];
    final total = req.fold(0, (a, b) => a + b) + don.fold(0, (a, b) => a + b);
    return _section(
      context.tr('st2_trend'),
      [
        Row(children: [
          _legend(scheme.primary, context.tr('st2_legend_requests')),
          const SizedBox(width: 14),
          _legend(p.success, context.tr('st2_legend_donations')),
        ]),
        const SizedBox(height: 12),
        if (total == 0)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Center(
                child: Text(context.tr('st2_trend_empty'),
                    style: TextStyle(color: scheme.onSurfaceVariant))),
          )
        else
          SizedBox(
            height: 140,
            width: double.infinity,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOutCubic,
              builder: (_, v, __) => CustomPaint(
                painter: _TrendPainter(
                  requests: req,
                  donations: don,
                  progress: v,
                  reqColor: scheme.primary,
                  donColor: p.success,
                  gridColor: scheme.outlineVariant,
                  textColor: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(_shortDate('${(trend.first as Map)['date']}'),
                style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant)),
            Text(_shortDate('${(trend.last as Map)['date']}'),
                style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant)),
          ],
        ),
      ],
    );
  }

  Widget _shortageCard(List<dynamic> shortage) {
    final scheme = Theme.of(context).colorScheme;
    final p = context.palette;
    final rows = shortage
        .cast<Map<String, dynamic>>()
        .where((x) => _n(x['demand_units']) > 0)
        .take(5)
        .toList();
    return _section(
      context.tr('st2_shortage'),
      [
        Text(context.tr('st2_shortage_sub'),
            style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant)),
        const SizedBox(height: 8),
        if (rows.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Text(context.tr('st2_shortage_none')),
          ),
        for (final r in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                BloodBadge('${r['golongan']}'),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    context.tr('st2_shortage_row', {
                      'units': _n(r['demand_units']),
                      'donors': _n(r['compatible_donors']),
                    }),
                    style: const TextStyle(fontSize: 13.5),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: (_n(r['gap']) > 0 ? scheme.error : p.success)
                        .withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    context.tr(_n(r['gap']) > 0 ? 'st2_short' : 'st2_enough'),
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: _n(r['gap']) > 0 ? scheme.error : p.success),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _content(Map<String, dynamic> s) {
    final scheme = Theme.of(context).colorScheme;
    final totals = s['totals'] as Map<String, dynamic>;
    final byStatus = {
      for (final x in s['requests_by_status'] as List<dynamic>)
        (x as Map)['status'] as String: _n(x['total'])
    };
    final byUrgency = {
      for (final x in s['requests_by_urgency'] as List<dynamic>)
        (x as Map)['urgency'] as String: _n(x['total'])
    };
    final byType = [
      for (final x in s['donors_by_blood_type'] as List<dynamic>)
        MapEntry((x as Map)['golongan'] as String, _n(x['total']))
    ];
    final fulfil = s['fulfillment_rate'];
    final resp = s['avg_response_minutes'];
    final statusMax = byStatus.values.fold(0, (a, b) => a > b ? a : b);
    final urgMax = byUrgency.values.fold(0, (a, b) => a > b ? a : b);
    final typeMax = byType.fold(0, (a, e) => a > e.value ? a : e.value);
    final totalDonors = byType.fold(0, (a, e) => a + e.value);

    String respText() {
      if (resp == null) return '-';
      final m = _n(resp);
      return m >= 60 ? '${(m / 60).toStringAsFixed(1)} ${context.tr('st2_hour')}' : '$m ${context.tr('st2_min')}';
    }

    final blocks = <Widget>[
      SizedBox(
        width: double.infinity,
        child: SegmentedButton<String>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(value: '7', label: Text(context.tr('st2_p7'))),
            ButtonSegment(value: '30', label: Text(context.tr('st2_p30'))),
            ButtonSegment(value: 'all', label: Text(context.tr('st2_pall'))),
          ],
          selected: {_period},
          onSelectionChanged: (v) {
            setState(() => _period = v.first);
            _load();
          },
        ),
      ),
      Row(
        children: [
          _kpi(context.tr('st2_requests'), '${_n(totals['requests'])}',
              Icons.water_drop_rounded, 'st2_requests_info',
              hero: true),
          const SizedBox(width: 10),
          _kpi(context.tr('st2_fulfillment'),
              fulfil == null ? '-' : '${_n(fulfil)}%', Icons.task_alt_rounded,
              'st2_fulfillment_info',
              hero: true),
        ],
      ),
      Row(
        children: [
          _kpi(context.tr('st2_response'), respText(), Icons.timer_outlined,
              'st2_response_info'),
          const SizedBox(width: 10),
          _kpi(context.tr('st_donations'), '${_n(totals['donations'])}',
              Icons.favorite_rounded, 'st2_donations_info'),
        ],
      ),
      Row(
        children: [
          _kpi(context.tr('st_users'), '${_n(totals['users'])}',
              Icons.people_outline, 'st2_users_info'),
          const SizedBox(width: 10),
          _kpi(context.tr('st_donors_available'),
              '${_n(totals['donors_available'])}', Icons.volunteer_activism,
              'st2_available_info'),
        ],
      ),
      _trendCard(s['trend'] as List<dynamic>),
      _shortageCard(s['shortage'] as List<dynamic>),
      _section(context.tr('st_by_status', {'n': _n(totals['requests'])}), [
        if (byStatus.isEmpty) Text(context.tr('st_no_requests')),
        for (final st in _statusOrder)
          if (byStatus.containsKey(st))
            _barRow(requestStatusText(context, st), byStatus[st]!, statusMax,
                _statusColor(st)),
      ]),
      _section(context.tr('st2_by_urgency'), [
        if (byUrgency.isEmpty) Text(context.tr('st_no_requests')),
        for (final u in const ['critical', 'urgent', 'normal'])
          if (byUrgency.containsKey(u))
            _barRow(context.tr('urg_$u'), byUrgency[u]!, urgMax,
                urgencyColor(context, u)),
      ]),
      _section(context.tr('st_by_type', {'n': totalDonors}), [
        if (byType.isEmpty) Text(context.tr('st_no_donors')),
        for (final e in byType)
          _barRow(e.key, e.value, typeMax, scheme.primary),
      ]),
    ];

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      itemCount: blocks.length,
      separatorBuilder: (_, __) => const SizedBox(height: 14),
      itemBuilder: (_, i) => FadeSlideIn(
          key: ValueKey('$_period-$i'),
          delay: Duration(milliseconds: 50 * (i > 6 ? 6 : i)),
          child: blocks[i]),
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget body;
    if (_loading) {
      body = const CardSkeletonList();
    } else if (_error != null && _data == null) {
      body = ListView(children: [LoadError(message: _error!, onRetry: _load)]);
    } else {
      body = _content(_data!);
    }
    return RefreshIndicator(onRefresh: _load, child: body);
  }
}

/// Grafik garis dua seri (permintaan dan donor) untuk tren harian.
class _TrendPainter extends CustomPainter {
  final List<int> requests;
  final List<int> donations;
  final double progress;
  final Color reqColor;
  final Color donColor;
  final Color gridColor;
  final Color textColor;

  _TrendPainter({
    required this.requests,
    required this.donations,
    required this.progress,
    required this.reqColor,
    required this.donColor,
    required this.gridColor,
    required this.textColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const left = 24.0;
    const bottom = 4.0;
    final w = size.width - left;
    final h = size.height - bottom - 6;
    var maxV = 1;
    for (final v in [...requests, ...donations]) {
      if (v > maxV) maxV = v;
    }
    final steps = maxV < 4 ? maxV : 4;
    final grid = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (var i = 0; i <= steps; i++) {
      final y = 6 + h - h * (i / steps);
      canvas.drawLine(Offset(left, y), Offset(size.width, y), grid);
      final value = (maxV * i / steps).round();
      final tp = TextPainter(
        text: TextSpan(
            text: '$value', style: TextStyle(fontSize: 10, color: textColor)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(0, y - tp.height / 2));
    }

    void series(List<int> data, Color color, {bool fill = false}) {
      if (data.length < 2) return;
      final dx = w / (data.length - 1);
      final path = Path();
      for (var i = 0; i < data.length; i++) {
        final x = left + dx * i;
        final y = 6 + h - h * (data[i] / maxV) * progress;
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      if (fill) {
        final area = Path.from(path)
          ..lineTo(left + w, 6 + h)
          ..lineTo(left, 6 + h)
          ..close();
        canvas.drawPath(area, Paint()..color = color.withValues(alpha: 0.12));
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      final lx = left + dx * (data.length - 1);
      final ly = 6 + h - h * (data.last / maxV) * progress;
      canvas.drawCircle(Offset(lx, ly), 3.6, Paint()..color = color);
    }

    series(requests, reqColor, fill: true);
    series(donations, donColor);
  }

  @override
  bool shouldRepaint(_TrendPainter old) =>
      old.progress != progress ||
      old.requests != requests ||
      old.donations != donations;
}
