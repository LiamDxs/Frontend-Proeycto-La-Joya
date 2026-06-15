import 'package:get_it/get_it.dart';
import 'session_service.dart';
import 'websocket_service.dart';
import 'passenger_session_service.dart';

class ConnectionManager {
  static final ConnectionManager _instance = ConnectionManager._internal();
  factory ConnectionManager() => _instance;
  ConnectionManager._internal();

  static ConnectionManager get instance => _instance;

  /// Conectar según el tipo de usuario almacenado
  Future<void> connectBasedOnUserType() async {
    try {
      final userType = await SessionService.getUserType();

      print('🔍 [ConnectionManager] Tipo de usuario: $userType');

      if (userType == 'driver') {
        print('🚗 [ConnectionManager] Reconectando como conductor...');
        await _connectDriverFromSession();
      } else if (userType == 'passenger') {
        print('🚶 [ConnectionManager] Reconectando como pasajero...');
        await _connectPassengerFromSession();
      } else {
        // Si no hay tipo definido, intentar conectar como pasajero por defecto
        print(
          '🔍 [ConnectionManager] No hay tipo definido, intentando como pasajero...',
        );
        await _connectPassengerFromSession();
      }
    } catch (e) {
      print('❌ [ConnectionManager] Error conectando: $e');
      throw e; // Re-lanzar para que AppLifecycleManager pueda reintentar
    }
  }

  /// Conectar conductor desde sesión guardada
  Future<void> _connectDriverFromSession() async {
    try {
      final session = await SessionService.getDriverSession();
      if (session != null) {
        final conductorId = session['conductorId'] as String;
        final accessToken = session['accessToken'] as String;

        print(
          '🔑 [ConnectionManager] Restaurando sesión de conductor: $conductorId',
        );

        final webSocketService = GetIt.instance<WebSocketService>();

        // Verificar si ya está conectado como conductor
        if (webSocketService.isConnected &&
            webSocketService.conductorId == conductorId) {
          print('✅ [ConnectionManager] Ya conectado como conductor');
          return;
        }

        final connected = await webSocketService.connectDriver(
          conductorId,
          accessToken,
        );

        if (connected) {
          print('✅ [ConnectionManager] Conductor reconectado exitosamente');
        } else {
          print('❌ [ConnectionManager] Error reconectando conductor');
          throw Exception('Error reconectando conductor');
        }
      } else {
        print('❌ [ConnectionManager] No hay sesión de conductor guardada');
        // Cambiar a modo pasajero si no hay sesión de conductor
        await SessionService.setUserType('passenger');
        await _connectPassengerFromSession();
      }
    } catch (e) {
      print('❌ [ConnectionManager] Error en _connectDriverFromSession: $e');
      throw e;
    }
  }

  /// Conectar pasajero desde sesión guardada
  Future<void> _connectPassengerFromSession() async {
    try {
      // Usar el nuevo servicio de sesión de pasajeros
      final connected = await PassengerSessionService.autoConnectIfLoggedIn();

      if (connected) {
        print(
          '✅ [ConnectionManager] Pasajero reconectado desde sesión guardada',
        );
      } else {
        print(
          '🔍 [ConnectionManager] No hay sesión de pasajero o fallo la conexión',
        );
      }
    } catch (e) {
      print('❌ [ConnectionManager] Error en _connectPassengerFromSession: $e');
      throw e;
    }
  }

  /// Cambiar a modo conductor
  Future<void> switchToDriver(String conductorId, String accessToken) async {
    try {
      print('🔄 [ConnectionManager] Cambiando a modo conductor...');

      // Guardar el nuevo tipo de usuario
      await SessionService.setUserType('driver');

      // Conectar como conductor
      final webSocketService = GetIt.instance<WebSocketService>();
      final connected = await webSocketService.connectDriver(
        conductorId,
        accessToken,
      );

      if (connected) {
        print('✅ [ConnectionManager] Conductor conectado exitosamente');
      } else {
        print('❌ [ConnectionManager] Error conectando conductor');
      }
    } catch (e) {
      print('❌ [ConnectionManager] Error en switchToDriver: $e');
    }
  }

  /// Cambiar a modo pasajero (al hacer logout de conductor)
  Future<void> switchToPassenger() async {
    try {
      print('🔄 [ConnectionManager] Cambiando a modo pasajero...');

      // Guardar el nuevo tipo de usuario
      await SessionService.setUserType('passenger');

      // Intentar conectar como pasajero si hay sesión guardada
      await _connectPassengerFromSession();

      print('✅ [ConnectionManager] Cambio a modo pasajero completado');
    } catch (e) {
      print('❌ [ConnectionManager] Error en switchToPassenger: $e');
    }
  }

  /// Desconectar completamente
  Future<void> disconnect() async {
    try {
      final webSocketService = GetIt.instance<WebSocketService>();
      await webSocketService.disconnect();
      print('✅ [ConnectionManager] Desconectado del WebSocket');
    } catch (e) {
      print('❌ [ConnectionManager] Error desconectando: $e');
    }
  }
}
