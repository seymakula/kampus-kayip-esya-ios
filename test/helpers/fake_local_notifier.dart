import 'dart:async';

import 'package:kampus_kayip_esya/data/models/models.dart';
import 'package:kampus_kayip_esya/features/notifications/local_notifier.dart';

/// Gösterilen yerel bildirimleri kaydeder; dokunuşu testten tetikler.
class FakeLocalNotifier implements LocalNotifier {
  final shown = <(AppNotification, int?)>[];
  int permissionRequests = 0;
  final _taps = StreamController<String>.broadcast();

  /// Kullanıcı telefonda bildirime dokunmuş gibi.
  void tap(String link) => _taps.add(link);

  @override
  Future<void> init() async {}

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    return true;
  }

  @override
  Future<void> show(AppNotification notification, {int? badge}) async =>
      shown.add((notification, badge));

  @override
  Stream<String> get taps => _taps.stream;
}
