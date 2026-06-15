import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'websocket_service.dart';
import '../datasources/ride_remote_datasource.dart';
import '../../core/network/api_client.dart';
import '../../core/di/service_locator.dart';

/// Servicio que maneja el ciclo de vida de la aplicación y detecta
/// desconexiones para cancelar viajes automáticamente
///
/// COMPORTAMIENTO DE CANCELACIÓN:
/// - Desconexión de red: Cancela después de 30 segundos sin conexión
/// - App cerrada completamente (detached): Cancela inmediatamente
/// - App minimizada: NO cancela inmediatamente, espera 2 minutos antes de cancelar
///   (permite ir a WhatsApp, menú, etc. y regresar sin perder la solicitud)
class AppLifecycleService with WidgetsBindingObserver {
  static final AppLifecycleService _instance = AppLifecycleService._internal();
  factory AppLifecycleService() => _instance;
  AppLifecycleService._internal();

  final WebSocketService _webSocketService = WebSocketService();
  final Connectivity _connectivity = Connectivity();

  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  Timer? _disconnectionTimer;
  Timer? _minimizeTimer;
  Timer? _heartbeatTimer;

  bool _isInitialized = false;
  bool _isPassengerActive = false;
  String? _currentUserId;
  String? _currentRideId;
  bool _wasConnected = true;
  bool _isAppMinimized = false;

  // Configuración
  static const Duration _disconnectionTimeout = Duration(seconds: 30);
  static const Duration _minimizeTimeout = Duration(
    minutes: 2,
  ); // 2 minutos para minimizar
  static const Duration _heartbeatInterval = Duration(seconds: 15);

  /// Inicializar el servicio de ciclo de vida
  Future<void> initialize() async {
    if (_isInitialized) return;

    print('🔄 [AppLifecycle] Inicializando servicio de ciclo de vida...');

    // Registrar observer del ciclo de vida
    WidgetsBinding.instance.addObserver(this);

    // Configurar monitoreo de conectividad
    await _setupConnectivityMonitoring();

    // Iniciar heartbeat
    _startHeartbeat();

    _isInitialized = true;
    print('✅ [AppLifecycle] Servicio inicializado correctamente');
  }

  /// Configurar monitoreo de conectividad de red
  Future<void> _setupConnectivityMonitoring() async {
    try {
      // Verificar estado inicial de conectividad
      final initialConnectivity = await _connectivity.checkConnectivity();
      _wasConnected = initialConnectivity != ConnectivityResult.none;

      print('🌐 [AppLifecycle] Estado inicial de conectividad: $_wasConnected');

      // Escuchar cambios de conectividad
      _connectivitySubscription = _connectivity.onConnectivityChanged.listen(
        _handleConnectivityChange,
        onError: (error) {
          print('❌ [AppLifecycle] Error en monitoreo de conectividad: $error');
        },
      );
    } catch (e) {
      print(
        '❌ [AppLifecycle] Error configurando monitoreo de conectividad: $e',
      );
    }
  }

  /// Manejar cambios en la conectividad de red
  void _handleConnectivityChange(List<ConnectivityResult> results) {
    // Tomar el primer resultado o considerar desconectado si la lista está vacía
    final result = results.isNotEmpty ? results.first : ConnectivityResult.none;
    final isConnected = result != ConnectivityResult.none;

    print(
      '🌐 [AppLifecycle] Cambio de conectividad: $results (conectado: $isConnected)',
    );

    if (_wasConnected && !isConnected && _isPassengerActive) {
      // Se perdió la conexión y hay un pasajero activo
      print(
        '💔 [AppLifecycle] Pérdida de conexión detectada - Iniciando timer de cancelación',
      );
      _startDisconnectionTimer();
    } else if (!_wasConnected && isConnected) {
      // Se recuperó la conexión
      print(
        '✅ [AppLifecycle] Conexión recuperada - Cancelando timer de cancelación',
      );
      _cancelDisconnectionTimer();

      // Intentar reconectar WebSocket si es necesario
      _attemptReconnection();
    }

    _wasConnected = isConnected;
  }

  /// Iniciar timer de desconexión para cancelación automática
  void _startDisconnectionTimer() {
    _cancelDisconnectionTimer(); // Cancelar timer anterior si existe

    print(
      '⏰ [AppLifecycle] Iniciando timer de desconexión (${_disconnectionTimeout.inSeconds}s)',
    );

    _disconnectionTimer = Timer(_disconnectionTimeout, () async {
      print(
        '🚫 [AppLifecycle] Timer de desconexión expirado - Cancelando viajes activos',
      );
      await _handleDisconnectionTimeout();
    });
  }

  /// Cancelar timer de desconexión
  void _cancelDisconnectionTimer() {
    if (_disconnectionTimer != null) {
      _disconnectionTimer!.cancel();
      _disconnectionTimer = null;
      print('✅ [AppLifecycle] Timer de desconexión cancelado');
    }
  }

