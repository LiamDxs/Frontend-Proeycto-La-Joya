import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_model.dart';

/// servicio de almacenamiento local para datos de autenticación
class AuthLocalDataSource {
  static const String _userKey = 'current_user';
  static const String _accessTokenKey = 'access_token';
  static const String _refreshTokenKey = 'refresh_token';
  static const String _tempTokenKey = 'temp_token';
  static const String _phoneKey = 'phone_number';
  static const String _tokenTimestampKey = 'token_timestamp';
  static const String _userSessionKey = 'user_session_active';

  //Guardar datos del usuario actual
  Future<void> saveUser(UserModel user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_userKey, json.encode(user.toJson()));
  }

  //Obtener datos del usuario actual
  Future<UserModel?> getUser() async {
    final prefs = await SharedPreferences.getInstance();
    final userString = prefs.getString(_userKey);

    if (userString != null) {
      final userJson = json.decode(userString);
      return UserModel.fromJson(userJson);
    }

    return null;
  }

  //Guardar tokens de acceso y actualización
  Future<void> saveTokens(String accessToken, String refreshToken) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_accessTokenKey, accessToken);
    await prefs.setString(_refreshTokenKey, refreshToken);
  }

  //Obtener tokens de acceso
  Future<String?> getAccessToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_accessTokenKey);
  }

  // Obtener token de actualización
  Future<String?> getRefreshToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_refreshTokenKey);
  }

  //Guardar token temporal
  Future<void> saveTempToken(String tempToken) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tempTokenKey, tempToken);
  }

  //Obtener token temporal
  Future<String?> getTempToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_tempTokenKey);
  }

  //Guardar número de teléfono
  Future<void> savePhoneNumber(String phone) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_phoneKey, phone);
  }

  //Obtener número de teléfono
  Future<String?> getPhoneNumber() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_phoneKey);
  }

  //Guardar tokens con timestamp para control de expiración
  Future<void> saveTokensWithTimestamp(
    String accessToken,
    String refreshToken,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_accessTokenKey, accessToken);
    await prefs.setString(_refreshTokenKey, refreshToken);
    await prefs.setInt(
      _tokenTimestampKey,
      DateTime.now().millisecondsSinceEpoch,
    );
    await prefs.setBool(_userSessionKey, true);
  }

  //Verificar si los tokens son válidos (no expirados)
  Future<bool> areTokensValid({int maxAgeHours = 24}) async {
    final prefs = await SharedPreferences.getInstance();

    final accessToken = prefs.getString(_accessTokenKey);
    final timestamp = prefs.getInt(_tokenTimestampKey);
    final sessionActive = prefs.getBool(_userSessionKey) ?? false;

    if (accessToken == null || timestamp == null || !sessionActive) {
      return false;
    }

    final now = DateTime.now().millisecondsSinceEpoch;
    final ageHours = (now - timestamp) / (1000 * 60 * 60);

    return ageHours <= maxAgeHours;
  }

  //Marcar sesión como activa
  Future<void> markSessionActive() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_userSessionKey, true);
    await prefs.setInt(
      _tokenTimestampKey,
      DateTime.now().millisecondsSinceEpoch,
    );
  }

  //Verificar si hay una sesión activa
  Future<bool> hasActiveSession() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_userSessionKey) ?? false;
  }

  //Guardar usuario completo con sesión activa
  Future<void> saveUserWithSession(UserModel user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_userKey, json.encode(user.toJson()));
    await prefs.setBool(_userSessionKey, true);
    await prefs.setInt(
      _tokenTimestampKey,
      DateTime.now().millisecondsSinceEpoch,
    );
  }

  //Actualizar solo la foto de perfil del usuario guardado
  Future<void> updateUserProfilePhoto(String profilePhotoUrl) async {
    final prefs = await SharedPreferences.getInstance();
    final userString = prefs.getString(_userKey);

    if (userString != null) {
      final userJson = json.decode(userString);
      final userModel = UserModel.fromJson(userJson);

      // Crear nuevo usuario con foto actualizada
      final updatedUser = UserModel(
        id: userModel.id,
        telefono: userModel.telefono,
        nombreCompleto: userModel.nombreCompleto,
        email: userModel.email,
        fotoPerfil: profilePhotoUrl,
        createdAt: userModel.createdAt,
        updatedAt: DateTime.now(),
      );

      // Guardar usuario actualizado
      await prefs.setString(_userKey, json.encode(updatedUser.toJson()));
      print(
        '✅ [LOCAL_DATASOURCE] Foto de perfil actualizada localmente: $profilePhotoUrl',
      );
    }
  }

  //Actualizar datos del perfil del usuario (nombre y email)
  Future<void> updateUserProfile({
    required String nombreCompleto,
    String? email,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final userString = prefs.getString(_userKey);

    if (userString != null) {
      final userJson = json.decode(userString);
      final userModel = UserModel.fromJson(userJson);

      // Crear nuevo usuario con datos actualizados
      final updatedUser = UserModel(
        id: userModel.id,
        telefono: userModel.telefono,
        nombreCompleto: nombreCompleto,
        email: email ?? userModel.email,
        fotoPerfil: userModel.fotoPerfil,
        createdAt: userModel.createdAt,
        updatedAt: DateTime.now(),
      );

      // Guardar usuario actualizado
      await prefs.setString(_userKey, json.encode(updatedUser.toJson()));
      print(
        '✅ [LOCAL_DATASOURCE] Perfil actualizado localmente: $nombreCompleto',
      );
    }
  }

  //Limpiar todos los datos de autenticación
  Future<void> clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_userKey);
    await prefs.remove(_accessTokenKey);
    await prefs.remove(_refreshTokenKey);
    await prefs.remove(_tempTokenKey);
    await prefs.remove(_phoneKey);
    await prefs.remove(_tokenTimestampKey);
    await prefs.remove(_userSessionKey);
  }
}
