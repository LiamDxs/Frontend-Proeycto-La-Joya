import 'package:shared_preferences/shared_preferences.dart';
import 'package:get_it/get_it.dart';
import 'websocket_service.dart';

class PassengerSessionService {
  static const String _isPassengerLoggedInKey = 'is_passenger_logged_in';
  static const String _passengerTokenKey = 'access_token';
  static const String _passengerUserIdKey = 'user_id';
  static const String _passengerDataKey = 'passenger_data';

  /// Guardar sesión del pasajero
  static Future<void> savePassengerSession({
    required String userId,
    required String accessToken,
    Map<String, dynamic>? passengerData,
  }) async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setBool(_isPassengerLoggedInKey, true);
    await prefs.setString(_passengerUserIdKey, userId);
    await prefs.setString(_passengerTokenKey, accessToken);

    if (passengerData != null) {
      await prefs.setString(_passengerDataKey, passengerData.toString());
    }

    print('✅ [PassengerSession] Sesión de pasajero guardada para: $userId');
  }

  /// Verificar si hay sesión activa del pasajero
  static Future<bool> isPassengerLoggedIn() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_isPassengerLoggedInKey) ?? false;
  }

  /// Obtener datos de sesión del pasajero
  static Future<Map<String, dynamic>?> getPassengerSession() async {
    final prefs = await SharedPreferences.getInstance();

    if (!await isPassengerLoggedIn()) return null;

    final userId = prefs.getString(_passengerUserIdKey);
    final accessToken = prefs.getString(_passengerTokenKey);
    final passengerData = prefs.getString(_passengerDataKey);

    if (userId != null && accessToken != null) {
      return {
        'userId': userId,
        'accessToken': accessToken,
        'passengerData': passengerData,
      };
    }

    return null;
  }

  /// Limpiar sesión del pasajero
  static Future<void> clearPassengerSession() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.remove(_isPassengerLoggedInKey);
    await prefs.remove(_passengerUserIdKey);
    await prefs.remove(_passengerTokenKey);
    await prefs.remove(_passengerDataKey);

    print('✅ [PassengerSession] Sesión de pasajero limpiada');
  }

  /// Actualiza el token de acceso almacenado para el pasajero
  static Future<void> updatePassengerToken(String newToken) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_passengerTokenKey, newToken);
    print('✅ [PassengerSession] Token de pasajero actualizado');
  }

  /// Conectar automáticamente al WebSocket si hay sesión guardada
  static Future<bool> autoConnectIfLoggedIn() async {
    try {
      final session = await getPassengerSession();
      if (session != null) {
        final userId = session['userId'] as String;
        final accessToken = session['accessToken'] as String;

        print('🔄 [PassengerSession] Auto-conectando pasajero: $userId');

        final webSocketService = GetIt.instance<WebSocketService>();
        final connected = await webSocketService.connectPassenger(
          userId,
          accessToken,
        );

        if (connected) {
          print('✅ [PassengerSession] Pasajero auto-conectado exitosamente');
          return true;
        } else {
          print('❌ [PassengerSession] Error auto-conectando pasajero');
          return false;
        }
      }

      print(
        '🔍 [PassengerSession] No hay sesión de pasajero para auto-conectar',
      );
      return false;
    } catch (e) {
      print('❌ [PassengerSession] Error en auto-conexión: $e');
      return false;
    }
  }
}
