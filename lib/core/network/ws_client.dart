import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/web_socket_channel.dart';

import '../config/app_config.dart';

/// Auto-reconnecting WebSocket client with heartbeat ping, room re-subscription & event broadcast stream.
class WsClient {
  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _sub;
  Timer? _heartbeatTimer;
  Timer? _reconnectTimer;

  String? _baseUrl;
  String? _token;
  bool _manualDisconnect = false;
  bool _connected = false;
  final Set<String> _activeRooms = {};

  final StreamController<Map<String, dynamic>> _eventController =
      StreamController<Map<String, dynamic>>.broadcast();

  Stream<Map<String, dynamic>> get events => _eventController.stream;
  bool get isConnected => _connected;

  void connect({required String baseUrl, required String accessToken}) {
    _baseUrl = baseUrl;
    _token = accessToken;
    _manualDisconnect = false;
    _openSocket();
  }

  void _openSocket() {
    _cleanupSocketOnly();
    if (_baseUrl == null || _token == null || _token!.isEmpty) return;

    try {
      final uri = Uri.parse(AppConfig.toWsUrl(_baseUrl!, _token!));
      _channel = WebSocketChannel.connect(uri);
      _connected = true;

      _sub = _channel!.stream.listen(
        (raw) {
          if (raw is! String) return;
          try {
            final map = jsonDecode(raw) as Map<String, dynamic>;
            if (map['type'] == 'connected') {
              for (final tid in _activeRooms) {
                send({'type': 'room.join', 'threadId': tid});
              }
            }
            _eventController.add(map);
          } catch (_) {}
        },
        onDone: _scheduleReconnect,
        onError: (_) => _scheduleReconnect(),
      );

      _heartbeatTimer = Timer.periodic(const Duration(seconds: 25), (_) {
        send({'type': 'ping'});
      });
    } catch (_) {
      _scheduleReconnect();
    }
  }

  void _scheduleReconnect() {
    _connected = false;
    _cleanupSocketOnly();
    if (_manualDisconnect) return;
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(const Duration(seconds: 3), _openSocket);
  }

  void joinRoom(String threadId) {
    _activeRooms.add(threadId);
    send({'type': 'room.join', 'threadId': threadId});
  }

  void leaveRoom(String threadId) {
    _activeRooms.remove(threadId);
    send({'type': 'room.leave', 'threadId': threadId});
  }

  void send(Map<String, dynamic> payload) {
    try {
      _channel?.sink.add(jsonEncode(payload));
    } catch (_) {}
  }

  void _cleanupSocketOnly() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    _sub?.cancel();
    _sub = null;
    try {
      _channel?.sink.close();
    } catch (_) {}
    _channel = null;
  }

  void disconnect() {
    _manualDisconnect = true;
    _connected = false;
    _activeRooms.clear();
    _reconnectTimer?.cancel();
    _cleanupSocketOnly();
  }

  void dispose() {
    disconnect();
    _eventController.close();
  }
}
