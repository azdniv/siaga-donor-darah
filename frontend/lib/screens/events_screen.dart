import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import '../widgets/request_widgets.dart';
import 'event_detail_screen.dart';
import 'event_form_screen.dart';
import 'map_view_screen.dart';
import 'site_form_screen.dart';

enum _EventFilter { upcoming, mine, past }

/// Acara donor dan lokasi donor. Admin juga bisa membuat dan mengubahnya.
class EventsScreen extends StatefulWidget {
  const EventsScreen({super.key});

  @override
  State<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends State<EventsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  late final EventService _service;

  _EventFilter _filter = _EventFilter.upcoming;
  List<DonorEvent>? _events;
  List<DonationSite>? _sites;
  String? _eventsError;
  String? _sitesError;

  @override
  void initState() {
    super.initState();
    _service = EventService(context.read<ApiClient>());
    _tabs = TabController(length: 2, vsync: this)
      ..addListener(() => setState(() {}));
    _loadEvents();
    _loadSites();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _loadEvents() async {
    try {
      final list = switch (_filter) {
        _EventFilter.upcoming => await _service.upcoming(),
        _EventFilter.mine => await _service.mine(),
        _EventFilter.past => await _service.past(),
      };
      if (mounted) {
        setState(() {
          _events = list;
          _eventsError = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _eventsError = e.message);
    }
  }

  Future<void> _loadSites() async {
    try {
      final list = await _service.sites();
      if (mounted) {
        setState(() {
          _sites = list;
          _sitesError = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _sitesError = e.message);
    }
  }

  void _setFilter(_EventFilter f) {
    if (f == _filter) return;
    setState(() {
      _filter = f;
      _events = null;
    });
    _loadEvents();
  }

  Future<void> _open(DonorEvent e) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => EventDetailScreen(event: e)),
    );
    if (mounted) _loadEvents();
  }

  Future<void> _newEvent() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => EventFormScreen(sites: _sites ?? [])),
    );
    if (saved == true && mounted) _loadEvents();
  }

  Future<void> _newSite() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const SiteFormScreen()),
    );
    if (saved == true && mounted) _loadSites();
  }

  Future<void> _editSite(DonationSite s) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => SiteFormScreen(site: s)),
    );
    if (saved == true && mounted) _loadSites();
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = context.watch<AuthProvider>().user?.isAdmin ?? false;
    final onEventsTab = _tabs.index == 0;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr(isAdmin ? 'ev_title_admin' : 'ev_title')),
        bottom: TabBar(
          controller: _tabs,
          tabs: [
            Tab(text: context.tr('ev_tab_events')),
            Tab(text: context.tr('ev_tab_sites')),
          ],
        ),
      ),
      floatingActionButton: isAdmin
          ? FloatingActionButton.extended(
              onPressed: onEventsTab ? _newEvent : _newSite,
              icon: const Icon(Icons.add_rounded),
              label: Text(context.tr(onEventsTab ? 'ev_new' : 'site_new')),
            )
          : null,
      body: TabBarView(
        controller: _tabs,
        children: [
          _eventsTab(context),
          _sitesTab(context, isAdmin),
        ],
      ),
    );
  }

  Widget _eventsTab(BuildContext context) {
    final emptyKey = switch (_filter) {
      _EventFilter.upcoming => 'ev_empty_upcoming',
      _EventFilter.mine => 'ev_empty_mine',
      _EventFilter.past => 'ev_empty_past',
    };
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<_EventFilter>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                    value: _EventFilter.upcoming,
                    label: Text(context.tr('ev_f_upcoming'))),
                ButtonSegment(
                    value: _EventFilter.mine,
                    label: Text(context.tr('ev_f_mine'))),
                ButtonSegment(
                    value: _EventFilter.past,
                    label: Text(context.tr('ev_f_past'))),
              ],
              selected: {_filter},
              onSelectionChanged: (s) => _setFilter(s.first),
            ),
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _loadEvents,
            child: Builder(builder: (context) {
              if (_eventsError != null && _events == null) {
                return ListView(children: [
                  LoadError(message: _eventsError!, onRetry: _loadEvents),
                ]);
              }
              if (_events == null) return const CardSkeletonList();
              if (_events!.isEmpty) {
                return ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    const SizedBox(height: 40),
                    EmptyState(
                      icon: Icons.event_busy_rounded,
                      title: context.tr(emptyKey),
                      message: context.tr('${emptyKey}_msg'),
                    ),
                  ],
                );
              }
              return ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                itemCount: _events!.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, i) => FadeSlideIn(
                  delay: Duration(milliseconds: 40 * (i > 6 ? 6 : i)),
                  child: EventCard(
                    event: _events![i],
                    onTap: () => _open(_events![i]),
                  ),
                ),
              );
            }),
          ),
        ),
      ],
    );
  }

  Widget _sitesTab(BuildContext context, bool isAdmin) {
    return RefreshIndicator(
      onRefresh: _loadSites,
      child: Builder(builder: (context) {
        if (_sitesError != null && _sites == null) {
          return ListView(children: [
            LoadError(message: _sitesError!, onRetry: _loadSites),
          ]);
        }
        if (_sites == null) return const CardSkeletonList();
        if (_sites!.isEmpty) {
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              const SizedBox(height: 40),
              EmptyState(
                icon: Icons.location_off_rounded,
                title: context.tr('ev_empty_sites'),
                message: context.tr('ev_empty_sites_msg'),
              ),
            ],
          );
        }
        return ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          itemCount: _sites!.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, i) => FadeSlideIn(
            delay: Duration(milliseconds: 40 * (i > 6 ? 6 : i)),
            child: _SiteCard(
              site: _sites![i],
              onEdit: isAdmin ? () => _editSite(_sites![i]) : null,
            ),
          ),
        );
      }),
    );
  }
}

