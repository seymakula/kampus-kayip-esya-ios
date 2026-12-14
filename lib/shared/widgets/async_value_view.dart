import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/app_colors.dart';
import '../../data/api/app_exception.dart';
import 'placeholder_view.dart';
import 'skeleton.dart';

/// Her veri ekranının ortak yükleniyor / hata / boş / veri gösterimi.
///
/// - Yükleniyor: [loading] (varsayılan iskelet kartlar)
/// - Hata: [AppException] türüne göre simge, başlık ve mesaj + "Tekrar dene"
/// - Boş: simge, açıklama ve varsa sonraki adım ([emptyAction])
///
/// ```dart
/// AsyncValueView(
///   value: ref.watch(itemListProvider(null)),
///   isEmpty: (items) => items.isEmpty,
///   onRetry: () => ref.invalidate(itemListProvider(null)),
///   data: (items) => ListView(...),
/// )
/// ```
class AsyncValueView<T> extends StatelessWidget {
  const AsyncValueView({
    super.key,
    required this.value,
    required this.data,
    this.isEmpty,
    this.onRetry,
    this.loading = const ItemCardsSkeleton(),
    this.emptyAction,
    this.emptyIcon = Icons.inbox_outlined,
    this.emptyTitle = 'Henüz bir şey yok',
    this.emptyMessage = 'Burada gösterilecek kayıt bulunamadı.',
  });

  final AsyncValue<T> value;
  final Widget Function(T data) data;
  final bool Function(T data)? isEmpty;
  final VoidCallback? onRetry;

  /// İlk yükleme görünümü; ekranın içeriğine benzeyen iskelet.
  final Widget loading;

  /// Boş durumdaki düğme (ör. "İlk ilanını aç").
  final Widget? emptyAction;
  final IconData emptyIcon;
  final String emptyTitle;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    return switch (value) {
      // Yenilenirken eski veri ekranda kalır.
      AsyncValue(:final value?) =>
        (isEmpty?.call(value) ?? false)
            ? PlaceholderView(
                icon: emptyIcon,
                title: emptyTitle,
                message: emptyMessage,
                action: emptyAction,
              )
            : data(value),
      // "Tekrar dene" sonrası hata değil, yeniden yükleniyor görünür.
      AsyncValue(isLoading: true) => loading,
      AsyncValue(:final error?) => ErrorStateView(
        error: error,
        onRetry: onRetry,
      ),
      _ => loading,
    };
  }
}

/// Hata durumu: türüne göre simge ve başlık, altında ne olduğunu anlatan mesaj.
class ErrorStateView extends StatelessWidget {
  const ErrorStateView({super.key, required this.error, this.onRetry});

  final Object error;
  final VoidCallback? onRetry;

  static (IconData, String) _look(Object error) => switch (error) {
    NetworkException() => (Icons.wifi_off_rounded, 'Bağlantı kurulamadı'),
    UnauthorizedException() => (Icons.lock_clock_outlined, 'Oturum kapandı'),
    ServerException(statusCode: 403) => (Icons.lock_outline, 'Erişim yok'),
    ServerException(statusCode: 404) => (Icons.search_off, 'Bulunamadı'),
    ServerException(statusCode: >= 500) => (
      Icons.cloud_off_outlined,
      'Sunucu hatası',
    ),
    _ => (Icons.error_outline, 'Bir sorun oluştu'),
  };

  @override
  Widget build(BuildContext context) {
    final message = switch (error) {
      AppException(:final message) => message,
      _ => 'Beklenmeyen bir hata oluştu.',
    };
    final (icon, title) = _look(error);
    final theme = Theme.of(context);
    final p = context.palette;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: p.lostText),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(color: p.muted),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 20),
              FilledButton.tonalIcon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Tekrar dene'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
