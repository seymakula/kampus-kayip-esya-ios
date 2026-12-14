import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:signalr_netcore/errors.dart';
import 'package:signalr_netcore/signalr_client.dart';

import '../api/app_exception.dart';
import '../models/models.dart';
import 'chat_service.dart';

/// Web API'deki `ChatHub` (`/hubs/chat`) bağlantısı.
///
/// WebSocket başlık gönderemediği için token `access_token` sorgusuyla
/// gider; bunu kütüphane `accessTokenFactory` ile kendisi yapar.
class SignalRChatService implements ChatService {
  SignalRChatService({required this.baseUrl, required this.readToken});

  final String baseUrl;

  /// Keychain'deki JWT; yoksa bağlanılmaz.
  final Future<String?> Function() readToken;

  HubConnection? _hub;
  Future<void>? _connecting;
  int? _activeClaimId;
  bool _disposed = false;

  final _messages = StreamController<Message>.broadcast();
  final _notifications = StreamController<AppNotification>.broadcast();
  final _status = StreamController<ChatStatus>.broadcast();
  ChatStatus _current = ChatStatus.disconnected;

  @override
  Stream<Message> get messages => _messages.stream;

  @override
  Stream<AppNotification> get notifications => _notifications.stream;

  @override
  Stream<ChatStatus> get statusChanges => _status.stream;

  @override
  ChatStatus get status => _current;

  @override
  int? get activeClaimId => _activeClaimId;

  bool get _connected => _hub?.state == HubConnectionState.Connected;

  void _setStatus(ChatStatus value) {
    if (_current == value || _disposed) return;
    _current = value;
    _status.add(value);
  }

  @override
  Future<void> connect() {
    if (_connected || _disposed) return Future.value();
    return _connecting ??= _start().whenComplete(() => _connecting = null);
  }

  @override
  Future<void> ensureConnected() => connect();

  Future<void> _start() async {
    final token = await readToken();
    if (token == null || token.isEmpty) return;

    // Önceki bağlantı hâlâ yeniden bağlanmayı bekliyor olabilir; iki
    // bağlantı açık kalmasın.
    final old = _hub;
    _hub = null;
    if (old != null) unawaited(old.stop().catchError((_) {}));

    final hub = HubConnectionBuilder()
        .withUrl(
          '$baseUrl/hubs/chat',
          options: HttpConnectionOptions(
            accessTokenFactory: () async => await readToken() ?? '',
          ),
        )
        .withAutomaticReconnect()
        .build();

    hub.on('ReceiveMessage', (args) {
      final message = _decode(args, Message.fromJson);
      if (message != null) _messages.add(message);
    });
    hub.on('Notify', (args) {
      final notification = _decode(args, AppNotification.fromJson);
      if (notification != null) _notifications.add(notification);
    });
    hub.onreconnecting(({error}) {
      if (identical(_hub, hub)) _setStatus(ChatStatus.reconnecting);
    });
    // Yeniden bağlanan bağlantı eski gruplarda değildir.
    hub.onreconnected(({connectionId}) async {
      if (!identical(_hub, hub)) return;
      _setStatus(ChatStatus.connected);
      await _rejoin();
    });
    hub.onclose(({error}) {
      if (identical(_hub, hub)) _setStatus(ChatStatus.disconnected);
    });

    _hub = hub;
    _setStatus(ChatStatus.connecting);
    try {
      await hub.start();
      _setStatus(ChatStatus.connected);
      await _rejoin();
    } catch (e) {
      debugPrint('Sohbet bağlantısı kurulamadı: $e');
      if (identical(_hub, hub)) _hub = null;
      _setStatus(ChatStatus.disconnected);
    }
  }

  Future<void> _rejoin() async {
    final id = _activeClaimId;
    if (id == null || !_connected) return;
    try {
      await _hub!.invoke('JoinClaim', args: [id]);
    } catch (e) {
      debugPrint('Sohbete yeniden katılınamadı ($id): $e');
    }
  }

  @override
  Future<void> disconnect() async {
    _activeClaimId = null;
    final hub = _hub;
    _hub = null;
    _setStatus(ChatStatus.disconnected);
    try {
      await hub?.stop();
    } catch (_) {}
  }

  @override
  Future<void> joinClaim(int claimId) async {
    _activeClaimId = claimId;
    await connect();
    if (!_connected) return; // Bağlanınca _rejoin katılır.
    try {
      await _hub!.invoke('JoinClaim', args: [claimId]);
    } catch (e) {
      throw _map(e);
    }
  }

  @override
  void leaveClaim(int claimId) {
    if (_activeClaimId == claimId) _activeClaimId = null;
  }

  @override
  Future<void> send(int claimId, String text) async {
    await connect();
    if (!_connected) {
      throw const NetworkException(
        'Sohbete bağlanılamadı. İnternet bağlantınızı kontrol edin.',
      );
    }
    try {
      await _hub!.invoke('SendMessage', args: [claimId, text]);
    } catch (e) {
      throw _map(e);
    }
  }

  @override
  Future<void> dispose() async {
    await disconnect();
    _disposed = true;
    await _messages.close();
    await _notifications.close();
    await _status.close();
  }

  static T? _decode<T>(
    List<Object?>? args,
    T Function(Map<String, dynamic>) fromJson,
  ) {
    try {
      return fromJson(Map<String, dynamic>.from(args!.first! as Map));
    } catch (e) {
      debugPrint('Beklenmeyen hub olayı: $e');
      return null;
    }
  }

  /// Sunucudaki `HubException` mesajı "… HubException: Boş mesaj
  /// gönderilemez." biçiminde gelir; kullanıcıya yalnızca son kısım.
  static AppException _map(Object error) {
    if (error is GeneralError) {
      final text = error.message ?? '';
      final i = text.lastIndexOf('HubException: ');
      return ServerException(
        400,
        i >= 0 ? text.substring(i + 'HubException: '.length) : text,
      );
    }
    return const NetworkException(
      'Mesaj gönderilemedi. İnternet bağlantınızı kontrol edin.',
    );
  }
}
