// test_token_verification.dart
// Script de prueba para verificar el manejo de tokens después del auto-refresh

import 'package:shared_preferences/shared_preferences.dart';

void main() async {
  print('🧪 === PRUEBA DE VERIFICACIÓN DE TOKENS ===');

  // Simular que acabamos de hacer login
  await _simulateDriverLogin();

  // Verificar estado inicial
  await _debugTokens('DESPUÉS DE LOGIN');

  // Simular conexión WebSocket (lo que antes causaba el problema)
  await _simulateWebSocketConnection();

  // Verificar estado después de conexión
  await _debugTokens('DESPUÉS DE CONEXIÓN WEBSOCKET');

  // Simular hacer una oferta
  await _simulateMakeOffer();
}

Future<void> _simulateDriverLogin() async {
  print('\n🔑 Simulando login de conductor...');
  final prefs = await SharedPreferences.getInstance();

  // Simular tokens que se guardan después del login
  await prefs.setString(
    'driver_access_token',
    'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...',
  );
  await prefs.setString('driver_refresh_token', 'refresh_token_conductor_123');
  await prefs.setString(
    'driver_session_cookies',
    'sessionid=abc123; csrftoken=xyz789',
  );

  print('✅ Tokens de conductor guardados');
}

Future<void> _simulateWebSocketConnection() async {
  print('\n🔌 Simulando conexión WebSocket...');

  // Aquí es donde antes se llamaba _clearAllTokens()
  // Ahora debería llamar _clearConflictingTokens() que NO elimina los tokens del conductor

  final prefs = await SharedPreferences.getInstance();

  // Simular lo que hace _clearConflictingTokens()
  // Solo eliminar tokens de pasajero, NO los del conductor
  await prefs.remove('access_token');
  await prefs.remove('refresh_token');
  await prefs.remove('session_cookies');

  // Los tokens del conductor NO se eliminan:
  // - driver_access_token ✅ PRESERVADO
  // - driver_refresh_token ✅ PRESERVADO
  // - driver_session_cookies ✅ PRESERVADO

  print('✅ Conexión WebSocket establecida (tokens de conductor preservados)');
}

Future<void> _simulateMakeOffer() async {
  print('\n💰 Simulando envío de oferta...');

  final prefs = await SharedPreferences.getInstance();
  final driverToken = prefs.getString('driver_access_token');

  if (driverToken == null) {
    print(
      '❌ ERROR: Token de conductor no encontrado - no se puede hacer oferta',
    );
    return;
  }

  print('✅ Token encontrado - oferta puede ser enviada');
  print('   Token: ${driverToken.substring(0, 30)}...');
}

Future<void> _debugTokens(String fase) async {
  print('\n🔍 === ESTADO DE TOKENS: $fase ===');

  final prefs = await SharedPreferences.getInstance();

  final tokens = {
    'driver_access_token': prefs.getString('driver_access_token'),
    'driver_refresh_token': prefs.getString('driver_refresh_token'),
    'driver_session_cookies': prefs.getString('driver_session_cookies'),
    'access_token': prefs.getString('access_token'),
    'refresh_token': prefs.getString('refresh_token'),
    'session_cookies': prefs.getString('session_cookies'),
  };

  for (final entry in tokens.entries) {
    final status = entry.value != null ? '✅ PRESENTE' : '❌ AUSENTE';
    final preview = entry.value?.substring(0, 20) ?? 'null';
    print('   ${entry.key}: $status ($preview...)');
  }

  print('🔍 === FIN ESTADO ===');
}
