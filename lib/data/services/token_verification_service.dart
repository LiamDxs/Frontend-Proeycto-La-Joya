import 'package:shared_preferences/shared_preferences.dart';

class TokenVerificationService {
  /// Verificar que el token del conductor esté presente
  static Future<String?> getDriverToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('driver_access_token');

      if (token == null) {
        print('❌ [TokenVerification] driver_access_token NO encontrado');

        // Mostrar todos los tokens disponibles para debugging
        final allKeys = prefs.getKeys();
        print('🔍 [TokenVerification] Tokens disponibles:');
        for (final key in allKeys) {
          if (key.contains('token') || key.contains('access')) {
            final value = prefs.getString(key);
            final preview =
                value != null && value.length > 20
                    ? value.substring(0, 20)
                    : value ?? 'null';
            print('   - $key: $preview...');
          }
        }

        return null;
      } else {
        final preview = token.length > 20 ? token.substring(0, 20) : token;
        print(
          '✅ [TokenVerification] driver_access_token encontrado: $preview...',
        );
        return token;
      }
    } catch (e) {
      print('❌ [TokenVerification] Error obteniendo token: $e');
      return null;
    }
  }

  /// Verificar estado de todos los tokens
  static Future<Map<String, bool>> verifyAllTokens() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      return {
        'driver_access_token': prefs.getString('driver_access_token') != null,
        'driver_refresh_token': prefs.getString('driver_refresh_token') != null,
        'access_token': prefs.getString('access_token') != null,
        'refresh_token': prefs.getString('refresh_token') != null,
        'session_cookies': prefs.getString('session_cookies') != null,
        'driver_session_cookies':
            prefs.getString('driver_session_cookies') != null,
      };
    } catch (e) {
      print('❌ [TokenVerification] Error verificando tokens: $e');
      return {};
    }
  }

  /// Mostrar estado completo de tokens para debugging
  static Future<void> debugTokenStatus() async {
    print('🔍 [TokenVerification] === ESTADO DE TOKENS ===');

    final tokenStatus = await verifyAllTokens();

    for (final entry in tokenStatus.entries) {
      final status = entry.value ? '✅ PRESENTE' : '❌ AUSENTE';
      print('   ${entry.key}: $status');
    }

    print('🔍 [TokenVerification] === FIN ESTADO ===');
  }

  /// Test completo de flujo de tokens
  static Future<void> testTokenFlow() async {
    print('\n🧪 === PRUEBA COMPLETA DE TOKENS ===');

    // Verificar estado actual
    await debugTokenStatus();

    // Probar obtener token de conductor
    final driverToken = await getDriverToken();

    if (driverToken != null) {
      print('✅ TEST PASSED: Token de conductor encontrado');
      print('   Esto significa que las ofertas deberían funcionar');
    } else {
      print('❌ TEST FAILED: Token de conductor NO encontrado');
      print('   Las ofertas fallarán con este estado');
    }

    print('🧪 === FIN PRUEBA ===\n');
  }
}
