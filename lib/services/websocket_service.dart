import 'dart:async';
import 'dart:convert';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:web_socket_channel/status.dart' as status;
import '../models/message_model.dart';
import '../models/chat_room_model.dart';
import 'config.dart';

enum WebSocketStatus {
  disconnected,
  connecting,
  connected,
  reconnecting,
  error,
}

class WebSocketService {
  static final WebSocketService _instance = WebSocketService._internal();
  factory WebSocketService() => _instance;
  WebSocketService._internal();

  WebSocketChannel? _channel;
  Timer? _heartbeatTimer;
  Timer? _reconnectTimer;
  int _reconnectAttempts = 0;
  String? _currentNickname;
  String? _currentRoomId;

  // Status stream
  final _statusController = StreamController<WebSocketStatus>.broadcast();
  Stream<WebSocketStatus> get statusStream => _statusController.stream;
  WebSocketStatus _currentStatus = WebSocketStatus.disconnected;
  WebSocketStatus get currentStatus => _currentStatus;

  // Message stream
  final _messageController = StreamController<Message>.broadcast();
  Stream<Message> get messageStream => _messageController.stream;

  // Room updates stream
  final _roomUpdateController = StreamController<ChatRoom>.broadcast();
  Stream<ChatRoom> get roomUpdateStream => _roomUpdateController.stream;

  // Typing indicators stream
  final _typingController = StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get typingStream => _typingController.stream;

  // Error stream
  final _errorController = StreamController<String>.broadcast();
  Stream<String> get errorStream => _errorController.stream;

  bool get isConnected => _currentStatus == WebSocketStatus.connected;

  /// Connect to WebSocket server
  Future<void> connect(String nickname) async {
    if (_currentStatus == WebSocketStatus.connected ||
        _currentStatus == WebSocketStatus.connecting) {
      return;
    }

    _currentNickname = nickname;
    _updateStatus(WebSocketStatus.connecting);

    try {
      final uri = Uri.parse('${AppConfig.websocketUrl}?nickname=$nickname');
      _channel = WebSocketChannel.connect(uri);

      await _channel!.ready.timeout(
        AppConfig.connectionTimeout,
        onTimeout: () {
          throw TimeoutException('Connection timeout');
        },
      );

      _updateStatus(WebSocketStatus.connected);
      _reconnectAttempts = 0;

      // Listen to incoming messages
      _channel!.stream.listen(
        _handleMessage,
        onError: _handleError,
        onDone: _handleDisconnect,
        cancelOnError: false,
      );

      // Start heartbeat
      _startHeartbeat();
    } catch (e) {
      _updateStatus(WebSocketStatus.error);
      _errorController.add('Connection failed: $e');
      _scheduleReconnect();
    }
  }

  /// Disconnect from WebSocket server
  Future<void> disconnect() async {
    _stopHeartbeat();
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _reconnectAttempts = 0;

    if (_channel != null) {
      await _channel!.sink.close(status.normalClosure);
      _channel = null;
    }

    _updateStatus(WebSocketStatus.disconnected);
  }

  /// Join a chat room
  void joinRoom(String roomId) {
    if (!isConnected) {
      _errorController.add('Not connected to server');
      return;
    }

    _currentRoomId = roomId;
    _sendMessage({
      'type': 'join_room',
      'roomId': roomId,
      'nickname': _currentNickname,
      'timestamp': DateTime.now().toIso8601String(),
    });
  }

  /// Leave current room
  void leaveRoom() {
    if (!isConnected || _currentRoomId == null) return;

    _sendMessage({
      'type': 'leave_room',
      'roomId': _currentRoomId,
      'nickname': _currentNickname,
      'timestamp': DateTime.now().toIso8601String(),
    });

    _currentRoomId = null;
  }

  /// Send a chat message
  void sendChatMessage(String content) {
    if (!isConnected || _currentRoomId == null) {
      _errorController.add('Not in a room');
      return;
    }

    _sendMessage({
      'type': 'chat_message',
      'roomId': _currentRoomId,
      'nickname': _currentNickname,
      'content': content,
      'timestamp': DateTime.now().toIso8601String(),
    });
  }

  /// Send typing indicator
  void sendTypingIndicator(bool isTyping) {
    if (!isConnected || _currentRoomId == null) return;

    _sendMessage({
      'type': 'typing',
      'roomId': _currentRoomId,
      'nickname': _currentNickname,
      'isTyping': isTyping,
      'timestamp': DateTime.now().toIso8601String(),
    });
  }

