import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class TokenValidator {
  /// Validar si un token JWT ha expirado
  static bool isTokenExpired(String token) {
    try {
      // Dividir el token en sus partes
      final parts = token.split('.');
      if (parts.length != 3) {
        print('❌ [TokenValidator] Token JWT inválido: formato incorrecto');
        return true;
      }

      // Decodificar el payload
      final payload = parts[1];
      final normalized = base64Url.normalize(payload);
      final decoded = utf8.decode(base64Url.decode(normalized));
      final Map<String, dynamic> data = json.decode(decoded);

      // Verificar fecha de expiración
      final exp = data['exp'] as int?;
      if (exp == null) {
        print('❌ [TokenValidator] Token sin fecha de expiración');
        return true;
      }

      final expirationDate = DateTime.fromMillisecondsSinceEpoch(exp * 1000);
      final now = DateTime.now();
      final isExpired = now.isAfter(expirationDate);

      print('🔍 [TokenValidator] Token expira: $expirationDate');
      print('🔍 [TokenValidator] Fecha actual: $now');
      print('🔍 [TokenValidator] Token expirado: $isExpired');

      return isExpired;
    } catch (e) {
      print('❌ [TokenValidator] Error validando token: $e');
      return true;
    }
  }

  /// Obtener información del token
  static Map<String, dynamic>? getTokenInfo(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return null;

      final payload = parts[1];
      final normalized = base64Url.normalize(payload);
      final decoded = utf8.decode(base64Url.decode(normalized));
      return json.decode(decoded);
    } catch (e) {
      print('❌ [TokenValidator] Error obteniendo info del token: $e');
      return null;
    }
  }

  /// Validar token de conductor
  static Future<bool> validateDriverToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('driver_access_token');

      if (token == null) {
        print('❌ [TokenValidator] No hay token de conductor');
        return false;
      }

      final isValid = !isTokenExpired(token);
      print('🔍 [TokenValidator] Token de conductor válido: $isValid');

      return isValid;
    } catch (e) {
      print('❌ [TokenValidator] Error validando token de conductor: $e');
      return false;
    }
  }

  /// Validar token de pasajero
  static Future<bool> validatePassengerToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('access_token');

      if (token == null) {
        print('❌ [TokenValidator] No hay token de pasajero');
        return false;
      }

      final isValid = !isTokenExpired(token);
      print('🔍 [TokenValidator] Token de pasajero válido: $isValid');

      return isValid;
    } catch (e) {
      print('❌ [TokenValidator] Error validando token de pasajero: $e');
      return false;
    }
  }

  /// Limpiar tokens expirados
  static Future<void> clearExpiredTokens() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // Verificar token de conductor
      final driverToken = prefs.getString('driver_access_token');
      if (driverToken != null && isTokenExpired(driverToken)) {
        print('🧹 [TokenValidator] Limpiando token de conductor expirado');
        await prefs.remove('driver_access_token');
        await prefs.remove('is_driver_logged_in');
        await prefs.remove('conductor_id');
        await prefs.remove('driver_data');
      }

      // Verificar token de pasajero
      final passengerToken = prefs.getString('access_token');
      if (passengerToken != null && isTokenExpired(passengerToken)) {
        print('🧹 [TokenValidator] Limpiando token de pasajero expirado');
        await prefs.remove('access_token');
        await prefs.remove('session_cookies');
      }
    } catch (e) {
      print('❌ [TokenValidator] Error limpiando tokens expirados: $e');
    }
  }
}

/// Extensión para normalizar base64url
extension Base64UrlExtension on Base64Codec {
  String normalize(String source) {
    switch (source.length % 4) {
      case 0:
        break;
      case 2:
        source += '==';
        break;
      case 3:
        source += '=';
        break;
      default:
        throw const FormatException('Invalid base64url string');
    }
    return source.replaceAll('-', '+').replaceAll('_', '/');
  }
}
