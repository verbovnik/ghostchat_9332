/// Application configuration constants
class AppConfig {
  // Backend WebSocket URL
  static const String websocketUrl = 'wss://ghostchat6121back.builtwithrocket.new/ws';

  // Backend HTTP API URL
  static const String apiBaseUrl = 'https://ghostchat6121back.builtwithrocket.new/api';

  // Connection settings
  static const Duration connectionTimeout = Duration(seconds: 10);
  static const Duration reconnectDelay = Duration(seconds: 3);
  static const int maxReconnectAttempts = 5;

  // WebSocket heartbeat
  static const Duration heartbeatInterval = Duration(seconds: 30);

  // Room settings
  static const int maxRoomCapacity = 50;
  static const int defaultRoomTimeout = 3600; // 1 hour in seconds

  // Message settings
  static const int maxMessageLength = 500;
}
