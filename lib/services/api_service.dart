import 'dart:convert';
import 'package:dio/dio.dart';
import '../models/chat_room_model.dart';
import 'config.dart';

class ApiService {
  static final ApiService _instance = ApiService._internal();
  factory ApiService() => _instance;
  ApiService._internal() {
    _dio = Dio(BaseOptions(
      baseUrl: AppConfig.apiBaseUrl,
      connectTimeout: AppConfig.connectionTimeout,
      receiveTimeout: AppConfig.connectionTimeout,
      headers: {
        'Content-Type': 'application/json',
      },
    ));

    // Add interceptors for logging and error handling
    _dio.interceptors.add(LogInterceptor(
      requestBody: true,
      responseBody: true,
      error: true,
    ));
  }

  late final Dio _dio;

  /// Get all active chat rooms
  Future<List<ChatRoom>> getRooms() async {
    try {
      final response = await _dio.get('/rooms');

      if (response.statusCode == 200) {
        final List<dynamic> roomsJson = response.data['rooms'] as List<dynamic>;
        return roomsJson
            .map((json) => ChatRoom.fromJson(json as Map<String, dynamic>))
            .toList();
      } else {
        throw ApiException('Failed to load rooms: ${response.statusCode}');
      }
    } on DioException catch (e) {
      throw _handleDioError(e);
    }
  }

  /// Get a specific room by ID
  Future<ChatRoom?> getRoom(String roomId) async {
    try {
      final response = await _dio.get('/rooms/$roomId');

      if (response.statusCode == 200) {
        return ChatRoom.fromJson(response.data['room'] as Map<String, dynamic>);
      } else if (response.statusCode == 404) {
        return null;
      } else {
        throw ApiException('Failed to load room: ${response.statusCode}');
      }
    } on DioException catch (e) {
      throw _handleDioError(e);
    }
  }

  /// Create a new chat room
  Future<ChatRoom> createRoom({
    required String name,
    required int maxCapacity,
    required int timeoutSeconds,
  }) async {
    try {
      final response = await _dio.post('/rooms', data: {
        'name': name,
        'maxCapacity': maxCapacity,
        'timeoutSeconds': timeoutSeconds,
      });

      if (response.statusCode == 201 || response.statusCode == 200) {
        return ChatRoom.fromJson(response.data['room'] as Map<String, dynamic>);
      } else {
        throw ApiException('Failed to create room: ${response.statusCode}');
      }
    } on DioException catch (e) {
      throw _handleDioError(e);
    }
  }

  /// Join a room (verify if room exists and has space)
  Future<bool> canJoinRoom(String roomId) async {
    try {
      final room = await getRoom(roomId);
      if (room == null) return false;
      return !room.isFull && room.isActive;
    } catch (e) {
      return false;
    }
  }

  /// Check if nickname is available/valid
  Future<bool> validateNickname(String nickname) async {
    try {
      final response = await _dio.post('/validate-nickname', data: {
        'nickname': nickname,
      });

      return response.statusCode == 200 &&
          (response.data['valid'] as bool? ?? false);
    } on DioException catch (e) {
      // If endpoint doesn't exist, do client-side validation
      if (e.response?.statusCode == 404) {
        return _validateNicknameLocal(nickname);
      }
      throw _handleDioError(e);
    }
  }

  /// Local nickname validation as fallback
  bool _validateNicknameLocal(String nickname) {
    if (nickname.isEmpty || nickname.length > 20) return false;
    final validPattern = RegExp(r'^[a-zA-Z0-9]+$');
    return validPattern.hasMatch(nickname);
  }

  /// Search rooms by name
  Future<List<ChatRoom>> searchRooms(String query) async {
    try {
      final response = await _dio.get('/rooms/search', queryParameters: {
        'query': query,
      });

      if (response.statusCode == 200) {
        final List<dynamic> roomsJson = response.data['rooms'] as List<dynamic>;
        return roomsJson
            .map((json) => ChatRoom.fromJson(json as Map<String, dynamic>))
            .toList();
      } else {
        throw ApiException('Failed to search rooms: ${response.statusCode}');
      }
    } on DioException catch (e) {
      // If search endpoint doesn't exist, fallback to client-side filtering
      if (e.response?.statusCode == 404) {
        final rooms = await getRooms();
        return rooms
            .where((room) =>
                room.name.toLowerCase().contains(query.toLowerCase()))
            .toList();
      }
      throw _handleDioError(e);
    }
  }

  /// Health check endpoint
  Future<bool> checkHealth() async {
    try {
      final response = await _dio.get('/health');
      return response.statusCode == 200;
    } on DioException catch (_) {
      return false;
    }
  }

  /// Handle Dio errors and convert to ApiException
  ApiException _handleDioError(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return ApiException('Connection timeout');

      case DioExceptionType.badResponse:
        final statusCode = e.response?.statusCode;
        final message = e.response?.data?['message'] ?? 'Request failed';
        return ApiException('$message (Status: $statusCode)');

      case DioExceptionType.cancel:
        return ApiException('Request cancelled');

      case DioExceptionType.connectionError:
        return ApiException('No internet connection');

      default:
        return ApiException('Network error: ${e.message}');
    }
  }
}

/// Custom exception for API errors
class ApiException implements Exception {
  final String message;

  ApiException(this.message);

  @override
  String toString() => message;
}
