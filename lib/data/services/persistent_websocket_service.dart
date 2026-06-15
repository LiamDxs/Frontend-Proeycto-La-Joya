import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:get_it/get_it.dart';
import '../../core/network/api_client.dart';
import 'websocket_service.dart';
import 'dart:developer' as developer;

/// Servicio que maneja la persistencia y reconexión automática del WebSocket
class PersistentWebSocketService {
  final WebSocketService _webSocketService;
  Timer? _reconnectionTimer;
  Timer? _heartbeatTimer;
  bool _isReconnecting = false;

  // Estado de la sesión persistente
  String? _persistentUserId;
  String? _persistentToken;
  String? _persistentUserType; // 'conductor' o 'pasajero'

  PersistentWebSocketService(this._webSocketService);

  /// Inicializar conexión persistente desde SharedPreferences
  Future<bool> initializePersistentConnection() async {
    try {
      developer.log(
        '🔄 Inicializando conexión persistente...',
        name: 'PersistentWebSocket',
      );

      final prefs = await SharedPreferences.getInstance();

      // Verificar si hay sesión de conductor
      final driverToken = prefs.getString('driver_access_token');
      final driverUserId = prefs.getString('driver_user_id');

      // Verificar si hay sesión de pasajero
      final passengerToken = prefs.getString('access_token');
      final passengerUserId = prefs.getString('user_id');

      developer.log('🔍 Tokens encontrados:', name: 'PersistentWebSocket');
      developer.log(
        '   Driver: ${driverToken != null ? 'SÍ' : 'NO'}',
        name: 'PersistentWebSocket',
      );
      developer.log(
        '   Passenger: ${passengerToken != null ? 'SÍ' : 'NO'}',
        name: 'PersistentWebSocket',
      );

      // Priorizar conductor si ambos existen
      if (driverToken != null && driverUserId != null) {
        developer.log(
          '🚗 Reconectando como conductor...',
          name: 'PersistentWebSocket',
        );
        _persistentUserId = driverUserId;
        _persistentToken = driverToken;
        _persistentUserType = 'conductor';

        final success = await _webSocketService.connectDriver(
          driverUserId,
          driverToken,
        );
        if (success) {
          _startHeartbeat();
          developer.log(
            '✅ Reconexión de conductor exitosa',
            name: 'PersistentWebSocket',
          );
          return true;
        }
      } else if (passengerToken != null && passengerUserId != null) {
        developer.log(
          '👤 Reconectando como pasajero...',
          name: 'PersistentWebSocket',
        );
        _persistentUserId = passengerUserId;
        _persistentToken = passengerToken;
        _persistentUserType = 'pasajero';

        final success = await _webSocketService.connectPassenger(
          passengerUserId,
          passengerToken,
        );
        if (success) {
          _startHeartbeat();
          developer.log(
            '✅ Reconexión de pasajero exitosa',
            name: 'PersistentWebSocket',
          );
          return true;
        }
      }

      developer.log(
        '⚠️ No se encontró sesión persistente válida',
        name: 'PersistentWebSocket',
      );
      return false;
    } catch (e) {
      developer.log(
        '❌ Error inicializando conexión persistente: $e',
        name: 'PersistentWebSocket',
      );
      return false;
    }
  }

  /// Conectar como conductor y guardar estado persistente
  Future<bool> connectDriverPersistent(String conductorId, String token) async {
    try {
      developer.log(
        '🚗 Conectando conductor con persistencia...',
        name: 'PersistentWebSocket',
      );

      final success = await _webSocketService.connectDriver(conductorId, token);

      if (success) {
        // Guardar estado persistente
        _persistentUserId = conductorId;
        _persistentToken = token;
        _persistentUserType = 'conductor';

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('driver_user_id', conductorId);
        await prefs.setString('driver_access_token', token);

        _startHeartbeat();
        _startReconnectionMonitoring();

        developer.log(
          '✅ Conductor conectado con persistencia',
          name: 'PersistentWebSocket',
        );
        return true;
      }

      return false;
    } catch (e) {
      developer.log(
        '❌ Error conectando conductor persistente: $e',
        name: 'PersistentWebSocket',
      );
      return false;
    }
  }

