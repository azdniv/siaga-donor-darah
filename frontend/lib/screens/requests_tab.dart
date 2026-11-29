import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/strings.dart';
import '../models/blood_request.dart';
import '../providers/notification_provider.dart';
import '../services/api_client.dart';
import '../services/request_service.dart';
import '../widgets/app_widgets.dart';
import '../widgets/motion.dart';
import '../widgets/request_widgets.dart';
import '../widgets/status_chip.dart';
import 'create_request_screen.dart';
import 'request_detail_screen.dart';

enum _Filter { all, active, pending, done, closed }

/// Daftar permintaan darah milik pengguna: cari, saring, dan lihat progres.
class RequestsTab extends StatefulWidget {
  const RequestsTab({super.key});

  @override
  State<RequestsTab> createState() => _RequestsTabState();
}

class _RequestsTabState extends State<RequestsTab> {
  late final RequestService _service;
  late final NotificationProvider _notif;
  final _search = TextEditingController();
  List<BloodRequest> _items = [];
  bool _loading = true;
  String? _error;
  int _notifVersion = 0;
  _Filter _filter = _Filter.all;
  String _query = '';

  void _onNotif() {
    if (_notif.version != _notifVersion) {
      _notifVersion = _notif.version;
      _load();
    }
  }

  @override
  void initState() {
    super.initState();
    _notif = context.read<NotificationProvider>();
    _notifVersion = _notif.version;
    _notif.addListener(_onNotif);
    _service = RequestService(context.read<ApiClient>());
    _load();
  }

  @override
  void dispose() {
    _notif.removeListener(_onNotif);
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _items.isEmpty;
      _error = null;
    });
    try {
      final data = await _service.mine();
      if (!mounted) return;
      setState(() {
        _items = data;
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

  Future<void> _create() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const CreateRequestScreen()),
    );
    if (created == true) _load();
  }

  Future<void> _open(BloodRequest r) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => RequestDetailScreen(requestId: r.id)),
    );
    _load();
  }

  bool _matches(BloodRequest r) {
    final ok = switch (_filter) {
      _Filter.all => true,
      _Filter.active => r.isActive,
      _Filter.pending => r.isPending,
      _Filter.done => r.status == 'fulfilled',
      _Filter.closed => const ['rejected', 'expired', 'cancelled']
          .contains(r.status),
    };
    if (!ok) return false;
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return r.patientName.toLowerCase().contains(q) ||
        r.hospitalName.toLowerCase().contains(q) ||
        r.bloodLabel.toLowerCase() == q;
  }

  /// Aktif lebih dulu, yang kritis di atas, lalu yang terbaru.
  List<BloodRequest> get _visible {
    final list = _items.where(_matches).toList();
    int rank(BloodRequest r) => r.isOpen ? 0 : 1;
    int urg(BloodRequest r) =>
        r.urgency == 'critical' ? 0 : (r.urgency == 'urgent' ? 1 : 2);
    list.sort((a, b) {
      final c = rank(a).compareTo(rank(b));
      if (c != 0) return c;
      if (a.isOpen) {
        final u = urg(a).compareTo(urg(b));
        if (u != 0) return u;
      }
      return b.createdAt.compareTo(a.createdAt);
    });
    return list;
  }

  String _filterLabel(_Filter f) => context.tr(switch (f) {
        _Filter.all => 'f_all',
        _Filter.active => 'f_active',
        _Filter.pending => 'f_pending',
        _Filter.done => 'f_done',
        _Filter.closed => 'f_closed',
      });

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Column(
        children: [
          TextField(
            controller: _search,
            onChanged: (v) => setState(() => _query = v),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: context.tr('req_search'),
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () {
                        _search.clear();
                        setState(() => _query = '');
                      },
                    ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 38,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final f in _Filter.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(_filterLabel(f)),
                      selected: _filter == f,
                      onSelected: (_) => setState(() => _filter = f),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _list() {
    if (_loading) return const CardSkeletonList();
    if (_error != null && _items.isEmpty) {
      return ListView(children: [
        LoadError(message: _error!, onRetry: _load),
      ]);
    }
    if (_items.isEmpty) {
      return ListView(children: [
        EmptyState(
          icon: Icons.bloodtype_outlined,
          title: context.tr('req_empty_title'),
          message: context.tr('req_empty_msg'),
        ),
      ]);
    }
    final items = _visible;
    if (items.isEmpty) {
      return ListView(children: [
        EmptyState(
          icon: Icons.search_off_rounded,
          title: context.tr('req_no_match'),
          message: context.tr('req_no_match_msg'),
        ),
      ]);
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (_, i) => FadeSlideIn(
        key: ValueKey(items[i].id),
        delay: Duration(milliseconds: 40 * (i > 6 ? 6 : i)),
        child: _RequestCard(request: items[i], onTap: () => _open(items[i])),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          _header(),
          Expanded(child: RefreshIndicator(onRefresh: _load, child: _list())),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _create,
        icon: const Icon(Icons.add_rounded),
        label: Text(context.tr('new_request')),
      ),
    );
  }
}

class _RequestCard extends StatelessWidget {
  final BloodRequest request;
  final VoidCallback onTap;

  const _RequestCard({required this.request, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final r = request;
    final scheme = Theme.of(context).colorScheme;
    final stripe = r.isOpen ? urgencyColor(context, r.urgency) : scheme.outline;
    final fraction =
        r.unitsNeeded == 0 ? 0.0 : (r.donated / r.unitsNeeded).clamp(0.0, 1.0);

    return AppCard(
      padding: EdgeInsets.zero,
      onTap: onTap,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 5, color: stripe),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        BloodBadge(r.bloodLabel),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(r.patientName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700)),
                              const SizedBox(height: 2),
                              Text(
                                '${r.hospitalName} • ${context.tr('req_units', {
                                      'n': r.unitsNeeded
                                    })}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    color: scheme.onSurfaceVariant,
                                    fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        StatusChip(r.status),
                        if (r.isOpen && r.urgency != 'normal')
                          UrgencyBadge(r.urgency),
                        if (r.isOpen && r.neededBy != null)
                          DueCountdown(neededBy: r.neededBy!),
                      ],
                    ),
                    if (r.isActive) ...[
                      const SizedBox(height: 12),
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: fraction),
                        duration: const Duration(milliseconds: 700),
                        curve: Curves.easeOutCubic,
                        builder: (_, v, __) => ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                              value: v, minHeight: 7),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        context.tr('req_progress', {
                          'done': r.donated,
                          'total': r.unitsNeeded
                        }),
                        style: const TextStyle(
                            fontSize: 12.5, fontWeight: FontWeight.w600),
                      ),
                      Text(
                        context.tr('req_stats',
                            {'i': r.invited, 'c': r.committed}),
                        style: TextStyle(
                            fontSize: 12, color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
