import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/strings.dart';
import '../services/api_client.dart';

/// Membungkus seluruh aplikasi dan menampilkan spanduk di atas
/// saat server tidak bisa dijangkau. Hilang sendiri begitu tersambung lagi.
class ConnectionScope extends StatelessWidget {
  final Widget child;

  const ConnectionScope({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final offline = context.read<ApiClient>().offline;
    return ValueListenableBuilder<bool>(
      valueListenable: offline,
      builder: (context, isOffline, _) {
        final scheme = Theme.of(context).colorScheme;
        final top = MediaQuery.paddingOf(context).top;
        return Column(
          children: [
            AnimatedSize(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut,
              child: isOffline
                  ? Material(
                      color: scheme.errorContainer,
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(16, top + 8, 16, 8),
                        child: Row(
                          children: [
                            Icon(Icons.wifi_off_rounded,
                                size: 18, color: scheme.onErrorContainer),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(context.tr('offline_banner'),
                                  style: TextStyle(
                                      color: scheme.onErrorContainer,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600)),
                            ),
                            SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: scheme.onErrorContainer),
                            ),
                          ],
                        ),
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeTop: isOffline,
                child: child,
              ),
            ),
          ],
        );
      },
    );
  }
}
