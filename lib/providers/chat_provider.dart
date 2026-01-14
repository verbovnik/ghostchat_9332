import 'dart:async';
import 'package:flutter/foundation.dart';
import '../services/websocket_service.dart';
import '../services/api_service.dart';
import '../models/message_model.dart';
import '../models/chat_room_model.dart';

class ChatProvider with ChangeNotifier {
  final WebSocketService _wsService = WebSocketService();
  final ApiService _apiService = ApiService();

  List<ChatRoom> _availableRooms = [];
  ChatRoom? _currentRoom;
  List<Message> _messages = [];
  Set<String> _typingUsers = {};
  bool _isLoading = false;
  String? _errorMessage;

  StreamSubscription? _messageSubscription;
  StreamSubscription? _roomUpdateSubscription;
  StreamSubscription? _typingSubscription;

  List<ChatRoom> get availableRooms => _availableRooms;
  ChatRoom? get currentRoom => _currentRoom;
  List<Message> get messages => _messages;
  Set<String> get typingUsers => _typingUsers;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get isInRoom => _currentRoom != null;

  ChatProvider() {
    _initialize();
  }

  void _initialize() {
    // Listen to incoming messages
    _messageSubscription = _wsService.messageStream.listen((message) {
      if (_currentRoom != null && message.roomId == _currentRoom!.id) {
        _messages.add(message);
        notifyListeners();
      }
    });

    // Listen to room updates
    _roomUpdateSubscription = _wsService.roomUpdateStream.listen((room) {
      // Update current room if it matches
      if (_currentRoom?.id == room.id) {
        _currentRoom = room;
      }

      // Update in available rooms list
      final index = _availableRooms.indexWhere((r) => r.id == room.id);
      if (index != -1) {
        _availableRooms[index] = room;
      } else {
        _availableRooms.add(room);
      }

      notifyListeners();
    });

    // Listen to typing indicators
    _typingSubscription = _wsService.typingStream.listen((data) {
      final nickname = data['nickname'] as String;
      final isTyping = data['isTyping'] as bool;

      if (isTyping) {
        _typingUsers.add(nickname);
      } else {
        _typingUsers.remove(nickname);
      }

      notifyListeners();
    });
  }

  /// Load available rooms from API
  Future<void> loadRooms() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _availableRooms = await _apiService.getRooms();
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _errorMessage = 'Failed to load rooms: $e';
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Search rooms by name
  Future<void> searchRooms(String query) async {
    if (query.isEmpty) {
      await loadRooms();
      return;
    }

    _isLoading = true;
    notifyListeners();

    try {
      _availableRooms = await _apiService.searchRooms(query);
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _errorMessage = 'Search failed: $e';
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Create a new room
  Future<ChatRoom?> createRoom({
    required String name,
    required int maxCapacity,
    required int timeoutSeconds,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final room = await _apiService.createRoom(
        name: name,
        maxCapacity: maxCapacity,
        timeoutSeconds: timeoutSeconds,
      );

      // Request updated room list
      _wsService.requestRoomList();

      _isLoading = false;
      notifyListeners();

      return room;
    } catch (e) {
      _errorMessage = 'Failed to create room: $e';
      _isLoading = false;
      notifyListeners();
      return null;
    }
  }

  /// Join a room
  Future<bool> joinRoom(String roomId) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      // Check if room is joinable
      final canJoin = await _apiService.canJoinRoom(roomId);
      if (!canJoin) {
        _errorMessage = 'Room is full or no longer available';
        _isLoading = false;
        notifyListeners();
        return false;
      }

      // Get room details
      final room = await _apiService.getRoom(roomId);
      if (room == null) {
        _errorMessage = 'Room not found';
        _isLoading = false;
        notifyListeners();
        return false;
      }

      // Join via WebSocket
      _wsService.joinRoom(roomId);

      _currentRoom = room;
      _messages.clear();
      _typingUsers.clear();

      _isLoading = false;
      notifyListeners();

      return true;
    } catch (e) {
      _errorMessage = 'Failed to join room: $e';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Leave current room
  void leaveRoom() {
    if (_currentRoom == null) return;

    _wsService.leaveRoom();

    _currentRoom = null;
    _messages.clear();
    _typingUsers.clear();

    notifyListeners();
  }

  /// Send a message
  void sendMessage(String content) {
    if (_currentRoom == null || content.trim().isEmpty) return;

    _wsService.sendChatMessage(content.trim());
  }

  /// Send typing indicator
  void setTyping(bool isTyping) {
    if (_currentRoom == null) return;

    _wsService.sendTypingIndicator(isTyping);
  }

  /// Clear error message
  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  /// Get room by ID
  ChatRoom? getRoomById(String roomId) {
    try {
      return _availableRooms.firstWhere((room) => room.id == roomId);
    } catch (e) {
      return null;
    }
  }

  @override
  void dispose() {
    _messageSubscription?.cancel();
    _roomUpdateSubscription?.cancel();
    _typingSubscription?.cancel();
    super.dispose();
  }
}