/// Kartu ringkas acara: blok tanggal, judul, lokasi, jarak, dan jumlah peserta.
class EventCard extends StatelessWidget {
  final DonorEvent event;
  final VoidCallback onTap;

  const EventCard({super.key, required this.event, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.palette;
    final e = event;
    final start = e.startsAt.toLocal();
    final muted = e.isCancelled || e.isOver;

    Widget chip(IconData icon, String text, Color color) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.13),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 4),
              Text(text,
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: color)),
            ],
          ),
        );

    return Opacity(
      opacity: muted ? 0.72 : 1,
      child: AppCard(
        onTap: onTap,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 58,
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                gradient: muted
                    ? null
                    : LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [palette.heroStart, palette.heroEnd],
                      ),
                color: muted ? scheme.surfaceContainerHighest : null,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  Text(
                    context.tr('mon_${start.month}').toUpperCase(),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                      color: muted ? scheme.onSurfaceVariant : Colors.white70,
                    ),
                  ),
                  Text(
                    '${start.day}',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      height: 1.1,
                      color: muted ? scheme.onSurface : Colors.white,
                    ),
                  ),
                  Text(
                    context.tr('dow_${start.weekday}'),
                    style: TextStyle(
                      fontSize: 11,
                      color: muted ? scheme.onSurfaceVariant : Colors.white70,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(e.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 15.5)),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(Icons.schedule_rounded,
                          size: 15, color: scheme.onSurfaceVariant),
                      const SizedBox(width: 4),
                      Text(eventTimeRange(context, e),
                          style: TextStyle(
                              fontSize: 13, color: scheme.onSurfaceVariant)),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Icon(Icons.place_outlined,
                          size: 15, color: scheme.onSurfaceVariant),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(e.locationName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 13,
                                color: scheme.onSurfaceVariant)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (e.isCancelled)
                        chip(Icons.cancel_outlined, context.tr('ev_cancelled'),
                            scheme.error)
                      else if (e.isOver)
                        chip(Icons.event_available_rounded,
                            context.tr('ev_ended'), scheme.onSurfaceVariant)
                      else if (e.isOngoing)
                        chip(Icons.play_circle_outline_rounded,
                            context.tr('ev_ongoing'), palette.info),
                      if (e.iAmGoing && !e.isCancelled)
                        chip(Icons.check_circle_rounded,
                            context.tr('ev_you_going'), palette.success),
                      if (e.isFull && !e.isCancelled && !e.isOver)
                        chip(Icons.group_off_rounded, context.tr('ev_full'),
                            palette.warning),
                      if (e.distanceKm != null)
                        chip(Icons.near_me_rounded,
                            kmText(context, e.distanceKm!), scheme.primary),
                      chip(
                          Icons.groups_rounded,
                          e.quota == null
                              ? context.tr('ev_going', {'n': e.goingCount})
                              : context.tr('ev_going_quota',
                                  {'n': e.goingCount, 'q': e.quota!}),
                          scheme.onSurfaceVariant),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SiteCard extends StatelessWidget {
  final DonationSite site;
  final VoidCallback? onEdit;

  const _SiteCard({required this.site, this.onEdit});

  IconData get _icon => switch (site.kind) {
        'hospital' => Icons.local_hospital_rounded,
        'pmi' => Icons.water_drop_rounded,
        _ => Icons.place_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final s = site;
    return AppCard(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => MapViewScreen(
            point: LatLng(s.latitude, s.longitude),
            title: '${s.name}\n${s.address}',
            screenTitle: context.tr('site_map_title'),
          ),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(_icon, color: scheme.primary),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(s.name,
                          style: const TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 15.5)),
                    ),
                    if (s.distanceKm != null)
                      Text(kmText(context, s.distanceKm!),
                          style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: scheme.primary)),
                  ],
                ),
                const SizedBox(height: 2),
                Text(s.address,
                    style: TextStyle(
                        fontSize: 13, color: scheme.onSurfaceVariant)),
                if (s.hours != null && s.hours!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(Icons.schedule_rounded,
                          size: 15, color: scheme.onSurfaceVariant),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(s.hours!,
                            style: TextStyle(
                                fontSize: 13,
                                color: scheme.onSurfaceVariant)),
                      ),
                    ],
                  ),
                ],
                if (s.phone != null && s.phone!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () async {
                      await Clipboard.setData(ClipboardData(text: s.phone!));
                      if (context.mounted) {
                        ScaffoldMessenger.of(context)
                          ..hideCurrentSnackBar()
                          ..showSnackBar(SnackBar(
                              content: Text(context.tr('site_phone_copied'))));
                      }
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.phone_rounded,
                              size: 15, color: scheme.primary),
                          const SizedBox(width: 4),
                          Text(s.phone!,
                              style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: scheme.primary)),
                          const SizedBox(width: 4),
                          Icon(Icons.copy_rounded,
                              size: 13, color: scheme.primary),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (onEdit != null)
            IconButton(
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined),
              tooltip: context.tr('site_edit'),
            ),
        ],
      ),
    );
  }
}
