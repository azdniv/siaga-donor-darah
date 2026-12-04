import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../l10n/strings.dart';
import '../models/blood_request.dart';
import '../services/api_client.dart';
import '../services/request_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/app_widgets.dart';
import '../widgets/motion.dart';
import '../widgets/osm_map.dart';
import '../widgets/request_widgets.dart';
import 'map_view_screen.dart';

/// Detail permintaan: status, progres, linimasa, pendonor, dan pembatalan.
class RequestDetailScreen extends StatefulWidget {
  final int requestId;

  const RequestDetailScreen({super.key, required this.requestId});

  @override
  State<RequestDetailScreen> createState() => _RequestDetailScreenState();
}

class _RequestDetailScreenState extends State<RequestDetailScreen> {
  late final RequestService _service;
  BloodRequest? _request;
  bool _loading = true;
  bool _busy = false;
  String? _error;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    _service = RequestService(context.read<ApiClient>());
    _load();
    // Penyegaran senyap tiap 15 detik agar progres terlihat tanpa menarik layar.
    _poll = Timer.periodic(const Duration(seconds: 15), (_) => _load(silent: true));
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) setState(() => _error = null);
    try {
      final r = await _service.detail(widget.requestId);
      if (!mounted) return;
      setState(() {
        _request = r;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted || silent) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  Future<void> _confirm(CommittedDonor donor) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.tr('dt_confirm_title')),
        content: Text(ctx.tr('dt_confirm_msg', {'name': donor.name})),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(ctx.tr('cancel'))),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(ctx.tr('dt_confirm_yes'))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final fulfilled =
          await _service.confirmDonation(widget.requestId, donor.donorId);
      if (!mounted) return;
      _snack(context.tr(fulfilled ? 'dt_fulfilled' : 'dt_confirmed'));
      await _load();
    } on ApiException catch (e) {
      if (mounted) _snack(e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancel() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.tr('dt_cancel_title')),
        content: Text(ctx.tr('dt_cancel_msg')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(ctx.tr('dt_cancel_no'))),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(ctx.tr('dt_cancel_yes'))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await _service.cancel(widget.requestId);
      if (!mounted) return;
      _snack(context.tr('dt_cancelled'));
      await _load();
    } on ApiException catch (e) {
      if (mounted) _snack(e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _copyPhone(String phone) async {
    await Clipboard.setData(ClipboardData(text: phone));
    if (mounted) _snack(context.tr('dt_phone_copied', {'phone': phone}));
  }

  Future<void> _share(BloodRequest r) async {
    final date = r.neededBy == null ? '' : formatDateTime(r.neededBy!);
    await Clipboard.setData(
        ClipboardData(text: buildShareText(context, r, date)));
    if (mounted) _snack(context.tr('dt_share_copied'));
  }

  // ---- Bagian tampilan ----

  Widget _hero(BloodRequest r) {
    final palette = context.palette;
    final fraction =
        r.unitsNeeded == 0 ? 0.0 : (r.donated / r.unitsNeeded).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [palette.heroStart, palette.heroEnd],
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(requestStatusText(context, r.status),
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 12)),
                    ),
                    if (r.urgency != 'normal')
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(context.tr('urg_${r.urgency}'),
                            style: TextStyle(
                                color: palette.heroStart,
                                fontWeight: FontWeight.w800,
                                fontSize: 12)),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(r.bloodLabel,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 52,
                            height: 1,
                            fontWeight: FontWeight.w900)),
                    const SizedBox(height: 8),
                    Text(r.patientName,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w600)),
                    Text(r.hospitalName,
                        style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.85))),
                  ],
                ),
              ),
              SizedBox(
                width: 92,
                height: 92,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: fraction),
                      duration: const Duration(milliseconds: 800),
                      curve: Curves.easeOutCubic,
                      builder: (_, v, __) => SizedBox(
                        width: 92,
                        height: 92,
                        child: CircularProgressIndicator(
                          value: v,
                          strokeWidth: 9,
                          strokeCap: StrokeCap.round,
                          color: Colors.white,
                          backgroundColor: Colors.white.withValues(alpha: 0.25),
                        ),
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('${r.donated}/${r.unitsNeeded}',
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.w800)),
                        Text(context.tr('req_units', {'n': ''}).trim(),
                            style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.85),
                                fontSize: 10.5)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (r.neededBy != null && r.isOpen) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(14),
              ),
              child: DueCountdown(neededBy: r.neededBy!, color: Colors.white),
            ),
          ],
        ],
      ),
    );
  }

  Widget _info(IconData icon, String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon,
                size: 19, color: Theme.of(context).colorScheme.onSurfaceVariant),
            const SizedBox(width: 10),
            SizedBox(
              width: 92,
              child: Text(label,
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ),
            Expanded(
                child: Text(value,
                    style: const TextStyle(fontWeight: FontWeight.w600))),
          ],
        ),
      );

  Widget _infoCard(BloodRequest r) => AppCard(
        child: Column(
          children: [
            _info(Icons.person_outline_rounded, context.tr('dt_patient'),
                r.patientName),
            _info(Icons.local_hospital_outlined, context.tr('dt_hospital'),
                r.hospitalName),
            _info(Icons.water_drop_outlined, context.tr('dt_need'),
                context.tr('req_units', {'n': r.unitsNeeded})),
            _info(Icons.timer_outlined, context.tr('dt_deadline'),
                r.neededBy == null
                    ? context.tr('due_none')
                    : formatDateTime(r.neededBy!)),
            _info(Icons.place_outlined, context.tr('dt_coords'),
                '${r.latitude.toStringAsFixed(5)}, ${r.longitude.toStringAsFixed(5)}'),
            _info(Icons.schedule_rounded, context.tr('dt_created'),
                formatDateTime(r.createdAt)),
            if (r.note != null && r.note!.isNotEmpty)
              _info(Icons.notes_rounded, context.tr('dt_note'), r.note!),
          ],
        ),
      );

  Widget _stat(String value, String label, IconData icon) {
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: Column(
        children: [
          Icon(icon, color: scheme.primary),
          const SizedBox(height: 4),
          Text(value,
              style:
                  const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          Text(label,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
        ],
      ),
    );
  }

  Widget _progressCard(BloodRequest r) {
    final scheme = Theme.of(context).colorScheme;
    final stages = AppConfig.radiusStagesKm;
    final idx = r.stageIndex.clamp(0, stages.length - 1);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.tr('dt_progress'),
              style:
                  const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          const SizedBox(height: 14),
          Row(
            children: [
              _stat('${r.invited}', context.tr('dt_invited'),
                  Icons.mail_outline_rounded),
              _stat('${r.committed}', context.tr('dt_committed'),
                  Icons.handshake_outlined),
              _stat('${r.donated}', context.tr('dt_donated'),
                  Icons.favorite_rounded),
            ],
          ),
          const SizedBox(height: 16),
          Text(context.tr('dt_radius', {'km': stages[idx]}),
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13)),
          const SizedBox(height: 8),
          Row(
            children: [
              for (var i = 0; i < stages.length; i++) ...[
                Expanded(
                  child: Column(
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 400),
                        height: 8,
                        decoration: BoxDecoration(
                          color: i <= idx
                              ? scheme.primary
                              : scheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text('${stages[i]} km',
                          style: TextStyle(
                              fontSize: 10.5,
                              fontWeight:
                                  i == idx ? FontWeight.w800 : FontWeight.w400,
                              color: i == idx
                                  ? scheme.primary
                                  : scheme.onSurfaceVariant)),
                    ],
                  ),
                ),
                if (i < stages.length - 1) const SizedBox(width: 4),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _timeline(BloodRequest r) {
    final palette = context.palette;
    final scheme = Theme.of(context).colorScheme;
    final rejected = r.status == 'rejected';
    final verified = !r.isPending && !rejected;

    final steps = <({String title, String? sub, bool done, bool bad})>[
      (
        title: context.tr('tl_created'),
        sub: formatDateTime(r.createdAt),
        done: true,
        bad: false
      ),
      (
        title: context.tr('tl_verify'),
        sub: rejected
            ? context.tr('dt_rejected', {
                'reason': r.rejectReason ?? context.tr('dt_no_reason')
              })
            : verified
                ? context.tr('tl_verify_ok')
                : context.tr('tl_verify_wait'),
        done: verified,
        bad: rejected
      ),
      if (verified) ...[
        (
          title: context.tr('tl_stage', {
            'km': AppConfig.radiusStagesKm[
                r.stageIndex.clamp(0, AppConfig.radiusStagesKm.length - 1)]
          }),
          sub: context.tr('dt_invited') + ': ${r.invited}',
          done: r.invited > 0,
          bad: false
        ),
        (
          title: context.tr('tl_donors'),
          sub: context.tr(
              'tl_donors_count', {'c': r.donated, 'u': r.unitsNeeded}),
          done: r.status == 'fulfilled',
          bad: false
        ),
      ],
    ];

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.tr('tl_title'),
              style:
                  const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          const SizedBox(height: 12),
          for (var i = 0; i < steps.length; i++)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: 28,
                    child: Column(
                      children: [
                        Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: steps[i].bad
                                ? scheme.error
                                : steps[i].done
                                    ? palette.success
                                    : scheme.surfaceContainerHighest,
                          ),
                          child: Icon(
                              steps[i].bad
                                  ? Icons.close_rounded
                                  : Icons.check_rounded,
                              size: 14,
                              color: steps[i].done || steps[i].bad
                                  ? Colors.white
                                  : Colors.transparent),
                        ),
                        if (i < steps.length - 1)
                          Expanded(
                            child: Container(
                                width: 2, color: scheme.outlineVariant),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(steps[i].title,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w600)),
                          if (steps[i].sub != null)
                            Text(steps[i].sub!,
                                style: TextStyle(
                                    fontSize: 12.5,
                                    color: scheme.onSurfaceVariant)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  String _donorSubtitle(CommittedDonor d) {
    final parts = <String>['${d.distanceKm.toStringAsFixed(1)} km'];
    if (d.phone != null) parts.add(d.phone!);
    if (d.hasDonated) parts.add(context.tr('dt_donated'));
    var text = parts.join(' • ');
    if (!d.hasDonated && d.etaAt != null) {
      text += '\n${context.tr('eta_arrive', {'time': formatWhen(d.etaAt!)})}';
    }
    return text;
  }

  Widget _donorList(BloodRequest r) {
    final scheme = Theme.of(context).colorScheme;
    if (r.committedDonors.isEmpty) {
      return AppCard(
        child: Text(context.tr('dt_no_donors'),
            style: TextStyle(color: scheme.onSurfaceVariant)),
      );
    }
    return Column(
      children: [
        for (final d in r.committedDonors)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AppCard(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: d.hasDonated
                        ? context.palette.success.withValues(alpha: 0.18)
                        : scheme.primaryContainer,
                    child: Icon(
                        d.hasDonated
                            ? Icons.favorite_rounded
                            : Icons.person_rounded,
                        color: d.hasDonated
                            ? context.palette.success
                            : scheme.primary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(d.name,
                            style:
                                const TextStyle(fontWeight: FontWeight.w700)),
                        Text(
                          _donorSubtitle(d),
                          style: TextStyle(
                              fontSize: 12.5, color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  if (!d.hasDonated) ...[
                    if (d.phone != null)
                      IconButton(
                        tooltip: context.tr('dt_copy_phone'),
                        onPressed: () => _copyPhone(d.phone!),
                        icon: const Icon(Icons.copy_rounded, size: 20),
                      ),
                    if (r.isActive)
                      FilledButton.tonal(
                        onPressed: _busy ? null : () => _confirm(d),
                        child: Text(context.tr('dt_confirm_btn')),
                      ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _content(BloodRequest r) {
    final scheme = Theme.of(context).colorScheme;
    final children = <Widget>[
      _hero(r),
      if (r.isPending)
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: context.palette.warning.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Icon(Icons.hourglass_top_rounded, color: context.palette.warning),
              const SizedBox(width: 10),
              Expanded(child: Text(context.tr('dt_pending_msg'))),
            ],
          ),
        ),
      if (r.status == 'rejected')
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: scheme.errorContainer,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Text(
            context.tr('dt_rejected', {
              'reason': r.rejectReason ?? context.tr('dt_no_reason')
            }),
            style: TextStyle(color: scheme.onErrorContainer),
          ),
        ),
      _infoCard(r),
      MiniMap(
        point: LatLng(r.latitude, r.longitude),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => MapViewScreen(
              point: LatLng(r.latitude, r.longitude), title: r.hospitalName),
        )),
      ),
      if (!r.isPending && r.status != 'rejected') _progressCard(r),
      _timeline(r),
      if (!r.isPending && r.status != 'rejected') ...[
        Text(context.tr('dt_donors'),
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
        _donorList(r),
      ],
      if (r.isOpen)
        AppButton(
          label: context.tr('dt_cancel'),
          icon: Icons.cancel_outlined,
          style: AppButtonStyle.outlined,
          onPressed: _busy ? null : _cancel,
        ),
    ];

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        itemCount: children.length,
        separatorBuilder: (_, __) => const SizedBox(height: 14),
        itemBuilder: (_, i) => FadeSlideIn(
          delay: Duration(milliseconds: 50 * (i > 5 ? 5 : i)),
          child: children[i],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget body;
    if (_loading) {
      body = const CardSkeletonList();
    } else if (_error != null && _request == null) {
      body = Center(child: LoadError(message: _error!, onRetry: _load));
    } else {
      body = _content(_request!);
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('dt_title')),
        actions: [
          if (_request != null)
            IconButton(
              tooltip: context.tr('dt_share'),
              onPressed: () => _share(_request!),
              icon: const Icon(Icons.share_rounded),
            ),
        ],
      ),
      body: body,
    );
  }
}
