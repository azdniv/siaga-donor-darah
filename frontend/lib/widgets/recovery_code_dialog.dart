import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/strings.dart';
import '../theme/app_theme.dart';

/// Menampilkan kode pemulihan kata sandi satu kali. Dialog baru bisa ditutup
/// setelah pengguna menyatakan sudah menyimpannya.
Future<void> showRecoveryCodeDialog(BuildContext context, String code) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _RecoveryCodeDialog(code: code),
  );
}

class _RecoveryCodeDialog extends StatefulWidget {
  final String code;

  const _RecoveryCodeDialog({required this.code});

  @override
  State<_RecoveryCodeDialog> createState() => _RecoveryCodeDialogState();
}

class _RecoveryCodeDialogState extends State<_RecoveryCodeDialog> {
  bool _saved = false;
  bool _copied = false;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.code));
    if (mounted) setState(() => _copied = true);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.palette;
    return AlertDialog(
      icon: Icon(Icons.key_rounded, color: palette.heroStart, size: 34),
      title: Text(context.tr('rc_title'), textAlign: TextAlign.center),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(context.tr('rc_desc'), textAlign: TextAlign.center),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 18),
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(18),
              ),
              child: SelectableText(
                widget.code,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 28,
                  letterSpacing: 3,
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: scheme.onPrimaryContainer,
                ),
              ),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: _copy,
              icon: Icon(
                  _copied ? Icons.check_rounded : Icons.copy_rounded,
                  size: 18),
              label: Text(context.tr(_copied ? 'rc_copied' : 'rc_copy')),
            ),
            const SizedBox(height: 4),
            Text(
              context.tr('rc_warn'),
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 12.5, color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            CheckboxListTile(
              value: _saved,
              onChanged: (v) => setState(() => _saved = v ?? false),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(context.tr('rc_saved'),
                  style: const TextStyle(fontSize: 14)),
            ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
          onPressed: _saved ? () => Navigator.of(context).pop() : null,
          child: Text(context.tr('rc_done')),
        ),
      ],
    );
  }
}
