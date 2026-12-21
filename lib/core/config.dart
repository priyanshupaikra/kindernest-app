/// Build with: flutter run --dart-define=API_URL=http://localhost:3000/api/v1
class AppConfig {
  static const apiUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: 'https://playboyschool.onrender.com/api/v1',
  );

  /// Public web portal. PayU sends the browser back to `$webUrl/pay/payu-return`.
  static const webUrl = String.fromEnvironment(
    'WEB_URL',
    defaultValue: 'https://playboyschool.vercel.app',
  );

  /// Persistent TCP gateway port for native mobile/desktop clients (0 disables direct TCP).
  static const tcpPort = int.fromEnvironment('TCP_PORT', defaultValue: 3100);

  /// Use TLS 1.3 SecureSocket for the persistent TCP gateway.
  static const tcpTls = bool.fromEnvironment('TCP_TLS', defaultValue: false);
}
