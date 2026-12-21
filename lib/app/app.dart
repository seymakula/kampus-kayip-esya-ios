import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/onboarding/onboarding_prefs.dart';
import '../features/notifications/local_notifier.dart';
import '../features/notifications/notification_links.dart';
import '../features/notifications/notification_permission.dart';
import '../features/notifications/notifications_provider.dart';
import 'providers/auth_provider.dart';
import '../shared/widgets/offline_banner.dart';
import 'providers/chat_providers.dart';
import 'providers/connectivity_provider.dart';
import 'providers/theme_mode_provider.dart';
import 'refresh_on_reconnect.dart';
import 'router/app_router.dart';
import 'theme/app_theme.dart';

class KampusKayipEsyaApp extends ConsumerStatefulWidget {
  const KampusKayipEsyaApp({super.key, required this.onboardingPrefs});

  final OnboardingPrefs onboardingPrefs;

  @override
  ConsumerState<KampusKayipEsyaApp> createState() => _KampusKayipEsyaAppState();
}

class _KampusKayipEsyaAppState extends ConsumerState<KampusKayipEsyaApp>
    with WidgetsBindingObserver {
  // Router'ın dinlediği oturum durumu; Riverpod'dan buraya aktarılır.
  final _authStatus = ValueNotifier(AuthStatus.unknown);

  // Router bir kez oluşturulur; build'de oluşturulursa gezinme durumu sıfırlanır.
  late final GoRouter _router = createAppRouter(
    onboardingPrefs: widget.onboardingPrefs,
    authStatus: _authStatus,
  );

  // Bildirimler: uygulama açıkken düzenli kontrol, yerel bildirime
  // dokununca ilgili ekran.
  Timer? _poll;
  StreamSubscription<String>? _taps;

  @override
  void initState() {
    super.initState();
    ref.listenManual(
      authStateProvider,
      (_, next) => _authStatus.value = next.status,
      fireImmediately: true,
    );
    final local = ref.read(localNotifierProvider);
    _taps = local.taps.listen((link) {
      final route = notificationRoute(link);
      if (route != null) _router.push(route);
    });
    // İzin, giriş yapılınca istenir (giriş ekranında değil). İlk seferde
    // iOS penceresi açılmaz; önce ana sayfadaki kart neden istendiğini
    // anlatır, pencere kullanıcı "İzin ver" deyince açılır.
    local.init().then((_) {
      if (!mounted) return;
      ref.listenManual(authStateProvider.select((s) => s.isLoggedIn), (
        _,
        loggedIn,
      ) {
        if (loggedIn &&
            ref.read(notificationPromptProvider) ==
                NotificationPrompt.accepted) {
          local.requestPermission();
        }
      }, fireImmediately: true);
    });
    _poll = Timer.periodic(
      notificationPollInterval,
      (_) => _checkNotifications(),
    );

    // Sohbet bağlantısı uygulama boyunca yaşar: girişte bağlanır, çıkışta
    // kapanır (chatServiceProvider).
    ref.listenManual(chatServiceProvider, (_, _) {});
    // Hub "Notify": anlık bildirim listeye, rozete ve yerel bildirime.
    ref.listenManual(chatNotificationsProvider, (_, next) {
      if (next case AsyncData(:final value)) {
        ref.read(notificationsProvider.notifier).receive(value);
      }
    });
    // Bağlantı geri gelince açık ekranlar kendiliğinden tazelenir.
    ref.listenManual(onlineProvider, (previous, next) {
      if (previous?.value == false && next.value == true) {
        refreshOnReconnect(ref);
      }
    });
    WidgetsBinding.instance.addObserver(this);
  }

  /// Arka plandayken iOS bağlantıyı keser; ön plana dönünce yeniden bağlan
  /// ve kaçırılan bildirimlere bak.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        ref.read(authStateProvider).isLoggedIn) {
      ref.read(chatServiceProvider).ensureConnected();
      _checkNotifications();
    }
  }

  void _checkNotifications() => ref.read(notificationsProvider.notifier).poll();

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    _taps?.cancel();
    _router.dispose();
    _authStatus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Kampüs Kayıp Eşya',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ref.watch(themeModeProvider),
      builder: (context, child) => Consumer(
        builder: (context, ref, _) => OfflineBannerHost(
          offline: ref.watch(onlineProvider).value == false,
          child: child!,
        ),
      ),
      routerConfig: _router,
      // Tarih seçici, metin seçme menüsü gibi sistem metinleri Türkçe.
      locale: const Locale('tr'),
      supportedLocales: const [Locale('tr')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
    );
  }
}
