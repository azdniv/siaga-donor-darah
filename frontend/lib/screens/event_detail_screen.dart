import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../l10n/strings.dart';
import '../models/donor_event.dart';
import '../providers/auth_provider.dart';
import '../services/api_client.dart';
import '../services/event_service.dart';
import '../theme/app_theme.dart';
import '../utils/event_format.dart';
import '../widgets/app_widgets.dart';
import '../widgets/motion.dart';
import '../widgets/osm_map.dart';
import 'event_form_screen.dart';
import 'map_view_screen.dart';

/// Detail acara: waktu, lokasi, peta, peserta, dan tombol ikut/batal.
class EventDetailScreen extends StatefulWidget {
  final DonorEvent event;

  const EventDetailScreen({super.key, required this.event});

  @override
  State<EventDetailScreen> createState() => _EventDetailScreenState();
}

class _EventDetailScreenState extends State<EventDetailScreen> {
  late DonorEvent _event = widget.event;
  late final EventService _service;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _service = EventService(context.read<ApiClient>());
    _refresh();
  }

  Future<void> _refresh() async {
    try {
      final e = await _service.get(_event.id);
      if (mounted) setState(() => _event = e);
    } on ApiException catch (_) {
      // Tampilan awal tetap dipakai bila gagal memuat ulang.
    }
  }

  Future<void> _toggleJoin() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final joining = !_event.iAmGoing;
      final updated =
          joining ? await _service.join(_event.id) : await _service.leave(_event.id);
      if (!mounted) return;
      setState(() => _event = updated);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
            content: Text(context.tr(joining ? 'ev_join_done' : 'ev_left'))));
      _refresh();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _edit() async {
    final sites = await _service.sites().catchError((_) => <DonationSite>[]);
    if (!mounted) return;
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
          builder: (_) => EventFormScreen(sites: sites, event: _event)),
    );
    if (saved == true) _refresh();
  }

  Future<void> _cancelEvent() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.tr('ev_cancel_event')),
        content: Text(ctx.tr('ev_cancel_confirm')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(ctx.tr('ev_back'))),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 44),
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(ctx.tr('ev_cancel_event')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final updated = await _service.cancel(_event.id);
      if (!mounted) return;
      setState(() => _event = updated);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(context.tr('ev_cancel_done'))));
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Widget _infoRow(BuildContext context, IconData icon, String label,
      String value, {String? sub}) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 20, color: scheme.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: TextStyle(
                        fontSize: 12, color: scheme.onSurfaceVariant)),
                Text(value,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 15)),
                if (sub != null)
                  Text(sub,
                      style: TextStyle(
                          fontSize: 13, color: scheme.onSurfaceVariant)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final e = _event;
    final scheme = Theme.of(context).colorScheme;
    final palette = context.palette;
    final isAdmin = context.watch<AuthProvider>().user?.isAdmin ?? false;
    final point = LatLng(e.latitude, e.longitude);
    final progress = e.quota == null || e.quota == 0
        ? null
        : (e.goingCount / e.quota!).clamp(0.0, 1.0);

    String? blocked;
    if (e.isCancelled) {
      blocked = 'ev_unavail_cancelled';
    } else if (e.isOver) {
      blocked = 'ev_unavail_ended';
    } else if (e.isFull && !e.iAmGoing) {
      blocked = 'ev_unavail_full';
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('ev_detail_title')),
        actions: [
          if (isAdmin && !e.isCancelled && !e.isOver) ...[
            IconButton(
              tooltip: context.tr('ev_edit'),
              onPressed: _edit,
              icon: const Icon(Icons.edit_outlined),
            ),
            IconButton(
              tooltip: context.tr('ev_cancel_event'),
              onPressed: _cancelEvent,
              icon: Icon(Icons.event_busy_rounded, color: scheme.error),
            ),
          ],
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            FadeSlideIn(
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: e.isCancelled || e.isOver
                        ? [scheme.outline, scheme.outlineVariant]
                        : [palette.heroStart, palette.heroEnd],
                  ),
                  borderRadius: BorderRadius.circular(28),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (e.isCancelled || e.isOver || e.isOngoing)
                      Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.25),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          context.tr(e.isCancelled
                              ? 'ev_cancelled'
                              : e.isOver
                                  ? 'ev_ended'
                                  : 'ev_ongoing'),
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 12),
                        ),
                      ),
                    Text(e.title,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            height: 1.2)),
                    const SizedBox(height: 8),
                    Text(
                      '${eventDay(context, e.startsAt)} • ${eventTimeRange(context, e)}',
                      style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.92),
                          fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            FadeSlideIn(
              delay: const Duration(milliseconds: 80),
              child: AppCard(
                child: Column(
                  children: [
                    _infoRow(
                      context,
                      Icons.place_rounded,
                      context.tr('ev_where'),
                      e.locationName,
                      sub: [
                        if (e.address != null && e.address!.isNotEmpty)
                          e.address!,
                        if (e.distanceKm != null)
                          kmText(context, e.distanceKm!),
                      ].join(' • '),
                    ),
                    if (e.organizer != null && e.organizer!.isNotEmpty)
                      _infoRow(context, Icons.apartment_rounded,
                          context.tr('ev_organizer'), e.organizer!),
                    _infoRow(
                      context,
                      Icons.groups_rounded,
                      context.tr('ev_participants'),
                      e.quota == null
                          ? context.tr('ev_going', {'n': e.goingCount})
                          : context.tr('ev_going_quota',
                              {'n': e.goingCount, 'q': e.quota!}),
                    ),
                    if (progress != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(50, 2, 0, 6),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 8,
                            color: e.isFull ? palette.warning : scheme.primary,
                            backgroundColor: scheme.surfaceContainerHighest,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (e.description != null && e.description!.isNotEmpty) ...[
              const SizedBox(height: 14),
              FadeSlideIn(
                delay: const Duration(milliseconds: 140),
                child: AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(context.tr('ev_about'),
                          style: const TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 15.5)),
                      const SizedBox(height: 6),
                      Text(e.description!,
                          style: TextStyle(color: scheme.onSurfaceVariant)),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 14),
            FadeSlideIn(
              delay: const Duration(milliseconds: 200),
              child: MiniMap(
                point: point,
                height: 170,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => MapViewScreen(
                      point: point,
                      title: e.address == null || e.address!.isEmpty
                          ? e.locationName
                          : '${e.locationName}\n${e.address}',
                      screenTitle: context.tr('ev_map_title'),
                    ),
                  ),
                ),
              ),
            ),
            if (!e.isCancelled && !e.isOver) ...[
              const SizedBox(height: 14),
              FadeSlideIn(
                delay: const Duration(milliseconds: 240),
                child: AppCard(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.lightbulb_outline_rounded,
                          color: palette.warning),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(context.tr('ev_remind'),
                            style: TextStyle(color: scheme.onSurfaceVariant)),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (isAdmin && e.attendees != null) ...[
              const SizedBox(height: 14),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        '${context.tr('ev_attendees')} (${e.attendees!.length})',
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 15.5)),
                    const SizedBox(height: 6),
                    if (e.attendees!.isEmpty)
                      Text(context.tr('ev_no_attendees'),
                          style: TextStyle(color: scheme.onSurfaceVariant))
                    else
                      for (final a in e.attendees!)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 14,
                                backgroundColor: scheme.primaryContainer,
                                child: Text(
                                  a.name.isEmpty ? '?' : a.name[0].toUpperCase(),
                                  style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: scheme.onPrimaryContainer),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(child: Text(a.name)),
                            ],
                          ),
                        ),
                  ],
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 14),
              ErrorBox(_error!),
            ],
          ],
        ),
      ),
      bottomNavigationBar: isAdmin
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: blocked != null
                    ? Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Text(context.tr(blocked),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                fontWeight: FontWeight.w700)),
                      )
                    : AppButton(
                        label: context.tr(e.iAmGoing ? 'ev_leave' : 'ev_join'),
                        icon: e.iAmGoing
                            ? Icons.event_busy_rounded
                            : Icons.event_available_rounded,
                        style: e.iAmGoing
                            ? AppButtonStyle.outlined
                            : AppButtonStyle.filled,
                        loading: _busy,
                        onPressed: _toggleJoin,
                      ),
              ),
            ),
    );
  }
}
