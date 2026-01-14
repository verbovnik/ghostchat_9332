import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/websocket_service.dart';
import '../services/api_service.dart';
import '../models/user_model.dart';

class AppStateProvider with ChangeNotifier {
  final WebSocketService _wsService = WebSocketService();
  final ApiService _apiService = ApiService();

  User? _currentUser;
  WebSocketStatus _connectionStatus = WebSocketStatus.disconnected;
  String? _errorMessage;

  User? get currentUser => _currentUser;
  WebSocketStatus get connectionStatus => _connectionStatus;
  String? get errorMessage => _errorMessage;
  bool get isConnected => _connectionStatus == WebSocketStatus.connected;
  String? get nickname => _currentUser?.nickname;

  AppStateProvider() {
    _initialize();
  }

  Future<void> _initialize() async {
    // Listen to WebSocket status changes
    _wsService.statusStream.listen((status) {
      _connectionStatus = status;
      notifyListeners();
    });

    // Listen to WebSocket errors
    _wsService.errorStream.listen((error) {
      _errorMessage = error;
      notifyListeners();
    });

    // Try to restore saved nickname
    await _restoreNickname();
  }

  Future<void> _restoreNickname() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedNickname = prefs.getString('nickname');

      if (savedNickname != null && savedNickname.isNotEmpty) {
        _currentUser = User(
          nickname: savedNickname,
          joinedAt: DateTime.now(),
        );
        notifyListeners();
      }
    } catch (e) {
      print('Error restoring nickname: $e');
    }
  }

  Future<bool> setNickname(String nickname) async {
    try {
      // Validate nickname with backend
      final isValid = await _apiService.validateNickname(nickname);

      if (!isValid) {
        _errorMessage = 'Invalid nickname';
        notifyListeners();
        return false;
      }

      // Save nickname
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('nickname', nickname);

      _currentUser = User(
        nickname: nickname,
        joinedAt: DateTime.now(),
      );

      // Connect to WebSocket
      await _wsService.connect(nickname);

      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = 'Failed to set nickname: $e';
      notifyListeners();
      return false;
    }
  }

  Future<void> clearNickname() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('nickname');

      await _wsService.disconnect();

      _currentUser = null;
      _connectionStatus = WebSocketStatus.disconnected;

      notifyListeners();
    } catch (e) {
      print('Error clearing nickname: $e');
    }
  }

  Future<void> reconnect() async {
    if (_currentUser == null) return;

    try {
      await _wsService.connect(_currentUser!.nickname);
    } catch (e) {
      _errorMessage = 'Reconnection failed: $e';
      notifyListeners();
    }
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _wsService.dispose();
    super.dispose();
  }
}
