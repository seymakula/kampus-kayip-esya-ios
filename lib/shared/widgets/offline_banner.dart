import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme/app_colors.dart';

/// Bağlantı yokken bütün ekranların üstünde ince kırmızı şerit; bağlantı
/// gelince kendiliğinden kaybolur (`MaterialApp.builder`).
class OfflineBannerHost extends StatelessWidget {
  const OfflineBannerHost({
    super.key,
    required this.offline,
    required this.child,
  });

  final bool offline;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // Ağaç yapısı iki durumda da aynı kalır; ekranların durumu sıfırlanmaz.
    return Column(
      children: [
        if (offline) const _Banner(),
        Expanded(
          key: const ValueKey('app'),
          child: MediaQuery.removePadding(
            context: context,
            // Üst güvenli alanı şerit kaplıyor.
            removeTop: offline,
            child: child,
          ),
        ),
      ],
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Material(
        color: p.lost,
        child: SafeArea(
          bottom: false,
          child: Semantics(
            liveRegion: true,
            container: true,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.wifi_off_rounded, size: 16, color: p.onTag),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'İnternet bağlantısı yok',
                      style: Theme.of(
                        context,
                      ).textTheme.labelLarge?.copyWith(color: p.onTag),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
