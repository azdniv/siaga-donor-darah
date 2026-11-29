import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/strings.dart';
import '../providers/auth_provider.dart';
import '../services/api_client.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';
import '../widgets/motion.dart';

/// Atur ulang kata sandi memakai kode pemulihan (tanpa email).
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  bool _loading = false;
  bool _hide = true;
  bool _done = false;
  String? _error;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _codeCtrl.dispose();
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final auth = context.read<AuthProvider>();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await auth.resetPassword(
        email: _emailCtrl.text,
        code: _codeCtrl.text,
        newPassword: _passCtrl.text,
      );
      if (mounted) setState(() => _done = true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          children: [
            const AuthHero(compact: true, showBack: true),
            Transform.translate(
              offset: const Offset(0, -32),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: FadeSlideIn(
                    child: AppCard(
                      padding: const EdgeInsets.all(22),
                      child: _done ? _success(context) : _form(context, theme),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _success(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(Icons.check_circle_rounded,
            size: 56, color: context.palette.success),
        const SizedBox(height: 12),
        Text(context.tr('fp_done_title'),
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Text(context.tr('fp_done_desc'),
            textAlign: TextAlign.center,
            style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
        const SizedBox(height: 22),
        AppButton(
          label: context.tr('login_btn'),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }

  Widget _form(BuildContext context, ThemeData theme) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(context.tr('fp_title'),
              style: theme.textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(context.tr('fp_subtitle'),
              style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 20),
          TextFormField(
            controller: _emailCtrl,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: context.tr('email'),
              prefixIcon: const Icon(Icons.email_outlined),
            ),
            validator: (v) {
              final value = (v ?? '').trim();
              if (value.isEmpty) {
                return context
                    .tr('v_required', {'field': context.tr('email')});
              }
              return value.contains('@') ? null : context.tr('v_email_invalid');
            },
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _codeCtrl,
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: context.tr('fp_code'),
              hintText: 'XXXX-XXXX',
              prefixIcon: const Icon(Icons.key_rounded),
            ),
            validator: (v) => (v ?? '').trim().isEmpty
                ? context.tr('v_required', {'field': context.tr('fp_code')})
                : null,
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _passCtrl,
            obscureText: _hide,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: context.tr('new_password'),
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                icon: Icon(_hide
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined),
                onPressed: () => setState(() => _hide = !_hide),
              ),
            ),
            validator: (v) =>
                (v ?? '').length < 6 ? context.tr('v_pass_min') : null,
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _confirmCtrl,
            obscureText: _hide,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              labelText: context.tr('confirm_password'),
              prefixIcon: const Icon(Icons.lock_outline),
            ),
            validator: (v) =>
                v != _passCtrl.text ? context.tr('v_pass_mismatch') : null,
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            child: _error == null
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: ErrorBox(_error!),
                  ),
          ),
          const SizedBox(height: 22),
          AppButton(
            label: context.tr('fp_btn'),
            loading: _loading,
            onPressed: _submit,
          ),
          const SizedBox(height: 8),
          Text(
            context.tr('fp_hint'),
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 12.5, color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
