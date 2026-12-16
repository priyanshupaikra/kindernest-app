/// Build with: flutter run --dart-define=API_URL=http://localhost:3000/api/v1
class AppConfig {
  static const apiUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: 'https://playboyschool.onrender.com/api/v1',
  );
}
