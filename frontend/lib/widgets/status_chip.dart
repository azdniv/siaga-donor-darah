import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'request_widgets.dart';

/// Label status permintaan dengan warna sesuai statusnya.
class StatusChip extends StatelessWidget {
  final String status;

  const StatusChip(this.status, {super.key});

  Color _color(BuildContext context) {
    final palette = context.palette;
    switch (status) {
      case 'active':
        return palette.info;
      case 'fulfilled':
        return palette.success;
      case 'pending_verification':
        return palette.warning;
      case 'rejected':
        return Theme.of(context).colorScheme.error;
      default:
        return Theme.of(context).colorScheme.onSurfaceVariant;
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _color(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        requestStatusText(context, status),
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
