import 'package:joya_express/core/network/api_client.dart';
import 'package:joya_express/data/services/websocket_service.dart';
import 'package:joya_express/data/services/persistent_websocket_service.dart';
import 'package:joya_express/core/di/service_locator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:joya_express/data/datasources/auth_local_datasource.dart';
import 'package:joya_express/data/datasources/driver_remote_datasource.dart';
import 'package:joya_express/presentation/modules/auth/Driver/viewmodels/driver_auth_viewmodel.dart';

class AppInitializationService {
  static Future<void> initialize() async {
    print('🚀 AppInitializationService - Inicializando...');

    // Cargar cookies de sesión guardadas
    final apiClient = ApiClient();
    await apiClient.loadAccessToken();

    // Intentar reconectar WebSocket si hay sesión válida
    await _attemptWebSocketReconnection();
  }

  /// Intenta reconectar el WebSocket usando el servicio persistente mejorado
  static Future<void> _attemptWebSocketReconnection() async {
    try {
      print('🔄 Inicializando reconexión WebSocket persistente...');

      final persistentWebSocketService = sl<PersistentWebSocketService>();

      // Verificar si hay sesión persistente disponible
      final hasPersistentSession =
          await persistentWebSocketService.hasPersistentSession();

      if (hasPersistentSession) {
        print('✅ Sesión persistente detectada, iniciando reconexión...');

        // Intentar inicializar conexión persistente
        final success =
            await persistentWebSocketService.initializePersistentConnection();

        if (success) {
          print('✅ Reconexión WebSocket persistente exitosa');

          // Verificar estado de la conexión
          final status =
              persistentWebSocketService.getPersistentConnectionStatus();
          print('📊 Estado de conexión persistente: $status');
        } else {
          print('❌ Falló la reconexión WebSocket persistente');
          print('🔧 El usuario deberá iniciar sesión nuevamente');
        }
      } else {
        print('ℹ️ No hay sesión persistente disponible');
        print('👤 El usuario deberá iniciar sesión para conectar WebSocket');
      }
    } catch (e) {
      print('❌ Error en reconexión WebSocket persistente: $e');
      print('📍 Stack trace: ${StackTrace.current}');
    }
  }

  /// Extrae el token de acceso de las cookies
  static String? _extractTokenFromCookies(String? cookies) {
    if (cookies == null || cookies.isEmpty) return null;

    try {
      final cookieParts = cookies.split(';');
      for (final part in cookieParts) {
        final trimmed = part.trim();
        if (trimmed.startsWith('accessToken=')) {
          final token = trimmed.substring('accessToken='.length);
          return token.isNotEmpty ? token : null;
        }
      }
    } catch (e) {
      print('❌ Error extrayendo token de cookies: $e');
    }

    return null;
  }
}
