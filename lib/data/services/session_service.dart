import 'package:shared_preferences/shared_preferences.dart';
import 'token_validator.dart';

class SessionService {
  static const String _isDriverLoggedInKey = 'is_driver_logged_in';
  static const String _driverDataKey = 'driver_data';
  static const String _conductorIdKey = 'conductor_id';
  static const String _driverTokenKey = 'driver_access_token';
  static const String _userTypeKey = 'user_type'; // 'driver' o 'passenger'

  /// Guardar sesión del conductor
  static Future<void> saveDriverSession({
    required String conductorId,
    required String accessToken,
    required Map<String, dynamic> driverData,
  }) async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setBool(_isDriverLoggedInKey, true);
    await prefs.setString(_conductorIdKey, conductorId);
    await prefs.setString(_driverTokenKey, accessToken);
    await prefs.setString(_userTypeKey, 'driver');

    // Guardar datos del conductor como JSON string
    await prefs.setString(
      _driverDataKey,
      '{"id": "$conductorId", "dni": "${driverData['dni'] ?? ''}", "nombre": "${driverData['nombre'] ?? ''}", "apellido": "${driverData['apellido'] ?? ''}"}',
    );

    print('✅ [SessionService] Sesión de conductor guardada');
  }

  /// Verificar si hay sesión activa del conductor
  static Future<bool> isDriverLoggedIn() async {
    final prefs = await SharedPreferences.getInstance();
    final isLoggedIn = prefs.getBool(_isDriverLoggedInKey) ?? false;

    // Si está marcado como logueado, verificar que el token sea válido
    if (isLoggedIn) {
      final tokenValid = await TokenValidator.validateDriverToken();
      if (!tokenValid) {
        print(
          '❌ [SessionService] Token de conductor expirado, limpiando sesión',
        );
        await clearDriverSession();
        return false;
      }
    }

    return isLoggedIn;
  }

  /// Obtener datos de sesión del conductor
  static Future<Map<String, dynamic>?> getDriverSession() async {
    final prefs = await SharedPreferences.getInstance();

    if (!await isDriverLoggedIn()) return null;

    final conductorId = prefs.getString(_conductorIdKey);
    final accessToken = prefs.getString(_driverTokenKey);
    final driverData = prefs.getString(_driverDataKey);

    if (conductorId != null && accessToken != null) {
      // Validar token antes de devolver la sesión
      if (TokenValidator.isTokenExpired(accessToken)) {
        print(
          '❌ [SessionService] Token de conductor expirado al obtener sesión',
        );
        await clearDriverSession();
        return null;
      }

      return {
        'conductorId': conductorId,
        'accessToken': accessToken,
        'driverData': driverData,
      };
    }

    return null;
  }

  /// Limpiar sesión del conductor
  static Future<void> clearDriverSession() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.remove(_isDriverLoggedInKey);
    await prefs.remove(_conductorIdKey);
    await prefs.remove(_driverTokenKey);
    await prefs.remove(_driverDataKey);
    await prefs.remove(_userTypeKey);

    print('✅ [SessionService] Sesión de conductor limpiada');
  }

  /// Establecer tipo de usuario actual
  static Future<void> setUserType(String userType) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_userTypeKey, userType);
  }

  /// Obtener tipo de usuario actual
  static Future<String?> getUserType() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_userTypeKey);
  }

  /// Limpiar completamente todas las sesiones
  static Future<void> clearAllSessions() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    print('✅ [SessionService] Todas las sesiones limpiadas');
  }

  /// Limpiar tokens expirados automáticamente
  static Future<void> cleanExpiredTokens() async {
    try {
      await TokenValidator.clearExpiredTokens();
      print('✅ [SessionService] Tokens expirados limpiados');
    } catch (e) {
      print('❌ [SessionService] Error limpiando tokens expirados: $e');
    }
  }
}
