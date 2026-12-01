import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/strings.dart';
import '../providers/auth_provider.dart';
import '../services/api_client.dart';
import '../services/donor_service.dart';
import '../widgets/app_widgets.dart';
import '../widgets/motion.dart';
import '../widgets/recovery_code_dialog.dart';

/// Pengaturan akun: profil, keamanan, preferensi undangan, dan hapus akun.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  void _toast(BuildContext context, String key) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(context.tr(key))));
  }

  Future<void> _editProfile(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => const _EditProfileDialog(),
    );
    if (ok == true && context.mounted) _toast(context, 'st_profile_saved');
  }

  Future<void> _changeEmail(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => const _ChangeEmailDialog(),
    );
    if (ok == true && context.mounted) _toast(context, 'st_email_changed');
  }

  Future<void> _changePassword(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => const _ChangePasswordDialog(),
    );
    if (ok == true && context.mounted) _toast(context, 'st_pass_changed');
  }

  Future<void> _regenerateCode(BuildContext context) async {
    final auth = context.read<AuthProvider>();
    String? code;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => _PasswordPrompt(
        title: context.tr('st_rc_regen_title'),
        message: context.tr('st_rc_regen_msg'),
        confirmLabel: context.tr('st_rc_regen_btn'),
        action: (pw) async => code = await auth.regenerateRecoveryCode(pw),
      ),
    );
    if (ok == true && code != null && context.mounted) {
      await showRecoveryCodeDialog(context, code!);
    }
  }

  Future<void> _deleteAccount(BuildContext context) async {
    final auth = context.read<AuthProvider>();
    final navigator = Navigator.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => _PasswordPrompt(
        title: context.tr('st_del_title'),
        message: context.tr('st_del_msg'),
        confirmLabel: context.tr('st_del_btn'),
        destructive: true,
        action: (pw) => auth.deleteAccount(pw),
      ),
    );
    // Setelah dihapus, sesi berakhir dan AuthGate kembali ke layar masuk.
    if (ok == true) navigator.popUntil((r) => r.isFirst);
  }

  Future<void> _pickDistance(BuildContext context) async {
    final auth = context.read<AuthProvider>();
    final service = DonorService(context.read<ApiClient>());
    final current = auth.user?.donor?.maxDistanceKm;
    final picked = await showModalBottomSheet<_DistanceChoice>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 4),
              child: Text(sheet.tr('st_dist_title'),
                  style: Theme.of(sheet)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text(sheet.tr('st_dist_desc'),
                  style: TextStyle(
                      color: Theme.of(sheet).colorScheme.onSurfaceVariant)),
            ),
            for (final km in const <int?>[null, 5, 10, 25, 50, 100])
              ListTile(
                title: Text(km == null
                    ? sheet.tr('st_dist_any')
                    : sheet.tr('st_dist_km', {'n': km})),
                trailing: km == current
                    ? Icon(Icons.check_circle,
                        color: Theme.of(sheet).colorScheme.primary)
                    : null,
                onTap: () => Navigator.pop(sheet, _DistanceChoice(km)),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (picked == null || !context.mounted) return;
    try {
      await service.setMaxDistance(picked.km);
      await auth.refreshUser();
      if (context.mounted) _toast(context, 'st_dist_saved');
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    if (user == null) return const Scaffold();
    final scheme = Theme.of(context).colorScheme;
    final donor = user.donor;

    return Scaffold(
      appBar: AppBar(title: Text(context.tr('st_title'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          _Section(
            title: context.tr('st_sec_account'),
            delay: 0,
            children: [
              _Tile(
                icon: Icons.person_outline_rounded,
                title: context.tr('st_edit_profile'),
                subtitle: user.phone == null || user.phone!.isEmpty
                    ? user.name
                    : '${user.name} • ${user.phone}',
                onTap: () => _editProfile(context),
              ),
              _Tile(
                icon: Icons.email_outlined,
                title: context.tr('email'),
                subtitle: user.email,
                onTap: () => _changeEmail(context),
              ),
            ],
          ),
          _Section(
            title: context.tr('st_sec_security'),
            delay: 80,
            children: [
              _Tile(
                icon: Icons.lock_reset_rounded,
                title: context.tr('st_change_pass'),
                subtitle: context.tr('st_change_pass_sub'),
                onTap: () => _changePassword(context),
              ),
              _Tile(
                icon: Icons.key_rounded,
                title: context.tr('st_recovery'),
                subtitle: context.tr(user.hasRecoveryCode
                    ? 'st_recovery_on'
                    : 'st_recovery_off'),
                badge: user.hasRecoveryCode ? null : context.tr('st_needs_action'),
                onTap: () => _regenerateCode(context),
              ),
            ],
          ),
          if (donor != null)
            _Section(
              title: context.tr('st_sec_donor'),
              delay: 160,
              children: [
                _Tile(
                  icon: Icons.social_distance_rounded,
                  title: context.tr('st_dist_title'),
                  subtitle: donor.maxDistanceKm == null
                      ? context.tr('st_dist_any')
                      : context.tr('st_dist_km', {'n': donor.maxDistanceKm!}),
                  onTap: () => _pickDistance(context),
                ),
              ],
            ),
          if (!user.isAdmin)
            _Section(
              title: context.tr('st_sec_danger'),
              delay: 240,
              children: [
                _Tile(
                  icon: Icons.delete_forever_rounded,
                  title: context.tr('st_del_title'),
                  subtitle: context.tr('st_del_sub'),
                  color: scheme.error,
                  onTap: () => _deleteAccount(context),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _DistanceChoice {
  final int? km;

  const _DistanceChoice(this.km);
}

class _Section extends StatelessWidget {
  final String title;
  final int delay;
  final List<Widget> children;

  const _Section(
      {required this.title, required this.delay, required this.children});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return FadeSlideIn(
      delay: Duration(milliseconds: delay),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
              child: Text(
                title.toUpperCase(),
                style: TextStyle(
                  fontSize: 12,
                  letterSpacing: 1,
                  fontWeight: FontWeight.w800,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < children.length; i++) ...[
                    if (i > 0) const Divider(indent: 70, height: 1),
                    children[i],
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final String? badge;
  final Color? color;
  final VoidCallback? onTap;

  const _Tile({
    required this.icon,
    required this.title,
    this.subtitle,
    this.badge,
    this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tint = color ?? scheme.primary;
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: tint.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(13),
        ),
        child: Icon(icon, color: tint, size: 22),
      ),
      title: Text(title,
          style: TextStyle(fontWeight: FontWeight.w700, color: color)),
      subtitle: subtitle == null ? null : Text(subtitle!),
      trailing: onTap == null
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (badge != null)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: scheme.error,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(badge!,
                        style: TextStyle(
                            color: scheme.onError,
                            fontSize: 11,
                            fontWeight: FontWeight.w700)),
                  ),
                Icon(Icons.chevron_right_rounded,
                    color: scheme.onSurfaceVariant),
              ],
            ),
    );
  }
}

/// Dialog ubah nama dan nomor HP.
class _EditProfileDialog extends StatefulWidget {
  const _EditProfileDialog();

  @override
  State<_EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends State<_EditProfileDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _phone;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthProvider>().user;
    _name = TextEditingController(text: user?.name ?? '');
    _phone = TextEditingController(text: user?.phone ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final auth = context.read<AuthProvider>();
    final navigator = Navigator.of(context);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await auth.updateProfile(name: _name.text, phone: _phone.text);
      navigator.pop(true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.tr('st_edit_profile')),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: context.tr('full_name'),
                  prefixIcon: const Icon(Icons.person_outline_rounded),
                ),
                validator: (v) => (v ?? '').trim().isEmpty
                    ? context
                        .tr('v_required', {'field': context.tr('full_name')})
                    : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: context.tr('phone_optional'),
                  helperText: context.tr('phone_help'),
                  helperMaxLines: 2,
                  prefixIcon: const Icon(Icons.phone_outlined),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 14),
                ErrorBox(_error!),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _loading ? null : () => Navigator.pop(context, false),
          child: Text(context.tr('cancel')),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
          onPressed: _loading ? null : _save,
          child: Text(context.tr('save')),
        ),
      ],
    );
  }
}

/// Dialog ganti kata sandi.
class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog();

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  bool _loading = false;
  bool _hide = true;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final auth = context.read<AuthProvider>();
    final navigator = Navigator.of(context);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await auth.changePassword(_current.text, _next.text);
      navigator.pop(true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  InputDecoration _deco(String label, {bool toggle = false}) => InputDecoration(
        labelText: label,
        prefixIcon: const Icon(Icons.lock_outline),
        suffixIcon: toggle
            ? IconButton(
                icon: Icon(_hide
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined),
                onPressed: () => setState(() => _hide = !_hide),
              )
            : null,
      );

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.tr('st_change_pass')),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _current,
                obscureText: _hide,
                textInputAction: TextInputAction.next,
                decoration: _deco(context.tr('st_current_pass'), toggle: true),
                validator: (v) => (v ?? '').isEmpty
                    ? context.tr(
                        'v_required', {'field': context.tr('st_current_pass')})
                    : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _next,
                obscureText: _hide,
                textInputAction: TextInputAction.next,
                decoration: _deco(context.tr('new_password')),
                validator: (v) =>
                    (v ?? '').length < 6 ? context.tr('v_pass_min') : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _confirm,
                obscureText: _hide,
                decoration: _deco(context.tr('confirm_password')),
                validator: (v) =>
                    v != _next.text ? context.tr('v_pass_mismatch') : null,
              ),
              if (_error != null) ...[
                const SizedBox(height: 14),
                ErrorBox(_error!),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _loading ? null : () => Navigator.pop(context, false),
          child: Text(context.tr('cancel')),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
          onPressed: _loading ? null : _save,
          child: Text(context.tr('save')),
        ),
      ],
    );
  }
}

