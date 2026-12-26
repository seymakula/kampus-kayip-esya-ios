import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'app/providers/core_providers.dart';
import 'features/notifications/background_check.dart';
import 'features/onboarding/onboarding_prefs.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final sharedPreferences = await SharedPreferences.getInstance();
  // Uygulama arka plandayken de bildirim kontrolü (iOS: BGTaskScheduler).
  await registerBackgroundCheck();
  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(sharedPreferences),
      ],
      // Otomatik yeniden deneme kapalı: hata ekranda görünür,
      // kullanıcı "Tekrar dene" ile kendisi yeniler.
      retry: (retryCount, error) => null,
      child: KampusKayipEsyaApp(
        onboardingPrefs: OnboardingPrefs(sharedPreferences),
      ),
    ),
  );
}
