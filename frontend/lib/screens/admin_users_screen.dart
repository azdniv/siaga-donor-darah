import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../l10n/strings.dart';
import '../services/api_client.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/app_widgets.dart';
import '../widgets/motion.dart';

/// Kelola pengguna (cari, blokir), ekspor laporan CSV, dan log aktivitas admin.
class AdminUsersScreen extends StatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('au_title')),
        bottom: TabBar(
          controller: _tabs,
          tabs: [
            Tab(text: context.tr('au_tab_users')),
            Tab(text: context.tr('au_tab_reports')),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: const [_UsersTab(), _ReportsTab()],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Tab pengguna
// ---------------------------------------------------------------------------

class _UsersTab extends StatefulWidget {
  const _UsersTab();

  @override
  State<_UsersTab> createState() => _UsersTabState();
}

class _UsersTabState extends State<_UsersTab>
    with AutomaticKeepAliveClientMixin {
  late final ApiClient _api;
  final _search = TextEditingController();
  Timer? _debounce;

  String _status = 'all'; // all | active | blocked
  List<Map<String, dynamic>>? _items;
  int _total = 0;
  String? _error;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _api = context.read<ApiClient>();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final params = <String, String>{'limit': '100'};
    final q = _search.text.trim();
    if (q.isNotEmpty) params['q'] = q;
    if (_status != 'all') params['status'] = _status;
    try {
      final data = await _api.get('/admin/users?${Uri(queryParameters: params).query}')
          as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _items = (data['items'] as List<dynamic>).cast<Map<String, dynamic>>();
        _total = data['total'] as int;
        _error = null;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    }
  }

  void _onSearchChanged(String _) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), _load);
  }

  Future<void> _open(Map<String, dynamic> user) async {
    final changed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _UserSheet(userId: user['id'] as int),
    );
    if (changed == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final items = _items;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: TextField(
            controller: _search,
            onChanged: _onSearchChanged,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: context.tr('au_search_hint'),
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () {
                        _search.clear();
                        _load();
                        setState(() {});
                      },
                    ),
            ),
          ),
        ),
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            children: [
              for (final f in const ['all', 'active', 'blocked'])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(context.tr('au_filter_$f')),
                    selected: _status == f,
                    onSelected: (_) {
                      setState(() => _status = f);
                      _load();
                    },
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _load,
            child: _body(items),
          ),
        ),
      ],
    );
  }

  Widget _body(List<Map<String, dynamic>>? items) {
    if (_error != null && items == null) {
      return ListView(padding: const EdgeInsets.all(16), children: [ErrorBox(_error!)]);
    }
    if (items == null) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (var i = 0; i < 5; i++)
            const Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: SkeletonBox(height: 72),
            ),
        ],
      );
    }
    if (items.isEmpty) {
      return ListView(children: [
        EmptyState(
          icon: Icons.person_search_rounded,
          title: context.tr('au_empty'),
        ),
      ]);
    }
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      itemCount: items.length + 1,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, i) {
        if (i == 0) {
          return Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Text(context.tr('au_count', {'n': _total}),
                style: Theme.of(context).textTheme.bodySmall),
          );
        }
        final u = items[i - 1];
        return FadeSlideIn(
          delay: Duration(milliseconds: 30 * (i - 1).clamp(0, 8)),
          child: _UserTile(user: u, onTap: () => _open(u)),
        );
      },
    );
  }
}

class _UserTile extends StatelessWidget {
  final Map<String, dynamic> user;
  final VoidCallback onTap;

  const _UserTile({required this.user, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final blocked = user['is_blocked'] == true;
    final isAdmin = user['role'] == 'admin';
    final group = user['blood_group'] as String?;
    final name = (user['name'] as String?) ?? '?';
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor:
                blocked ? scheme.errorContainer : scheme.primaryContainer,
            foregroundColor:
                blocked ? scheme.onErrorContainer : scheme.onPrimaryContainer,
            child: blocked
                ? const Icon(Icons.block_rounded)
                : Text(name.isEmpty ? '?' : name[0].toUpperCase(),
                    style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 15)),
                Text(user['email'] as String? ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (group != null) _Pill(group, scheme.primary),
              if (isAdmin) _Pill(context.tr('role_admin'), scheme.tertiary),
              if (blocked) _Pill(context.tr('au_blocked'), scheme.error),
            ],
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final String text;
  final Color color;

  const _Pill(this.text, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 2),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(text,
          style: TextStyle(
              color: color, fontSize: 11, fontWeight: FontWeight.w700)),
    );
  }
}

/// Lembar detail satu pengguna dengan tombol blokir / buka blokir.
class _UserSheet extends StatefulWidget {
  final int userId;

  const _UserSheet({required this.userId});

  @override
  State<_UserSheet> createState() => _UserSheetState();
}

