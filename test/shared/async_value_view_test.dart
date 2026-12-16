import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kampus_kayip_esya/data/api/app_exception.dart';
import 'package:kampus_kayip_esya/app/theme/app_theme.dart';
import 'package:kampus_kayip_esya/shared/widgets/async_value_view.dart';
import 'package:kampus_kayip_esya/shared/widgets/skeleton.dart';

Widget _wrap(AsyncValue<List<int>> value, {VoidCallback? onRetry}) =>
    MaterialApp(
      home: Scaffold(
        body: AsyncValueView<List<int>>(
          value: value,
          isEmpty: (l) => l.isEmpty,
          emptyTitle: 'Boş liste',
          onRetry: onRetry,
          data: (l) => Text('${l.length} kayıt'),
        ),
      ),
    );

void main() {
  testWidgets('yükleniyor', (tester) async {
    await tester.pumpWidget(_wrap(const AsyncLoading()));
    expect(find.byType(ItemCardsSkeleton), findsOneWidget);
    expect(find.bySemanticsLabel('Yükleniyor'), findsOneWidget);
  });

  testWidgets('iskeletler dar ekranda ve koyu temada taşmaz; hareket azaltma '
      'açıkken animasyon durur', (tester) async {
    tester.view.physicalSize = const Size(640, 1136);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    for (final skeleton in const [
      ItemCardsSkeleton(),
      CompactCardsSkeleton(),
      RowsSkeleton(),
      ItemDetailSkeleton(),
      ChatSkeleton(),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: Scaffold(body: skeleton),
          ),
        ),
      );
      // Sonsuz animasyon olsaydı burada zaman aşımına uğrardı.
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '$skeleton');
    }
  });

  testWidgets('hata türüne göre başlık ve simge', (tester) async {
    final cases = <Object, (String, IconData)>{
      const NetworkException('m'): (
        'Bağlantı kurulamadı',
        Icons.wifi_off_rounded,
      ),
      const ServerException(404, 'm'): ('Bulunamadı', Icons.search_off),
      const ServerException(403, 'm'): ('Erişim yok', Icons.lock_outline),
      const ServerException(500, 'm'): (
        'Sunucu hatası',
        Icons.cloud_off_outlined,
      ),
      StateError('x'): ('Bir sorun oluştu', Icons.error_outline),
    };
    for (final MapEntry(key: error, value: (title, icon)) in cases.entries) {
      await tester.pumpWidget(_wrap(AsyncError(error, StackTrace.empty)));
      expect(find.text(title), findsOneWidget);
      expect(find.byIcon(icon), findsOneWidget);
      // onRetry verilmediyse düğme yok.
      expect(find.text('Tekrar dene'), findsNothing);
    }
    // Beklenmeyen hatanın teknik metni kullanıcıya gösterilmez.
    expect(find.text('Beklenmeyen bir hata oluştu.'), findsOneWidget);
  });

  testWidgets('Tekrar dene sonrası hata yerine yükleniyor görünür', (
    tester,
  ) async {
    var calls = 0;
    final pending = Completer<List<int>>();
    final provider = FutureProvider<List<int>>(
      (ref) => ++calls == 1
          ? Future.error(const NetworkException('Bağlantı yok'))
          : pending.future,
    );
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        child: MaterialApp(
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => AsyncValueView(
                value: ref.watch(provider),
                onRetry: () => ref.invalidate(provider),
                data: (l) => Text('${l.length} kayıt'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Tekrar dene'));
    await tester.pump();
    expect(find.byType(ItemCardsSkeleton), findsOneWidget);
    expect(find.text('Bağlantı yok'), findsNothing);

    pending.complete([1]);
    await tester.pumpAndSettle();
    expect(find.text('1 kayıt'), findsOneWidget);
  });

  testWidgets('veri', (tester) async {
    await tester.pumpWidget(_wrap(const AsyncData([1, 2, 3])));
    expect(find.text('3 kayıt'), findsOneWidget);
  });

  testWidgets('boş', (tester) async {
    await tester.pumpWidget(_wrap(const AsyncData([])));
    expect(find.text('Boş liste'), findsOneWidget);
  });

  testWidgets('hata: AppException mesajı ve Tekrar dene', (tester) async {
    var retried = false;
    await tester.pumpWidget(
      _wrap(
        const AsyncError(NetworkException('Bağlantı yok'), StackTrace.empty),
        onRetry: () => retried = true,
      ),
    );
    expect(find.text('Bağlantı yok'), findsOneWidget);
    await tester.tap(find.text('Tekrar dene'));
    expect(retried, isTrue);
  });
}