  /// Create a new room
  void createRoom(String roomName, int maxCapacity, int timeoutSeconds) {
    if (!isConnected) {
      _errorController.add('Not connected to server');
      return;
    }

    _sendMessage({
      'type': 'create_room',
      'roomName': roomName,
      'maxCapacity': maxCapacity,
      'timeoutSeconds': timeoutSeconds,
      'nickname': _currentNickname,
      'timestamp': DateTime.now().toIso8601String(),
    });
  }

  /// Request list of active rooms
  void requestRoomList() {
    if (!isConnected) return;

    _sendMessage({
      'type': 'get_rooms',
      'timestamp': DateTime.now().toIso8601String(),
    });
  }

  /// Handle incoming WebSocket messages
  void _handleMessage(dynamic data) {
    try {
      final message = jsonDecode(data as String) as Map<String, dynamic>;
      final type = message['type'] as String?;

      switch (type) {
        case 'chat_message':
          final chatMessage = Message.fromJson(message);
          _messageController.add(chatMessage);
          break;

        case 'system_message':
          final systemMessage = Message.fromJson({
            ...message,
            'isSystem': true,
          });
          _messageController.add(systemMessage);
          break;

        case 'room_update':
          final room = ChatRoom.fromJson(message['room'] as Map<String, dynamic>);
          _roomUpdateController.add(room);
          break;

        case 'typing':
          _typingController.add({
            'nickname': message['nickname'],
            'isTyping': message['isTyping'],
          });
          break;

        case 'room_created':
          final room = ChatRoom.fromJson(message['room'] as Map<String, dynamic>);
          _roomUpdateController.add(room);
          // Auto-join the created room
          if (message['shouldJoin'] == true) {
            joinRoom(room.id);
          }
          break;

        case 'error':
          _errorController.add(message['message'] as String? ?? 'Unknown error');
          break;

        case 'pong':
          // Heartbeat response received
          break;

        default:
          print('Unknown message type: $type');
      }
    } catch (e) {
      print('Error parsing message: $e');
      _errorController.add('Failed to parse message');
    }
  }

  /// Handle WebSocket errors
  void _handleError(dynamic error) {
    print('WebSocket error: $error');
    _updateStatus(WebSocketStatus.error);
    _errorController.add('Connection error: $error');
    _scheduleReconnect();
  }

  /// Handle WebSocket disconnection
  void _handleDisconnect() {
    print('WebSocket disconnected');
    _stopHeartbeat();
    _updateStatus(WebSocketStatus.disconnected);
    _scheduleReconnect();
  }

  /// Send a message through WebSocket
  void _sendMessage(Map<String, dynamic> message) {
    if (_channel == null) return;

    try {
      final jsonMessage = jsonEncode(message);
      _channel!.sink.add(jsonMessage);
    } catch (e) {
      print('Error sending message: $e');
      _errorController.add('Failed to send message');
    }
  }

  /// Start heartbeat timer
  void _startHeartbeat() {
    _stopHeartbeat();
    _heartbeatTimer = Timer.periodic(AppConfig.heartbeatInterval, (timer) {
      if (isConnected) {
        _sendMessage({
          'type': 'ping',
          'timestamp': DateTime.now().toIso8601String(),
        });
      }
    });
  }

  /// Stop heartbeat timer
  void _stopHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
  }

  /// Schedule reconnection attempt
  void _scheduleReconnect() {
    if (_reconnectAttempts >= AppConfig.maxReconnectAttempts) {
      _updateStatus(WebSocketStatus.error);
      _errorController.add('Max reconnection attempts reached');
      return;
    }

    if (_currentNickname == null) return;

    _reconnectAttempts++;
    _updateStatus(WebSocketStatus.reconnecting);

    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(AppConfig.reconnectDelay, () {
      print('Reconnecting... (attempt $_reconnectAttempts)');
      connect(_currentNickname!);
    });
  }

  /// Update connection status
  void _updateStatus(WebSocketStatus status) {
    _currentStatus = status;
    _statusController.add(status);
  }

  /// Dispose all resources
  void dispose() {
    disconnect();
    _statusController.close();
    _messageController.close();
    _roomUpdateController.close();
    _typingController.close();
    _errorController.close();
  }
}