  /// Iniciar timer de minimización para cancelación después de tiempo prolongado
  void _startMinimizeTimer() {
    _cancelMinimizeTimer(); // Cancelar timer anterior si existe

    print(
      '⏰ [AppLifecycle] Iniciando timer de minimización (${_minimizeTimeout.inMinutes} minutos)',
    );

    _minimizeTimer = Timer(_minimizeTimeout, () async {
      print(
        '🚫 [AppLifecycle] Timer de minimización expirado - App minimizada por mucho tiempo, cancelando viajes activos',
      );
      await _handleMinimizeTimeout();
    });
  }

  /// Cancelar timer de minimización
  void _cancelMinimizeTimer() {
    if (_minimizeTimer != null) {
      _minimizeTimer!.cancel();
      _minimizeTimer = null;
      print('✅ [AppLifecycle] Timer de minimización cancelado');
    }
  }

  /// Manejar timeout de minimización (app minimizada por mucho tiempo)
  Future<void> _handleMinimizeTimeout() async {
    if (!_isPassengerActive || _currentUserId == null) {
      print(
        'ℹ️ [AppLifecycle] No hay pasajero activo, ignorando timeout de minimización',
      );
      return;
    }

    try {
      print(
        '🚫 [AppLifecycle] Ejecutando cancelación por app minimizada por mucho tiempo para usuario: $_currentUserId',
      );

      // Cancelar viaje activo si existe
      if (_currentRideId != null) {
        await _cancelActiveRide();
      } else {
        // Cancelar búsqueda activa
        await _cancelActiveSearch();
      }

      // Limpiar estado
      _clearPassengerState();
    } catch (e) {
      print(
        '❌ [AppLifecycle] Error en cancelación por minimización prolongada: $e',
      );
    }
  }

  /// Manejar timeout de desconexión
  Future<void> _handleDisconnectionTimeout() async {
    if (!_isPassengerActive || _currentUserId == null) {
      print('ℹ️ [AppLifecycle] No hay pasajero activo, ignorando timeout');
      return;
    }

    try {
      print(
        '🚫 [AppLifecycle] Ejecutando cancelación por desconexión para usuario: $_currentUserId',
      );

      // Cancelar viaje activo si existe
      if (_currentRideId != null) {
        await _cancelActiveRide();
      } else {
        // Cancelar búsqueda activa
        await _cancelActiveSearch();
      }

      // Limpiar estado
      _clearPassengerState();
    } catch (e) {
      print('❌ [AppLifecycle] Error en cancelación por desconexión: $e');
    }
  }

  /// Cancelar viaje activo
  Future<void> _cancelActiveRide() async {
    if (_currentRideId == null) return;

    try {
      print('🚫 [AppLifecycle] Cancelando viaje activo: $_currentRideId');

      final apiClient = sl<ApiClient>();
      final rideDataSource = RideRemoteDataSource(apiClient: apiClient);
      await rideDataSource.cancelRideRequest(_currentRideId!);

      print('✅ [AppLifecycle] Viaje cancelado exitosamente');
    } catch (e) {
      print('❌ [AppLifecycle] Error cancelando viaje: $e');
    }
  }

  /// Cancelar búsqueda activa
  Future<void> _cancelActiveSearch() async {
    try {
      print('🚫 [AppLifecycle] Cancelando búsqueda activa');

      final apiClient = sl<ApiClient>();
      final rideDataSource = RideRemoteDataSource(apiClient: apiClient);
      await rideDataSource.cancelAndDeleteActiveSearch();

      print('✅ [AppLifecycle] Búsqueda activa cancelada exitosamente');
    } catch (e) {
      print('❌ [AppLifecycle] Error cancelando búsqueda activa: $e');
    }
  }

  /// Intentar reconexión del WebSocket
  Future<void> _attemptReconnection() async {
    if (!_isPassengerActive || _currentUserId == null) return;

    try {
      print('🔄 [AppLifecycle] Intentando reconectar WebSocket...');

      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('access_token');

      if (token != null) {
        final success = await _webSocketService.connectPassenger(
          _currentUserId!,
          token,
        );
        if (success) {
          print('✅ [AppLifecycle] WebSocket reconectado exitosamente');
        } else {
          print('❌ [AppLifecycle] Falló la reconexión del WebSocket');
        }
      }
    } catch (e) {
      print('❌ [AppLifecycle] Error en reconexión: $e');
    }
  }

  /// Iniciar heartbeat para detectar desconexiones del WebSocket
  void _startHeartbeat() {
    _heartbeatTimer?.cancel();

    _heartbeatTimer = Timer.periodic(_heartbeatInterval, (timer) {
      if (_isPassengerActive && _webSocketService.isConnected) {
        _webSocketService.ping();
      }
    });

    print(
      '💓 [AppLifecycle] Heartbeat iniciado (${_heartbeatInterval.inSeconds}s)',
    );
  }

