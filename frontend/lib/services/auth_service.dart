import '../core/network/api_client.dart';
import '../core/storage/token_storage.dart';
import '../models/user_model.dart';

class AuthService {
  final ApiClient _apiClient;
  final TokenStorage _tokenStorage;

  AuthService({ApiClient? apiClient, TokenStorage? tokenStorage})
      : _apiClient = apiClient ?? ApiClient(),
        _tokenStorage = tokenStorage ?? TokenStorage();

  Future<UserModel> login(String email, String password) async {
    final data = await _apiClient.post(
      '/auth/login',
      {'email': email.trim(), 'password': password},
      authenticated: false,
    ) as Map<String, dynamic>;

    await _tokenStorage.saveToken(data['access_token'] as String);
    return UserModel.fromJson(data['user'] as Map<String, dynamic>);
  }

  Future<UserModel?> restoreSession() async {
    final token = await _tokenStorage.readToken();
    if (token == null || token.isEmpty) return null;
    try {
      final data = await _apiClient.get('/auth/me') as Map<String, dynamic>;
      return UserModel.fromJson(data);
    } catch (_) {
      await _tokenStorage.clearToken();
      return null;
    }
  }

  Future<void> logout() => _tokenStorage.clearToken();
}
