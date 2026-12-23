import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../constants/app_constants.dart';

class ActionCableClient {
  WebSocketChannel? _channel;
  StreamSubscription? _channelSubscription;
  final StreamController<Map<String, dynamic>> _chatStreamController = StreamController.broadcast();
  final StreamController<Map<String, dynamic>> _signalingStreamController = StreamController.broadcast();

  Stream<Map<String, dynamic>> get chatStream => _chatStreamController.stream;
  Stream<Map<String, dynamic>> get signalingStream => _signalingStreamController.stream;

  bool _isConnected = false;
  bool get isConnected => _isConnected;

  String? _userId;
  final Set<String> _pendingSubscriptions = {};
  Timer? _heartbeatTimer;

  Future<void> connect(String userId) async {
    if (_isConnected && _userId == userId) return;

    if (_isConnected && _userId != userId) {
      disconnect();
    }

    _userId = userId;
    final uri = Uri.parse('${AppConstants.actionCableWsUrl}?user_id=$userId');
    debugPrint('[ActionCableClient] Connecting to $uri');

    try {
      _channel = WebSocketChannel.connect(uri);
      _isConnected = true;

      _channelSubscription = _channel!.stream.listen(
        (data) {
          _handleIncomingMessage(data.toString());
        },
        onDone: () {
          debugPrint('[ActionCableClient] WebSocket connection closed.');
          _isConnected = false;
          _heartbeatTimer?.cancel();
        },
        onError: (err) {
          debugPrint('[ActionCableClient] WebSocket error: $err');
          _isConnected = false;
          _heartbeatTimer?.cancel();
        },
      );

      // Subscribe to ChatChannel
      subscribe('ChatChannel');

      // Periodically send heartbeat to keep Redis presence fresh
      _heartbeatTimer?.cancel();
      _heartbeatTimer = Timer.periodic(const Duration(seconds: 25), (_) {
        if (_isConnected) {
          sendHeartbeat();
        }
      });
    } catch (e) {
      debugPrint('[ActionCableClient] Connect exception: $e');
      _isConnected = false;
    }
  }

  void subscribe(String channelName, [Map<String, dynamic>? params]) {
    final identifier = jsonEncode({'channel': channelName, ...?params});
    _pendingSubscriptions.add(identifier);

    final command = jsonEncode({
      'command': 'subscribe',
      'identifier': identifier,
    });

    try {
      _channel?.sink.add(command);
      debugPrint('[ActionCableClient] Subscribed to $channelName');
    } catch (e) {
      debugPrint('[ActionCableClient] Subscription send error: $e');
    }
  }

  void subscribeToSignaling(String roomId) {
    subscribe('SignalingChannel', {'room_id': roomId});
  }

  void unsubscribeFromSignaling(String roomId) {
    final identifier = jsonEncode({'channel': 'SignalingChannel', 'room_id': roomId});
    _pendingSubscriptions.remove(identifier);
    final command = jsonEncode({
      'command': 'unsubscribe',
      'identifier': identifier,
    });
    try {
      _channel?.sink.add(command);
    } catch (_) {}
  }

  void sendCallSignal({
    required String signalType,
    required String roomId,
    required bool isVideo,
    String? targetUserId,
    String? groupId,
  }) {
    _sendChatAction({
      'action': 'call_signal',
      'signal_type': signalType,
      'room_id': roomId,
      'is_video': isVideo,
      if (targetUserId != null) 'target_user_id': targetUserId,
      if (groupId != null) 'group_id': groupId,
    });
  }

  void sendHeartbeat() {
    if (!_isConnected) return;
    _sendChatAction({'action': 'heartbeat'});
  }

  void sendGoOffline() {
    if (!_isConnected) return;
    _sendChatAction({'action': 'go_offline'});
  }

  void sendPayload({
    String? recipientId,
    String? groupId,
    required String encryptedPayload,
    required String deliveryToken,
  }) {
    _sendChatAction({
      'action': 'send_payload',
      if (recipientId != null) 'recipient_id': recipientId,
      if (groupId != null) 'group_id': groupId,
      'encrypted_payload': encryptedPayload,
      'ephemeral_delivery_token': deliveryToken,
    });
    debugPrint('[ActionCableClient] Sent payload to ${groupId ?? recipientId}');
  }

  void acknowledgeReceipt(String deliveryToken) {
    _sendChatAction({
      'action': 'acknowledge',
      'delivery_token': deliveryToken,
    });
    debugPrint('[ActionCableClient] Sent ACK for token $deliveryToken');
  }

  void _sendChatAction(Map<String, dynamic> messageData) {
    final identifier = jsonEncode({'channel': 'ChatChannel'});
    final command = jsonEncode({
      'command': 'message',
      'identifier': identifier,
      'data': jsonEncode(messageData),
    });

    try {
      _channel?.sink.add(command);
    } catch (e) {
      debugPrint('[ActionCableClient] Error sending ChatChannel action: $e');
    }
  }

  void sendSignalingEvent({
    required String roomId,
    required String action,
    required Map<String, dynamic> data,
  }) {
    final identifier = jsonEncode({'channel': 'SignalingChannel', 'room_id': roomId});
    final messageData = {
      'action': action,
      ...data,
    };

    final command = jsonEncode({
      'command': 'message',
      'identifier': identifier,
      'data': jsonEncode(messageData),
    });

    try {
      _channel?.sink.add(command);
    } catch (_) {}
  }

  void _handleIncomingMessage(String rawData) {
    try {
      final msg = jsonDecode(rawData) as Map<String, dynamic>;

      if (msg['type'] == 'welcome') {
        // Resubscribe to all pending subscriptions on welcome
        for (final sub in _pendingSubscriptions) {
          _channel?.sink.add(jsonEncode({'command': 'subscribe', 'identifier': sub}));
        }
        return;
      }

      if (msg['type'] == 'ping') return;

      if (msg.containsKey('message') && msg['message'] != null) {
        final payload = msg['message'] as Map<String, dynamic>;
        final identifier = msg['identifier'] as String? ?? '';

        if (identifier.contains('ChatChannel')) {
          _chatStreamController.add(payload);
        } else if (identifier.contains('SignalingChannel')) {
          _signalingStreamController.add(payload);
        }
      }
    } catch (e) {
      debugPrint('[ActionCableClient] Error parsing incoming WS message: $e');
    }
  }

  void disconnect() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    if (_isConnected) {
      sendGoOffline();
    }
    _channelSubscription?.cancel();
    _channelSubscription = null;
    try {
      _channel?.sink.close();
    } catch (_) {}
    _channel = null;
    _isConnected = false;
    _userId = null;
    _pendingSubscriptions.clear();
  }

  void dispose() {
    disconnect();
    _chatStreamController.close();
    _signalingStreamController.close();
  }
}