  /// Registrar pasajero activo
  void registerActivePassenger(String userId, {String? rideId}) {
    print(
      '👤 [AppLifecycle] Registrando pasajero activo: $userId (viaje: $rideId)',
    );

    _isPassengerActive = true;
    _currentUserId = userId;
    _currentRideId = rideId;

    // Cancelar cualquier timer de desconexión previo
    _cancelDisconnectionTimer();
  }

  /// Actualizar ID del viaje actual
  void updateCurrentRide(String? rideId) {
    print('🚗 [AppLifecycle] Actualizando viaje actual: $rideId');
    _currentRideId = rideId;
  }

  /// Limpiar estado del pasajero
  void _clearPassengerState() {
    print('🧹 [AppLifecycle] Limpiando estado del pasajero');

    _isPassengerActive = false;
    _currentUserId = null;
    _currentRideId = null;
    _isAppMinimized = false;
    _cancelDisconnectionTimer();
    _cancelMinimizeTimer();
  }

  /// Desregistrar pasajero (cuando cierra sesión o completa viaje)
  void unregisterPassenger() {
    print('👋 [AppLifecycle] Desregistrando pasajero');
    _clearPassengerState();
  }

  /// Observer del ciclo de vida de la aplicación
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);

    print('📱 [AppLifecycle] Estado de app cambió a: $state');

    switch (state) {
      case AppLifecycleState.paused:
        _handleAppPaused();
        break;
      case AppLifecycleState.resumed:
        _handleAppResumed();
        break;
      case AppLifecycleState.detached:
        _handleAppDetached();
        break;
      case AppLifecycleState.inactive:
        // No hacer nada en inactive, es transitorio
        break;
      case AppLifecycleState.hidden:
        // Nuevo estado en Flutter 3.13+
        _handleAppHidden();
        break;
    }
  }

  /// Manejar cuando la app se pausa (va a background)
  void _handleAppPaused() {
    print(
      '⏸️ [AppLifecycle] App pausada/minimizada - NO cancelando inmediatamente',
    );

    if (_isPassengerActive) {
      _isAppMinimized = true;
      // En lugar de cancelar inmediatamente, iniciar timer largo para minimización
      _startMinimizeTimer();
      print(
        'ℹ️ [AppLifecycle] App minimizada, solicitud sigue activa. Se cancelará solo si no regresa en ${_minimizeTimeout.inMinutes} minutos',
      );
    }
  }

  /// Manejar cuando la app se reanuda (vuelve a foreground)
  void _handleAppResumed() {
    print('▶️ [AppLifecycle] App reanudada - Cancelando timers y reconectando');

    // Cancelar todos los timers
    _cancelDisconnectionTimer();
    _cancelMinimizeTimer();

    if (_isAppMinimized) {
      _isAppMinimized = false;
      print(
        '✅ [AppLifecycle] App regresó del estado minimizado, solicitud continúa normalmente',
      );
    }

    // Verificar estado de conexión y reconectar si es necesario
    if (_isPassengerActive) {
      _attemptReconnection();
    }
  }

  /// Manejar cuando la app se oculta
  void _handleAppHidden() {
    print('🙈 [AppLifecycle] App oculta - Tratando como minimizada');
    _handleAppPaused(); // Mismo comportamiento que paused (minimizada)
  }

  /// Manejar cuando la app se desconecta completamente
  void _handleAppDetached() {
    print('💀 [AppLifecycle] App desconectada - Cancelación inmediata');

    if (_isPassengerActive) {
      // Cancelación inmediata sin timer
      _handleDisconnectionTimeout();
    }
  }

  /// Obtener estado actual del servicio
  Map<String, dynamic> getStatus() {
    return {
      'isInitialized': _isInitialized,
      'isPassengerActive': _isPassengerActive,
      'currentUserId': _currentUserId,
      'currentRideId': _currentRideId,
      'wasConnected': _wasConnected,
      'isAppMinimized': _isAppMinimized,
      'hasDisconnectionTimer': _disconnectionTimer != null,
      'hasMinimizeTimer': _minimizeTimer != null,
      'webSocketConnected': _webSocketService.isConnected,
      'timestamp': DateTime.now().toIso8601String(),
    };
  }

  /// Limpiar recursos
  void dispose() {
    print('🧹 [AppLifecycle] Limpiando recursos...');

    WidgetsBinding.instance.removeObserver(this);
    _connectivitySubscription?.cancel();
    _disconnectionTimer?.cancel();
    _minimizeTimer?.cancel();
    _heartbeatTimer?.cancel();

    _isInitialized = false;
    _clearPassengerState();

    print('✅ [AppLifecycle] Recursos limpiados');
  }
}