/// Dialog konfirmasi dengan kata sandi untuk tindakan sensitif.
class _PasswordPrompt extends StatefulWidget {
  final String title;
  final String message;
  final String confirmLabel;
  final bool destructive;
  final Future<void> Function(String password) action;

  const _PasswordPrompt({
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.action,
    this.destructive = false,
  });

  @override
  State<_PasswordPrompt> createState() => _PasswordPromptState();
}

class _PasswordPromptState extends State<_PasswordPrompt> {
  final _ctrl = TextEditingController();
  bool _loading = false;
  bool _hide = true;
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    if (_ctrl.text.isEmpty) {
      setState(() => _error =
          context.tr('v_required', {'field': context.tr('password')}));
      return;
    }
    final navigator = Navigator.of(context);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await widget.action(_ctrl.text);
      navigator.pop(true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.message),
            const SizedBox(height: 16),
            TextField(
              controller: _ctrl,
              obscureText: _hide,
              onSubmitted: (_) => _confirm(),
              decoration: InputDecoration(
                labelText: context.tr('password'),
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  icon: Icon(_hide
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined),
                  onPressed: () => setState(() => _hide = !_hide),
                ),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 14),
              ErrorBox(_error!),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _loading ? null : () => Navigator.pop(context, false),
          child: Text(context.tr('cancel')),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 44),
            backgroundColor: widget.destructive ? scheme.error : null,
            foregroundColor: widget.destructive ? scheme.onError : null,
          ),
          onPressed: _loading ? null : _confirm,
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}