  /// Conectar como pasajero y guardar estado persistente
  Future<bool> connectPassengerPersistent(String userId, String token) async {
    try {
      developer.log(
        '👤 Conectando pasajero con persistencia...',
        name: 'PersistentWebSocket',
      );

      final success = await _webSocketService.connectPassenger(userId, token);

      if (success) {
        // Guardar estado persistente
        _persistentUserId = userId;
        _persistentToken = token;
        _persistentUserType = 'pasajero';

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('user_id', userId);
        await prefs.setString('access_token', token);

        _startHeartbeat();
        _startReconnectionMonitoring();

        developer.log(
          '✅ Pasajero conectado con persistencia',
          name: 'PersistentWebSocket',
        );
        return true;
      }

      return false;
    } catch (e) {
      developer.log(
        '❌ Error conectando pasajero persistente: $e',
        name: 'PersistentWebSocket',
      );
      return false;
    }
  }

  /// Iniciar monitoreo de reconexión automática
  void _startReconnectionMonitoring() {
    _reconnectionTimer?.cancel();
    _reconnectionTimer = Timer.periodic(const Duration(seconds: 10), (
      timer,
    ) async {
      if (!_webSocketService.isConnected && !_isReconnecting) {
        developer.log(
          '🔄 Detectada desconexión, intentando reconectar...',
          name: 'PersistentWebSocket',
        );
        await _attemptReconnection();
      }
    });
  }