class _UserSheetState extends State<_UserSheet> {
  late final ApiClient _api;
  Map<String, dynamic>? _user;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _api = context.read<ApiClient>();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await _api.get('/admin/users/${widget.userId}')
          as Map<String, dynamic>;
      if (!mounted) return;
      setState(() => _user = data);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    }
  }

  Future<void> _toggleBlock() async {
    final u = _user!;
    final block = u['is_blocked'] != true;
    String? reason;
    if (block) {
      reason = await _askReason();
      if (reason == null) return;
    } else {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(ctx.tr('au_unblock_title')),
          content: Text(ctx.tr('au_unblock_body', {'name': u['name'] as String})),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(ctx.tr('cancel'))),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(ctx.tr('au_unblock'))),
          ],
        ),
      );
      if (ok != true) return;
    }
    setState(() => _busy = true);
    try {
      await _api.patch('/admin/users/${widget.userId}/block',
          {'blocked': block, if (reason != null) 'reason': reason});
      if (!mounted) return;
      Navigator.pop(context, true);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(context.tr(block ? 'au_done_block' : 'au_done_unblock'))));
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<String?> _askReason() {
    final c = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(ctx.tr('au_block_title')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(ctx.tr('au_block_body')),
              const SizedBox(height: 12),
              TextField(
                controller: c,
                autofocus: true,
                maxLength: 200,
                onChanged: (_) => setLocal(() {}),
                decoration:
                    InputDecoration(labelText: ctx.tr('au_reason_label')),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(ctx.tr('cancel'))),
            FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: Theme.of(ctx).colorScheme.error),
              onPressed: c.text.trim().length < 3
                  ? null
                  : () => Navigator.pop(ctx, c.text.trim()),
              child: Text(ctx.tr('au_block')),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(IconData icon, String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: Theme.of(context).colorScheme.outline),
            const SizedBox(width: 10),
            SizedBox(
                width: 104,
                child: Text(label, style: Theme.of(context).textTheme.bodySmall)),
            Expanded(child: Text(value)),
          ],
        ),
      );

  String _date(dynamic v) {
    if (v == null) return '-';
    final d = DateTime.tryParse('$v');
    return d == null ? '-' : formatDateTime(d);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final u = _user;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
            20, 0, 20, 16 + MediaQuery.of(context).viewInsets.bottom),
        child: _error != null
            ? ErrorBox(_error!)
            : u == null
                ? const SizedBox(
                    height: 160,
                    child: Center(child: CircularProgressIndicator()))
                : SingleChildScrollView(child: _content(u, scheme)),
      ),
    );
  }

  Widget _content(Map<String, dynamic> u, ColorScheme scheme) {
    final blocked = u['is_blocked'] == true;
    final isAdmin = u['role'] == 'admin';
    final summary = (u['summary'] as Map<String, dynamic>?) ?? {};
    final group = u['blood_type'] == null
        ? '-'
        : '${u['blood_type']}${u['rhesus']}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(u['name'] as String,
            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        if (blocked)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: scheme.errorContainer,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              context.tr('au_blocked_note', {
                'reason': (u['blocked_reason'] as String?) ?? '-',
              }),
              style: TextStyle(color: scheme.onErrorContainer),
            ),
          ),
        _row(Icons.mail_outline_rounded, context.tr('au_email'), u['email'] as String),
        _row(Icons.phone_outlined, context.tr('au_phone'),
            (u['phone'] as String?) ?? '-'),
        _row(Icons.water_drop_outlined, context.tr('au_blood'), group),
        _row(Icons.event_outlined, context.tr('au_joined'), _date(u['created_at'])),
        _row(Icons.login_rounded, context.tr('au_last_login'),
            _date(u['last_login_at'])),
        const Divider(height: 24),
        Row(
          children: [
            _stat(context.tr('au_stat_requests'), '${summary['requests'] ?? 0}'),
            _stat(context.tr('au_stat_accepted'), '${summary['accepted'] ?? 0}'),
            _stat(context.tr('au_stat_donations'), '${summary['donations'] ?? 0}'),
          ],
        ),
        const SizedBox(height: 16),
        if (isAdmin)
          Text(context.tr('au_admin_protected'),
              style: Theme.of(context).textTheme.bodySmall)
        else
          SizedBox(
            width: double.infinity,
            child: AppButton(
              label: context.tr(blocked ? 'au_unblock' : 'au_block'),
              icon: blocked ? Icons.lock_open_rounded : Icons.block_rounded,
              style: blocked ? AppButtonStyle.filled : AppButtonStyle.outlined,
              loading: _busy,
              onPressed: _busy ? null : _toggleBlock,
            ),
          ),
      ],
    );
  }

  Widget _stat(String label, String value) => Expanded(
        child: Column(
          children: [
            Text(value,
                style: const TextStyle(
                    fontSize: 22, fontWeight: FontWeight.w800)),
            Text(label,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      );
}

// ---------------------------------------------------------------------------
// Tab laporan: ekspor CSV + log aktivitas
// ---------------------------------------------------------------------------

class _ReportsTab extends StatefulWidget {
  const _ReportsTab();

  @override
  State<_ReportsTab> createState() => _ReportsTabState();
}

class _ReportsTabState extends State<_ReportsTab>
    with AutomaticKeepAliveClientMixin {
  late final ApiClient _api;
  List<Map<String, dynamic>>? _logs;
  String? _logError;
  String? _exporting;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _api = context.read<ApiClient>();
    _loadLogs();
  }

  Future<void> _loadLogs() async {
    try {
      final data = await _api.get('/admin/logs?limit=50') as List<dynamic>;
      if (!mounted) return;
      setState(() {
        _logs = data.cast<Map<String, dynamic>>();
        _logError = null;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _logError = e.message);
    }
  }

  Future<void> _export(String kind) async {
    setState(() => _exporting = kind);
    try {
      final csv = await _api.getText('/admin/export/$kind');
      if (!mounted) return;
      setState(() => _exporting = null);
      await _showPreview(kind, csv);
      _loadLogs();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _exporting = null);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _showPreview(String kind, String csv) {
    final lines = csv.trim().split(RegExp(r'\r?\n'));
    final rows = lines.length - 1;
    final preview = lines.take(8).join('\n');
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.tr('au_preview_title', {'n': rows})),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Text(preview,
                    style: const TextStyle(
                        fontFamily: 'monospace', fontSize: 11, height: 1.5)),
              ),
              if (lines.length > 8) ...[
                const SizedBox(height: 8),
                Text(ctx.tr('au_preview_more', {'n': lines.length - 8}),
                    style: Theme.of(ctx).textTheme.bodySmall),
              ],
              const SizedBox(height: 12),
              Text(ctx.tr('au_preview_hint'),
                  style: Theme.of(ctx).textTheme.bodySmall),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(ctx.tr('close'))),
          FilledButton.icon(
            icon: const Icon(Icons.copy_rounded, size: 18),
            label: Text(ctx.tr('au_copy_all')),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: csv));
              if (!ctx.mounted) return;
              Navigator.pop(ctx);
              ScaffoldMessenger.of(ctx).showSnackBar(
                  SnackBar(content: Text(ctx.tr('au_copied'))));
            },
          ),
        ],
      ),
    );
  }

  Widget _exportCard(String kind, IconData icon) {
    final busy = _exporting == kind;
    return AppCard(
      onTap: _exporting == null ? () => _export(kind) : null,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Icon(icon, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.tr('au_export_$kind'),
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(context.tr('au_export_${kind}_sub'),
                    style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          busy
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.file_download_outlined),
        ],
      ),
    );
  }

  IconData _logIcon(String action) => switch (action) {
        'user_blocked' => Icons.block_rounded,
        'user_unblocked' => Icons.lock_open_rounded,
        'request_approved' => Icons.check_circle_outline_rounded,
        'request_rejected' => Icons.cancel_outlined,
        'export' => Icons.file_download_outlined,
        _ => Icons.history_rounded,
      };

  Color _logColor(String action) {
    final scheme = Theme.of(context).colorScheme;
    final p = context.palette;
    return switch (action) {
      'user_blocked' || 'request_rejected' => scheme.error,
      'request_approved' || 'user_unblocked' => p.success,
      _ => scheme.outline,
    };
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final logs = _logs;
    return RefreshIndicator(
      onRefresh: _loadLogs,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          Text(context.tr('au_export_head'),
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 10),
          _exportCard('requests', Icons.water_drop_outlined),
          const SizedBox(height: 10),
          _exportCard('donations', Icons.favorite_border_rounded),
          const SizedBox(height: 10),
          _exportCard('users', Icons.people_outline_rounded),
          const SizedBox(height: 24),
          Text(context.tr('au_log_head'),
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 10),
          if (_logError != null && logs == null) ErrorBox(_logError!),
          if (logs == null && _logError == null)
            const SkeletonBox(height: 120),
          if (logs != null && logs.isEmpty)
            Text(context.tr('au_log_empty')),
          if (logs != null)
            for (final l in logs)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(_logIcon(l['action'] as String),
                        size: 20, color: _logColor(l['action'] as String)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(context.tr('au_log_${l['action']}')),
                          if ((l['detail'] as String?)?.isNotEmpty ?? false)
                            Text(l['detail'] as String,
                                style: Theme.of(context).textTheme.bodySmall),
                          Text(
                            '${l['actor_name']} · ${_when(l['created_at'])}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  String _when(dynamic v) {
    final d = DateTime.tryParse('$v');
    return d == null ? '' : formatWhen(d);
  }
}
