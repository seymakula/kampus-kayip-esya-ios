import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers/core_providers.dart';
import '../../app/theme/app_colors.dart';
import 'local_notifier.dart';

/// Kullanıcının bildirim izni açıklamasına verdiği cevap.
enum NotificationPrompt {
  /// Açıklama henüz gösterilmedi: iOS'un izin penceresi açılmadan önce
  /// ana sayfada neden izin istendiğini anlatan kart çıkar.
  unasked,

  /// "İzin ver" dendi; izin her girişte (sessizce) yeniden kontrol edilir.
  accepted,

  /// "Şimdi değil" dendi; Bildirimler ekranında yeniden açma önerilir.
  later,
}

/// İzin açıklamasının durumu; telefonda saklanır.
///
/// iOS izin penceresini bir kez gösterir; kullanıcı orada reddederse yalnızca
/// Ayarlar'dan açılabilir. Bu yüzden pencereden önce kısa bir açıklama
/// gösterilir ve pencere yalnızca kullanıcı "İzin ver" deyince açılır.
class NotificationPromptNotifier extends Notifier<NotificationPrompt> {
  static const key = 'notification_prompt';

  @override
  NotificationPrompt build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    // Kalıcı ayar yoksa (bazı testler) eski davranış: izin doğrudan istenir.
    if (prefs == null) return NotificationPrompt.accepted;
    return NotificationPrompt.values.asNameMap()[prefs.getString(key)] ??
        NotificationPrompt.unasked;
  }

  /// "İzin ver": cevabı saklar ve iOS'un izin penceresini açar.
  Future<bool> accept() async {
    await _save(NotificationPrompt.accepted);
    return ref.read(localNotifierProvider).requestPermission();
  }

  /// "Şimdi değil": kart kapanır, izin istenmez.
  Future<void> later() => _save(NotificationPrompt.later);

  Future<void> _save(NotificationPrompt value) async {
    state = value;
    await ref.read(sharedPreferencesProvider)?.setString(key, value.name);
  }
}

final notificationPromptProvider =
    NotifierProvider<NotificationPromptNotifier, NotificationPrompt>(
      NotificationPromptNotifier.new,
    );

/// İzin penceresinden önceki kısa açıklama; ana sayfa listesinin başında.
class NotificationPermissionCard extends ConsumerWidget {
  const NotificationPermissionCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final notifier = ref.read(notificationPromptProvider.notifier);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 0, 6),
        child: Row(
          children: [
            Icon(Icons.notifications_active_outlined, color: p.accentText),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Bildirimleri aç',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  Text(
                    'Talebin onaylanınca ya da mesaj gelince haber verelim.',
                    style: TextStyle(color: p.muted, fontSize: 13),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: notifier.accept,
              child: const Text('İzin ver'),
            ),
            IconButton(
              tooltip: 'Şimdi değil',
              onPressed: notifier.later,
              icon: const Icon(Icons.close),
            ),
          ],
        ),
      ),
    );
  }
}