  /// Iniciar heartbeat para mantener conexión activa
  void _startHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 30), (timer) {
      if (_webSocketService.isConnected) {
        _webSocketService.ping();
        developer.log('💓 Heartbeat enviado', name: 'PersistentWebSocket');
      }
    });
  }

  /// Intentar reconexión automática
  Future<void> _attemptReconnection() async {
    if (_isReconnecting ||
        _persistentUserId == null ||
        _persistentToken == null) {
      return;
    }

    _isReconnecting = true;

    try {
      developer.log(
        '🔄 Intentando reconexión automática...',
        name: 'PersistentWebSocket',
      );

      bool success = false;

      if (_persistentUserType == 'conductor') {
        success = await _webSocketService.connectDriver(
          _persistentUserId!,
          _persistentToken!,
        );
      } else if (_persistentUserType == 'pasajero') {
        success = await _webSocketService.connectPassenger(
          _persistentUserId!,
          _persistentToken!,
        );
      }

      if (success) {
        developer.log(
          '✅ Reconexión automática exitosa',
          name: 'PersistentWebSocket',
        );
        _startHeartbeat(); // Reiniciar heartbeat
      } else {
        developer.log(
          '❌ Falló la reconexión automática',
          name: 'PersistentWebSocket',
        );

        // Intentar nuevamente en 5 segundos
        Future.delayed(const Duration(seconds: 5), () {
          _isReconnecting = false;
        });
      }
    } catch (e) {
      developer.log(
        '❌ Error en reconexión automática: $e',
        name: 'PersistentWebSocket',
      );
      _isReconnecting = false;
    } finally {
      if (_webSocketService.isConnected) {
        _isReconnecting = false;
      }
    }
  }

  /// Verificar y refrescar token si es necesario
  Future<bool> refreshTokenIfNeeded() async {
    try {
      // Aquí podrías implementar lógica para refrescar el token
      // Por ahora, simplemente verificamos si el token sigue siendo válido

      if (_persistentToken == null) return false;

      // Si la conexión está activa, el token probablemente es válido
      if (_webSocketService.isConnected) {
        return true;
      }

      // Intentar reconectar para verificar validez del token
      return await _attemptReconnectionWithCurrentToken();
    } catch (e) {
      developer.log(
        '❌ Error refrescando token: $e',
        name: 'PersistentWebSocket',
      );
      return false;
    }
  }

  /// Intentar reconexión con el token actual
  Future<bool> _attemptReconnectionWithCurrentToken() async {
    if (_persistentUserId == null || _persistentToken == null) return false;

    try {
      bool success = false;

      if (_persistentUserType == 'conductor') {
        success = await _webSocketService.connectDriver(
          _persistentUserId!,
          _persistentToken!,
        );
      } else if (_persistentUserType == 'pasajero') {
        success = await _webSocketService.connectPassenger(
          _persistentUserId!,
          _persistentToken!,
        );
      }

      if (success) {
        final apiClient = GetIt.instance<ApiClient>();
        var updatedToken = await apiClient.loadAccessToken();
        if (updatedToken == null) {
          final prefs = await SharedPreferences.getInstance();
          updatedToken = prefs.getString("driver_access_token");
        }
        if (updatedToken != null) {
          _persistentToken = updatedToken;
        }
      }

      return success;
    } catch (e) {
      developer.log(
        '❌ Error en reconexión con token actual: $e',
        name: 'PersistentWebSocket',
      );
      return false;
    }
  }

  /// Limpiar sesión persistente
  Future<void> clearPersistentSession() async {
    try {
      developer.log(
        '🧹 Limpiando sesión persistente...',
        name: 'PersistentWebSocket',
      );

      // Detener timers
      _reconnectionTimer?.cancel();
      _heartbeatTimer?.cancel();

      // Limpiar estado interno
      _persistentUserId = null;
      _persistentToken = null;
      _persistentUserType = null;
      _isReconnecting = false;

      // Desconectar WebSocket
      await _webSocketService.disconnect();

      // Limpiar SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('driver_user_id');
      await prefs.remove('driver_access_token');
      await prefs.remove('user_id');
      await prefs.remove('access_token');

      developer.log(
        '✅ Sesión persistente limpiada',
        name: 'PersistentWebSocket',
      );
    } catch (e) {
      developer.log(
        '❌ Error limpiando sesión persistente: $e',
        name: 'PersistentWebSocket',
      );
    }
  }

  /// Obtener estado de la conexión persistente
  Map<String, dynamic> getPersistentConnectionStatus() {
    return {
      'is_connected': _webSocketService.isConnected,
      'user_id': _persistentUserId,
      'user_type': _persistentUserType,
      'has_token': _persistentToken != null,
      'is_reconnecting': _isReconnecting,
      'heartbeat_active': _heartbeatTimer?.isActive ?? false,
      'reconnection_monitoring_active': _reconnectionTimer?.isActive ?? false,
      'timestamp': DateTime.now().toIso8601String(),
    };
  }

  /// Forzar reconexión manual
  Future<bool> forceReconnection() async {
    developer.log(
      '🔄 Forzando reconexión manual...',
      name: 'PersistentWebSocket',
    );

    if (_persistentUserId == null || _persistentToken == null) {
      developer.log(
        '❌ No hay datos de sesión para reconectar',
        name: 'PersistentWebSocket',
      );
      return false;
    }

    // Desconectar primero
    await _webSocketService.disconnect();

    // Esperar un momento
    await Future.delayed(const Duration(seconds: 2));

    // Intentar reconectar
    return await _attemptReconnectionWithCurrentToken();
  }

  /// Acceso al WebSocketService subyacente
  WebSocketService get webSocketService => _webSocketService;

  /// Verificar si hay sesión persistente disponible
  Future<bool> hasPersistentSession() async {
    final prefs = await SharedPreferences.getInstance();

    final driverToken = prefs.getString('driver_access_token');
    final driverUserId = prefs.getString('driver_user_id');
    final passengerToken = prefs.getString('access_token');
    final passengerUserId = prefs.getString('user_id');

    return (driverToken != null && driverUserId != null) ||
        (passengerToken != null && passengerUserId != null);
  }

  void dispose() {
    developer.log(
      '🔌 Disposing PersistentWebSocketService...',
      name: 'PersistentWebSocket',
    );

    _reconnectionTimer?.cancel();
    _heartbeatTimer?.cancel();
    _webSocketService.dispose();
  }
}
