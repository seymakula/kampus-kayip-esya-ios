import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Telefonun ağ bağlantısı var mı (Wi-Fi, hücresel...). `false` iken üstte
/// "İnternet bağlantısı yok" şeridi görünür.
///
/// Ağ varken sunucuya ulaşılamaması ayrı bir durumdur; onu ekranlar
/// `NetworkException` ile gösterir.
final onlineProvider = StreamProvider<bool>((ref) async* {
  final connectivity = Connectivity();
  final List<ConnectivityResult> now;
  try {
    now = await connectivity.checkConnectivity();
  } catch (_) {
    // Durum okunamıyorsa (ör. eklentinin olmadığı testler) uyarı gösterme.
    yield true;
    return;
  }
  yield _isOnline(now);
  yield* connectivity.onConnectivityChanged.map(_isOnline);
});

bool _isOnline(List<ConnectivityResult> results) =>
    results.any((r) => r != ConnectivityResult.none);