/// Dialog ubah email: butuh email baru dan kata sandi saat ini.
class _ChangeEmailDialog extends StatefulWidget {
  const _ChangeEmailDialog();

  @override
  State<_ChangeEmailDialog> createState() => _ChangeEmailDialogState();
}

class _ChangeEmailDialogState extends State<_ChangeEmailDialog> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;
  bool _hide = true;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final auth = context.read<AuthProvider>();
    final navigator = Navigator.of(context);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await auth.changeEmail(_email.text, _password.text);
      navigator.pop(true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = context.read<AuthProvider>().user?.email ?? '';
    return AlertDialog(
      title: Text(context.tr('st_email_title')),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.tr('st_email_note', {'email': current}),
                  style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 14),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: context.tr('st_email_new'),
                  prefixIcon: const Icon(Icons.email_outlined),
                ),
                validator: (v) => RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$')
                        .hasMatch((v ?? '').trim())
                    ? null
                    : context.tr('v_email_invalid'),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _password,
                obscureText: _hide,
                decoration: InputDecoration(
                  labelText: context.tr('st_current_pass'),
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    icon: Icon(_hide
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined),
                    onPressed: () => setState(() => _hide = !_hide),
                  ),
                ),
                validator: (v) => (v ?? '').isEmpty
                    ? context.tr(
                        'v_required', {'field': context.tr('st_current_pass')})
                    : null,
              ),
              if (_error != null) ...[
                const SizedBox(height: 14),
                ErrorBox(_error!),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _loading ? null : () => Navigator.pop(context, false),
          child: Text(context.tr('cancel')),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
          onPressed: _loading ? null : _save,
          child: Text(context.tr('save')),
        ),
      ],
    );
  }
}
