class ApiConfig {
  /// Override at build/run time with:
  /// --dart-define=API_BASE_URL=https://your-backend.onrender.com/api/v1
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:8000/api/v1',
  );
}
