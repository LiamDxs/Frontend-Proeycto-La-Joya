import 'dart:async';
import 'package:socket_io_client/socket_io_client.dart' as IO;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:get_it/get_it.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_endpoints.dart';
import '../datasources/auth_remote_datasource.dart';
import '../datasources/driver_remote_datasource.dart'; // ✅ NUEVO: Para refresh de conductor
import '../models/ride_request_model.dart';
import 'token_validator.dart';

class WebSocketService {
  IO.Socket? _socket;
  bool _isConnected = false;
  String? _conductorId;
  String? _pasajeroId;
  String? _token;
  String? _userId; // ✅ NUEVO: Para pasajeros

  // ✅ NUEVO: Flags para evitar reconexiones simultáneas de pasajero
  bool _isReconnecting = false;
  int _reconnectAttempts = 0;
  static const int _maxReconnectAttempts = 5;
  Timer? _reconnectTimer;

  // ✅ NUEVO: Flags para evitar reconexiones simultáneas de conductor
  bool _isDriverReconnecting = false;
  int _driverReconnectAttempts = 0;
  Timer? _driverReconnectTimer;

  // ✅ Mantiene la lista de solicitudes actual
  List<RideRequestModel> _currentRequests = [];

  // --- GETTERS PÚBLICOS ---
  String? get conductorId => _conductorId;
  String? get userId => _userId;
  String? get token => _token;

  // --- STREAMCONTROLLERS PARA EVENTOS ---
  final _nearbyRequestsController =
      StreamController<List<RideRequestModel>>.broadcast();
  final _rideOfferAcceptedController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _rideOfferRejectedController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _rideCancelledController =
      StreamController<Map<String, dynamic>>.broadcast();

  // --- STREAM CONTROLLERS PARA NAVEGACIÓN ---
  final _driverLocationController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _driverArrivedController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _tripStartedController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _tripCompletedController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _passengerArrivedController =
      StreamController<Map<String, dynamic>>.broadcast();

  // --- STREAM CONTROLLERS PARA PASAJERO ---
  final _priceAcceptedController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _counterOfferController =
      StreamController<Map<String, dynamic>>.broadcast();

  // ✅ NUEVO: Stream para cancelaciones por desconexión
  final _rideDisconnectionCancelledController =
      StreamController<Map<String, dynamic>>.broadcast();

  // --- STREAMS PÚBLICOS ---
  Stream<List<RideRequestModel>> get nearbyRequestsStream =>
      _nearbyRequestsController.stream;
  Stream<Map<String, dynamic>> get rideOfferAcceptedStream =>
      _rideOfferAcceptedController.stream;
  Stream<Map<String, dynamic>> get rideOfferRejectedStream =>
      _rideOfferRejectedController.stream;
  Stream<Map<String, dynamic>> get rideCancelledStream =>
      _rideCancelledController.stream;
  Stream<Map<String, dynamic>> get priceAcceptedStream =>
      _priceAcceptedController.stream;
  Stream<Map<String, dynamic>> get counterOfferStream =>
      _counterOfferController.stream;

  // --- STREAMS PÚBLICOS PARA NAVEGACIÓN ---
  Stream<Map<String, dynamic>> get driverLocationStream =>
      _driverLocationController.stream;
  Stream<Map<String, dynamic>> get driverArrivedStream =>
      _driverArrivedController.stream;
  Stream<Map<String, dynamic>> get tripStartedStream =>
      _tripStartedController.stream;
  Stream<Map<String, dynamic>> get tripCompletedStream =>
      _tripCompletedController.stream;
  Stream<Map<String, dynamic>> get passengerArrivedStream =>
      _passengerArrivedController.stream;

  // ✅ NUEVO: Stream público para cancelaciones por desconexión
  Stream<Map<String, dynamic>> get rideDisconnectionCancelledStream =>
      _rideDisconnectionCancelledController.stream;

  bool get isConnected => _isConnected;
  IO.Socket? get socket => _socket; // ✅ NUEVO: Acceso al socket para re-auth

  /// 🔌 Conectar pasajero al WebSocket usando Socket.IO
  Future<bool> connectPassenger(String userId, String token) async {
    try {
      // Validar token antes de conectar
      if (TokenValidator.isTokenExpired(token)) {
        print('⚠️ [Pasajero] Token expirado, intentando refresh...');

        final refresher = GetIt.instance<AuthRemoteDataSource>();
        final refreshed = await refresher.refreshToken();

        if (!refreshed) {
          print('❌ [Pasajero] Falló la renovación del token');
          return false;
        }

        final apiClient = GetIt.instance<ApiClient>();
        final newToken = await apiClient.loadAccessToken();

        if (newToken == null) {
          print('❌ [Pasajero] No se obtuvo nuevo token tras refresh');
          return false;
        }

        await apiClient.saveTokens(accessToken: newToken);
        token = newToken;
      }

      print('🧹 [Pasajero] Limpiando estado anterior del WebSocketService...');
      await _cleanupPreviousState();

      print('🔌 [Pasajero] Desconectando socket anterior...');

      // PASO 2: Desconectar conexión anterior si existe
      if (_socket != null) {
        _socket!.disconnect();
        _socket!.dispose();
        _socket = null;
        _isConnected = false;
      }

      // PASO 3: Establecer nuevo estado del pasajero
      _pasajeroId = userId;
      _token = token;
      _userId = userId;

      String serverUrl = ApiEndpoints.baseUrl;
      print('🔌 [Pasajero] Conectando Socket.IO a: $serverUrl');
      print('🔑 [Pasajero] Token: ${token.substring(0, 10)}...');
      print('👤 [Pasajero] User ID: $userId');

      _socket = IO.io(
        serverUrl,
        IO.OptionBuilder()
            .setTransports(['websocket', 'polling'])
            .enableAutoConnect()
            .enableReconnection()
            .enableForceNew() // ✅ FORZAR NUEVA CONEXIÓN COMPLETA
            .setAuth({'token': token, 'type': 'pasajero', 'id': userId})
            .setExtraHeaders({'ngrok-skip-browser-warning': 'true'})
            .build(),
      );

      _socket!.onConnect((_) {
        print('✅ [Pasajero] Socket.IO conectado exitosamente');
        _isConnected = true;

        // ✅ Resetear contadores de reconexión al conectar exitosamente
        _isReconnecting = false;
        _reconnectAttempts = 0;
        _reconnectTimer?.cancel();

        _socket!.emit('auth', {
          'token': token,
          'userType': 'pasajero',
          'userId': userId,
        });
      });

      _socket!.onDisconnect((_) {
        print('💔 [Pasajero] Socket.IO desconectado');
        _isConnected = false;

        // ✅ Evitar múltiples reconexiones simultáneas
        if (_isReconnecting) {
          print('⏳ [Pasajero] Ya hay una reconexión en progreso, ignorando...');
          return;
        }

        // Guardar el userId actual para verificación
        final currentUserId = _userId;
        final currentPasajeroId = _pasajeroId;

        // Intentar reconectar con backoff exponencial
        _schedulePassengerReconnect(currentUserId, currentPasajeroId);
      });

      _socket!.onConnectError((error) {
        print('❌ [Pasajero] Error conectando Socket.IO: $error');
        _isConnected = false;

        // ✅ Evitar múltiples reconexiones simultáneas
        if (_isReconnecting) {
          print(
            '⏳ [Pasajero] Ya hay una reconexión en progreso, ignorando error...',
          );
          return;
        }

        // Guardar el userId actual para verificación
        final currentUserId = _userId;
        final currentPasajeroId = _pasajeroId;

        // Intentar reconectar con backoff exponencial
        _schedulePassengerReconnect(currentUserId, currentPasajeroId);
      });

      _socket!.onError((error) {
        print('❌ [Pasajero] Error Socket.IO: $error');
        _handleError(error);
      });

      _setupPassengerEvents(); // Configurar eventos para el pasajero
      _setupNavigationEvents(); // Configurar eventos de navegación

      _socket!.connect();
      await Future.delayed(
        const Duration(seconds: 5),
      ); // Aumentado a 5 segundos

      if (_isConnected) {
        print('✅ [Pasajero] WebSocket conectado como pasajero: $userId');
        return true;
      } else {
        print('❌ [Pasajero] No se pudo establecer conexión WebSocket');
        return false;
      }
    } catch (e) {
      print('❌ [Pasajero] Error fatal conectando WebSocket: $e');
      _isConnected = false;
      return false;
    }
  }

  /// 🔌 Conectar conductor al WebSocket usando Socket.IO
  Future<bool> connectDriver(String conductorId, String token) async {
    try {
      // Validar token antes de conectar
      if (TokenValidator.isTokenExpired(token)) {
        print('⚠️ [Conductor] Token expirado, intentando refresh...');

        try {
          final driverDataSource = GetIt.instance<DriverRemoteDataSource>();
          final newToken = await driverDataSource.refreshToken();

          // Guardar el nuevo token
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('driver_access_token', newToken);
          token = newToken;
          print('✅ [Conductor] Token renovado exitosamente');
        } catch (refreshError) {
          print('❌ [Conductor] Falló la renovación del token: $refreshError');
          return false;
        }
      }

      print('🧹 [Conductor] Limpiando estado anterior del WebSocketService...');

      // PASO 1: Limpiar completamente el estado anterior
      await _cleanupPreviousState();

      print('🔌 [Conductor] Desconectando socket anterior...');

      // PASO 2: Desconectar conexión anterior si existe
      if (_socket != null) {
        _socket!.disconnect();
        _socket!.dispose();
        _socket = null;
        _isConnected = false;
      }

      // PASO 2.5: Esperar un momento para asegurar limpieza completa
      print('⏳ [Conductor] Esperando limpieza completa del socket...');
      await Future.delayed(const Duration(milliseconds: 1000));

      // PASO 3: Establecer nuevo estado del conductor
      _conductorId = conductorId;
      _token = token;

      // DEBUGGING: Verificar que efectivamente se está usando el token correcto
      print('🔍 [DEBUG] Estado después de asignar token:');
      print('🔍 [DEBUG] _token asignado: ${_token?.substring(0, 30)}...');
      print('🔍 [DEBUG] _conductorId asignado: $_conductorId');
      print('🔍 [DEBUG] token parámetro: ${token.substring(0, 30)}...');
      print('🔍 [DEBUG] ¿Tokens coinciden?: ${_token == token}');

      String serverUrl = ApiEndpoints.baseUrl;
      print('🔌 [Conductor] Conectando Socket.IO a: $serverUrl');
      print('🔑 [Conductor] Token recibido: ${token.substring(0, 30)}...');
      print('🔑 [Conductor] Token completo longitud: ${token.length}');
      print('👤 [Conductor] Conductor ID: $conductorId');

      // DEBUGGING: Verificar el token que se va a usar en la configuración
      print('🔍 [DEBUG] Token para setAuth: ${token.substring(0, 30)}...');
      print('🔍 [DEBUG] Token COMPLETO para análisis: $token');

      // ✅ CREAR NUEVO SOCKET CON CONFIGURACIÓN FRESCA
      _socket = IO.io(
        serverUrl,
        IO.OptionBuilder()
            .setTransports(['websocket', 'polling'])
            .disableAutoConnect() // ✅ DESACTIVAR autoconexión
            .enableReconnection()
            .setReconnectionAttempts(5)
            .setReconnectionDelay(3000)
            .enableForceNew() // ✅ FORZAR NUEVA CONEXIÓN COMPLETA
            .setAuth({'token': token, 'type': 'conductor', 'id': conductorId})
            .setExtraHeaders({'ngrok-skip-browser-warning': 'true'})
            .build(),
      );

      print(
        '🔍 [DEBUG] Socket configurado con token: ${token.substring(0, 30)}...',
      );
      print(
        '🔍 [DEBUG] Auth configurado con data: ${{'token': token.substring(0, 30) + '...', 'type': 'conductor', 'id': conductorId}}',
      );

      _socket!.onConnect((_) {
        print('✅ [Conductor] Socket.IO conectado exitosamente');

        // ✅ Resetear contadores de reconexión al conectar exitosamente
        _isDriverReconnecting = false;
        _driverReconnectAttempts = 0;
        _driverReconnectTimer?.cancel();

        print(
          '🔑 [Conductor] Verificando token antes de auth: ${token.substring(0, 30)}...',
        );
        print(
          '🔍 [DEBUG] Verificando _token interno: ${_token?.substring(0, 30)}...',
        );
        print('🔍 [DEBUG] ¿_token coincide con parámetro?: ${_token == token}');

        _isConnected = true;

        // Usar el token del parámetro para asegurar consistencia
        final tokenToSend = token;
        print(
          '🔑 [DEBUG] Token que se enviará en auth: ${tokenToSend.substring(0, 30)}...',
        );
        print(
          '🔑 [DEBUG] Verificando _token interno antes de enviar: ${_token?.substring(0, 30)}...',
        );

        // Verificar que el token no se haya corrompido
        if (tokenToSend != token) {
          print('🚨 [ERROR] Token corrompido durante asignación!');
        }
        if (_token != token) {
          print('🚨 [ERROR] _token interno no coincide con parámetro!');
        }

        print('🔍 [FINAL DEBUG] Token completo que se enviará: $tokenToSend');
        print('🔍 [FINAL DEBUG] Longitud del token: ${tokenToSend.length}');

        _socket!.emit('auth', {
          'token': tokenToSend,
          'userType': 'conductor',
          'userId': conductorId,
        });
        print('📤 [Conductor] Evento auth enviado con userType: conductor');
        print(
          '📤 [DEBUG] Evento auth enviado con token: ${tokenToSend.substring(0, 30)}...',
        );
        print('📤 [DEBUG] Evento auth enviado con userId: $conductorId');
        print('📤 [DEBUG] TOKEN COMPLETO enviado en auth: $tokenToSend');
      });

      _socket!.onDisconnect((_) {
        print('💔 [Conductor] Socket.IO desconectado');
        _isConnected = false;

        // ✅ Evitar múltiples reconexiones simultáneas
        if (_isDriverReconnecting) {
          print(
            '⏳ [Conductor] Ya hay una reconexión en progreso, ignorando...',
          );
          _handleDisconnection();
          return;
        }

        // Guardar el conductorId actual para verificación
        final currentConductorId = _conductorId;

        // Intentar reconectar con backoff exponencial
        _scheduleDriverReconnect(currentConductorId);

        _handleDisconnection();
      });

      _socket!.onConnectError((error) {
        print('❌ [Conductor] Error conectando Socket.IO: $error');
        _isConnected = false;

        // ✅ Evitar múltiples reconexiones simultáneas
        if (_isDriverReconnecting) {
          print(
            '⏳ [Conductor] Ya hay una reconexión en progreso, ignorando error...',
          );
          return;
        }

        // Guardar el conductorId actual para verificación
        final currentConductorId = _conductorId;

        // Intentar reconectar con backoff exponencial
        _scheduleDriverReconnect(currentConductorId);
      });

      _socket!.onError((error) {
        print('❌ [Conductor] Error Socket.IO: $error');
        _handleError(error);
      });

      // Configurar listeners de autenticación para conductor
      _socket!.on('auth_success', (data) {
        print('✅ [Conductor] Autenticación exitosa: $data');
        if (data != null && data['userType'] != null) {
          print(
            '🔍 [DEBUG] UserType recibido del servidor: ${data['userType']}',
          );
          if (data['userType'] != 'conductor') {
            print(
              '⚠️ [WARNING] El servidor autenticó como ${data['userType']} pero esperábamos conductor',
            );
          }
        }
      });

      _socket!.on('auth_error', (error) {
        print('❌ [Conductor] Error de autenticación: $error');
        if (error != null && error['userType'] != null) {
          print('🔍 [DEBUG] UserType en error: ${error['userType']}');
        }
        if (error != null && error['message'] != null) {
          print('🔍 [DEBUG] Mensaje de error: ${error['message']}');
        }
      });

      _setupBusinessEvents();
      _setupNavigationEvents();

      // ✅ DEBUGGING: Verificar token justo antes de conectar
      print(
        '🔍 [FINAL CHECK] Token que se enviará al backend: ${token.substring(0, 30)}...',
      );
      print(
        '🔍 [FINAL CHECK] Auth data: ${{'token': token.substring(0, 30) + '...', 'type': 'conductor', 'id': conductorId}}',
      );

      _socket!.connect();
      await Future.delayed(const Duration(seconds: 2));

      if (_isConnected) {
        print('✅ [Conductor] WebSocket conectado como conductor: $conductorId');
        print(
          '🔑 [Conductor] Token final utilizado: ${token.substring(0, 30)}...',
        );
        return true;
      } else {
        print('❌ [Conductor] No se pudo establecer conexión WebSocket');
        return false;
      }
    } catch (e) {
      print('❌ [Conductor] Error conectando WebSocket: $e');
      _isConnected = false;
      return false;
    }
  }

  /// 🎯 Configurar eventos específicos del negocio
  void _setupBusinessEvents() {
    if (_socket == null) return;

    // Evento principal: solicitudes cercanas actualizadas
    _socket!.on('location:nearby_requests_updated', (data) {
      print('🔔 Solicitudes cercanas actualizadas: $data');
      try {
        if (data is Map<String, dynamic>) {
          final ridesKey =
              data.containsKey('rides') ? 'rides' : 'nearby_requests';
          if (data.containsKey(ridesKey)) {
            final List<dynamic> ridesData = data[ridesKey];
            final rides =
                ridesData.map((d) => RideRequestModel.fromJson(d)).toList();

            // ✅ Reemplaza la lista actual y notifica
            _currentRequests = rides;
            _nearbyRequestsController.add(List.from(_currentRequests));
          }
        }
      } catch (e) {
        print('❌ Error procesando location:nearby_requests_updated: $e');
      }
    });

    _socket!.on('ride:new_request', (data) {
      print('🔔 ride:new_request EVENTO RECIBIDO: $data');
      print('🔍 TIPO DE DATOS: ${data.runtimeType}');

      // Debug adicional para verificar estructura de coordenadas
      if (data is Map<String, dynamic>) {
        print('🗺️ DEBUG COORDENADAS EN WEBSOCKET:');
        print('   origen: ${data['origen']}');
        print('   destino: ${data['destino']}');
        print('   origen_lat: ${data['origen_lat']}');
        print('   origen_lng: ${data['origen_lng']}');
        print('   destino_lat: ${data['destino_lat']}');
        print('   destino_lng: ${data['destino_lng']}');
      }

      try {
        if (data is Map<String, dynamic>) {
          final rideRequest = RideRequestModel.fromJson(data);

          print(
            '🔍 DEBUG WEBSOCKET: RideRequestModel creado con ID: "${rideRequest.id}"',
          );

          // ✅ Añade o actualiza la solicitud en la lista
          final existingIndex = _currentRequests.indexWhere(
            (r) => r.id == rideRequest.id,
          );
          if (existingIndex != -1) {
            // Si ya existe, la actualiza
            _currentRequests[existingIndex] = rideRequest;
          } else {
            // Si es nueva, la añade
            _currentRequests.add(rideRequest);
          }

          // ✅ Notifica a la UI con la lista completa
          _nearbyRequestsController.add(List.from(_currentRequests));

          print(
            '✅ Nueva solicitud de viaje procesada. Total: ${_currentRequests.length}',
          );
        } else {
          print(
            '⚠️ Error: El formato de ride:new_request no es un mapa válido.',
          );
        }
      } catch (e, stackTrace) {
        print('🚨 Error al procesar el evento ride:new_request: $e');
        print('Stack trace: $stackTrace');
      }
    });

    _socket!.on('ride:offer_accepted', (data) {
      print('✅ Oferta aceptada: $data');
      if (data is Map<String, dynamic>) {
        // ✅ Elimina la solicitud de la lista cuando es aceptada
        final rideId = data['viaje_id'];
        if (rideId != null) {
          _currentRequests.removeWhere((ride) => ride.id == rideId);
          _nearbyRequestsController.add(List.from(_currentRequests));
        }
        _rideOfferAcceptedController.add(data);
      }
    });

    _socket!.on('ride:offer_rejected', (data) {
      print('❌ Oferta rechazada: $data');
      if (data is Map<String, dynamic>) {
        _rideOfferRejectedController.add(data);
      }
    });

    _socket!.on('ride:cancelled', (data) {
      print('❌ Viaje cancelado: $data');
      if (data is Map<String, dynamic>) {
        // ✅ Elimina la solicitud de la lista cuando es cancelada
        final rideId = data['viaje_id'];
        if (rideId != null) {
          _currentRequests.removeWhere((ride) => ride.id == rideId);
          _nearbyRequestsController.add(List.from(_currentRequests));
        }
        _rideCancelledController.add(data);
      }
    });

    // ✅ NUEVOS EVENTOS: Remover solicitudes específicas del dashboard
    _socket!.on('ride:cancelled_remove_from_dashboard', (data) {
      print('❌ Solicitud cancelada, removiendo del dashboard: $data');
      if (data is Map<String, dynamic>) {
        final rideId = data['viaje_id'];
        if (rideId != null) {
          print('🗑️ Removiendo viaje cancelado: $rideId');
          _currentRequests.removeWhere((ride) => ride.id == rideId);
          _nearbyRequestsController.add(List.from(_currentRequests));

          // También notificar como cancelación para mostrar la notificación
          _rideCancelledController.add(data);
        }
      }
    });

    _socket!.on('ride:deleted_remove_from_dashboard', (data) {
      print('🗑️ Solicitud eliminada, removiendo del dashboard: $data');
      if (data is Map<String, dynamic>) {
        final rideId = data['viaje_id'];
        if (rideId != null) {
          print('🗑️ Removiendo viaje eliminado: $rideId');
          _currentRequests.removeWhere((ride) => ride.id == rideId);
          _nearbyRequestsController.add(List.from(_currentRequests));

          // También notificar como cancelación para mostrar la notificación
          _rideCancelledController.add(data);
        }
      }
    });

    // ✅ NUEVO EVENTO: Cancelación por desconexión de pasajero
    _socket!.on('ride:cancelled_by_disconnection', (data) {
      print(
        '💔 [Conductor] Viaje cancelado por desconexión del pasajero: $data',
      );
      if (data is Map<String, dynamic>) {
        final rideId = data['viaje_id'];
        if (rideId != null) {
          print('🗑️ Removiendo viaje cancelado por desconexión: $rideId');
          _currentRequests.removeWhere((ride) => ride.id == rideId);
          _nearbyRequestsController.add(List.from(_currentRequests));

          // Notificar específicamente como cancelación por desconexión
          _rideDisconnectionCancelledController.add(data);
        }
      }
    });

    // ✅ NUEVO EVENTO: Viaje expirado o tomado por otro conductor
    _socket!.on('ride:request_expired', (data) {
      print('⏰ [Conductor] Viaje expirado/tomado/cancelado: $data');
      if (data is Map<String, dynamic>) {
        final rideId = data['viaje_id'];
        final reason = data['reason']; // 'taken', 'cancelled', 'expired'
        final action = data['action']; // 'remove_from_list'

        if (rideId != null && action == 'remove_from_list') {
          print('🗑️ Removiendo viaje $rideId de la lista (razón: $reason)');
          _currentRequests.removeWhere((ride) => ride.id == rideId);
          _nearbyRequestsController.add(List.from(_currentRequests));

          // Notificar al conductor según la razón
          if (reason == 'taken') {
            _rideCancelledController.add({
              ...data,
              'mensaje':
                  data['mensaje'] ?? 'Este viaje fue tomado por otro conductor',
            });
          } else if (reason == 'cancelled') {
            _rideCancelledController.add({
              ...data,
              'mensaje': data['message'] ?? 'El pasajero canceló la solicitud',
            });
          } else if (reason == 'expired') {
            _rideCancelledController.add({
              ...data,
              'mensaje': data['message'] ?? 'La solicitud de viaje ha expirado',
            });
          }
        }
      }
    });

    _socket!.on('auth_success', (data) {
      print('✅ Autenticación exitosa: $data');
    });

    _socket!.on('auth_error', (data) {
      print('❌ Error de autenticación: $data');
    });

    _socket!.on('pong', (data) {
      print('🏓 Pong recibido');
    });
  }

  /// Configura los eventos de navegación en tiempo real
  void _setupNavigationEvents() {
    if (_socket == null) return;

    _socket!.on('driver_location_update', (data) {
      print('🔍 [WebSocket] Evento driver_location_update recibido: $data');
      if (data is Map<String, dynamic>) {
        _driverLocationController.add(data);
      }
    });

    _socket!.on('driver_arrived_pickup', (data) {
      print('🔍 [WebSocket] Evento driver_arrived_pickup recibido: $data');
      if (data is Map<String, dynamic>) {
        _driverArrivedController.add(data);
      }
    });

    _socket!.on('trip_started', (data) {
      print('🔍 [WebSocket] Evento trip_started recibido: $data');
      if (data is Map<String, dynamic>) {
        _tripStartedController.add(data);
      }
    });

    _socket!.on('trip_completed', (data) {
      print('🔍 [WebSocket] Evento trip_completed recibido: $data');
      if (data is Map<String, dynamic>) {
        _tripCompletedController.add(data);
      }
    });

    _socket!.on('passenger_arrived_pickup', (data) {
      print('🔍 [WebSocket] Evento passenger_arrived_pickup recibido: $data');
      if (data is Map<String, dynamic>) {
        _passengerArrivedController.add(data);
      }
    });
  }

  /// Configurar eventos específicos para el pasajero
  void _setupPassengerEvents() {
    if (_socket == null) return;

    // Evento que notifica al pasajero que un conductor aceptó el viaje
    _socket!.on('ride:price_accepted_immediately', (data) {
      print(
        '✅ [Pasajero] Evento ride:price_accepted_immediately recibido: $data',
      );
      if (data is Map<String, dynamic>) {
        _priceAcceptedController.add(data);
      }
    });

    _socket!.on('ride:offer_accepted', (data) {
      print('✅ [Pasajero] Evento ride:offer_accepted recibido: $data');
      if (data is Map<String, dynamic>) {
        _priceAcceptedController.add(data);
      }
    });

    // Escuchar contraoferta del conductor
    _socket!.on('ride:new_counter_offer', (data) {
      print('💰 [Pasajero] Evento ride:new_counter_offer recibido: $data');
      if (data is Map<String, dynamic>) {
        _counterOfferController.add(data);
      }
    });

    _socket!.on('auth_success', (data) {
      print('✅ [Pasajero] Autenticación exitosa: $data');
    });

    _socket!.on('auth_error', (data) {
      print('❌ [Pasajero] Error de autenticación: $data');
    });
  }

  void _handleError(dynamic error) {
    print('❌ Error Socket.IO: $error');
    _isConnected = false;
  }

  void _handleDisconnection() {
    print('💔 Socket.IO desconectado');
    _isConnected = false;

    // ✅ NUEVO: Notificar desconexión para cancelación automática
    if (_pasajeroId != null) {
      print(
        '🚫 [PASAJERO] Desconexión detectada - Viajes serán cancelados automáticamente por el servidor',
      );
      // El servidor ya maneja la cancelación automática en handlePassengerDisconnection
    }

    // ✅ NOTA: La reconexión ahora se maneja en _schedulePassengerReconnect y _scheduleDriverReconnect
    // para evitar múltiples timers de reconexión simultáneos
  }

  void sendLocationUpdate({
    required String viajeId,
    required double lat,
    required double lng,
  }) {
    if (_socket != null && _isConnected) {
      final locationData = {
        'viajeId': viajeId,
        'lat': lat,
        'lng': lng,
        'timestamp': DateTime.now().toIso8601String(),
      };
      print('📍 [WebSocket] Enviando location:update: $locationData');
      _socket!.emit('location:update', locationData);
    } else {
      print(
        '⚠️ [WebSocket] No se puede enviar ubicación - Socket no conectado',
      );
    }
  }

  /// 📍 Ping de ubicación para conductor en modo disponible (sin viaje activo)
  void sendDriverLocationPing({required double lat, required double lng}) {
    if (_socket != null && _isConnected) {
      _socket!.emit('driver:update_location', {
        'lat': lat,
        'lng': lng,
        'timestamp': DateTime.now().toIso8601String(),
      });
    }
  }

  /// 📱⬇️ Notificar al backend que la app pasó a background
  void sendAppBackground() {
    if (_socket != null && _isConnected) {
      _socket!.emit('driver:app_background');
      print('📱⬇️ Evento driver:app_background enviado');
    }
  }

  /// 📱⬆️ Notificar al backend que la app volvió a foreground
  void sendAppForeground() {
    if (_socket != null && _isConnected) {
      _socket!.emit('driver:app_foreground');
      print('📱⬆️ Evento driver:app_foreground enviado');
    }
  }

  /// 📱❌ Notificar al backend que la app fue terminada
  void sendAppTerminated() {
    if (_socket != null && _isConnected) {
      _socket!.emit('driver:app_terminated');
      print('📱❌ Evento driver:app_terminated enviado');
    }
  }

  void sendRideOffer({
    required String rideId,
    required double tarifa,
    required int tiempoEstimado,
    String? mensaje,
  }) {
    if (_socket != null && _isConnected) {
      _socket!.emit('ride:offer', {
        'rideId': rideId,
        'conductorId': _conductorId,
        'tarifa_propuesta': tarifa,
        'tiempo_estimado_llegada_minutos': tiempoEstimado,
        'mensaje': mensaje,
        'timestamp': DateTime.now().toIso8601String(),
      });
      print('📤 Oferta enviada para viaje: $rideId');
    }
  }

  void ping() {
    if (_socket != null && _isConnected) {
      _socket!.emit('ping');
      print('🏓 Ping enviado');
    }
  }

  Future<void> disconnect() async {
    await _cleanupPreviousState();
  }

  void dispose() {
    print('🔌 Desconectando y limpiando WebSocketService...');
    _isConnected = false;
    _conductorId = null;
    _pasajeroId = null;
    _token = null;

    // Cerrar los StreamControllers
    _nearbyRequestsController.close();
    _rideOfferAcceptedController.close();
    _rideOfferRejectedController.close();
    _rideCancelledController.close();
    _priceAcceptedController.close();
    _counterOfferController.close();

    // Cerrar controllers de navegación
    _driverLocationController.close();
    _driverArrivedController.close();
    _tripStartedController.close();
    _tripCompletedController.close();
    _passengerArrivedController.close();
    _rideDisconnectionCancelledController.close();

    _socket?.disconnect();
    _socket?.dispose();
    _socket = null;
  }

  Map<String, dynamic> getConnectionStats() {
    return {
      'is_connected': _isConnected,
      'conductor_id': _conductorId,
      'pasajero_id': _pasajeroId,
      'has_token': _token != null,
      'socket_connected': _socket?.connected ?? false,
      'timestamp': DateTime.now().toIso8601String(),
    };
  }

  /// � Programar reconexión de pasajero con backoff exponencial y refresh de token
  Future<void> _schedulePassengerReconnect(
    String? currentUserId,
    String? currentPasajeroId,
  ) async {
    // Cancelar timer anterior si existe
    _reconnectTimer?.cancel();

    // Verificar límite de intentos
    if (_reconnectAttempts >= _maxReconnectAttempts) {
      print(
        '❌ [Pasajero] Máximo de intentos de reconexión alcanzado ($_maxReconnectAttempts)',
      );
      print('💡 [Pasajero] El usuario deberá hacer login nuevamente');
      _isReconnecting = false;
      _reconnectAttempts = 0;
      return;
    }

    _isReconnecting = true;
    _reconnectAttempts++;

    // Backoff exponencial: 5s, 10s, 20s, 40s, 80s
    final delay = Duration(seconds: 5 * (1 << (_reconnectAttempts - 1)));
    print(
      '🔄 [Pasajero] Programando reconexión #$_reconnectAttempts en ${delay.inSeconds}s...',
    );

    _reconnectTimer = Timer(delay, () async {
      // ✅ VERIFICAR que el userId no cambió (evita reconexión con sesión vieja)
      if (_userId != currentUserId || _pasajeroId != currentPasajeroId) {
        print('ℹ️ [Pasajero] Sesión cambió, cancelando reconexión');
        _isReconnecting = false;
        _reconnectAttempts = 0;
        return;
      }

      if (_isConnected) {
        print('✅ [Pasajero] Ya conectado, cancelando reconexión');
        _isReconnecting = false;
        _reconnectAttempts = 0;
        return;
      }

      if (_userId == null) {
        print('⚠️ [Pasajero] No hay userId, cancelando reconexión');
        _isReconnecting = false;
        _reconnectAttempts = 0;
        return;
      }

      print(
        '🔄 [Pasajero] Intentando reconectar (intento $_reconnectAttempts/$_maxReconnectAttempts)...',
      );

      // Obtener token fresco
      var freshToken = await _getFreshPassengerToken();

      // Si el token está expirado, intentar refresh
      if (freshToken == null || TokenValidator.isTokenExpired(freshToken)) {
        print('⚠️ [Pasajero] Token expirado o nulo, intentando refresh...');
        try {
          final refresher = GetIt.instance<AuthRemoteDataSource>();
          final refreshed = await refresher.refreshToken();

          if (refreshed) {
            // Obtener el nuevo token después del refresh
            freshToken = await _getFreshPassengerToken();
            print('✅ [Pasajero] Token refrescado exitosamente');
          } else {
            print('❌ [Pasajero] Falló el refresh del token');
            // Continuar con la reconexión de todos modos para programar el siguiente intento
          }
        } catch (e) {
          print('❌ [Pasajero] Error en refresh: $e');
        }
      }

      // Verificar de nuevo si el token es válido
      if (freshToken != null && !TokenValidator.isTokenExpired(freshToken)) {
        _isReconnecting = false; // Permitir nueva reconexión si falla
        final success = await connectPassenger(_userId!, freshToken);

        if (success) {
          print('✅ [Pasajero] Reconexión exitosa');
          _reconnectAttempts = 0;
        } else {
          print(
            '❌ [Pasajero] Reconexión falló, se programará siguiente intento',
          );
          // connectPassenger ya programará la siguiente reconexión si falla
        }
      } else {
        print('❌ [Pasajero] No hay token válido disponible para reconectar');
        _isReconnecting = false;
        // Programar siguiente intento de todos modos
        _schedulePassengerReconnect(currentUserId, currentPasajeroId);
      }
    });
  }

  /// � Programar reconexión de conductor con backoff exponencial y refresh de token
  Future<void> _scheduleDriverReconnect(String? currentConductorId) async {
    // Cancelar timer anterior si existe
    _driverReconnectTimer?.cancel();

    // Verificar límite de intentos
    if (_driverReconnectAttempts >= _maxReconnectAttempts) {
      print(
        '❌ [Conductor] Máximo de intentos de reconexión alcanzado ($_maxReconnectAttempts)',
      );
      print('💡 [Conductor] El conductor deberá hacer login nuevamente');
      _isDriverReconnecting = false;
      _driverReconnectAttempts = 0;
      return;
    }

    _isDriverReconnecting = true;
    _driverReconnectAttempts++;

    // Backoff exponencial: 5s, 10s, 20s, 40s, 80s
    final delay = Duration(seconds: 5 * (1 << (_driverReconnectAttempts - 1)));
    print(
      '🔄 [Conductor] Programando reconexión #$_driverReconnectAttempts en ${delay.inSeconds}s...',
    );

    _driverReconnectTimer = Timer(delay, () async {
      // ✅ VERIFICAR que el conductorId no cambió (evita reconexión con sesión vieja)
      if (_conductorId != currentConductorId) {
        print('ℹ️ [Conductor] Sesión cambió, cancelando reconexión');
        _isDriverReconnecting = false;
        _driverReconnectAttempts = 0;
        return;
      }

      if (_isConnected) {
        print('✅ [Conductor] Ya conectado, cancelando reconexión');
        _isDriverReconnecting = false;
        _driverReconnectAttempts = 0;
        return;
      }

      if (_conductorId == null) {
        print('⚠️ [Conductor] No hay conductorId, cancelando reconexión');
        _isDriverReconnecting = false;
        _driverReconnectAttempts = 0;
        return;
      }

      print(
        '🔄 [Conductor] Intentando reconectar (intento $_driverReconnectAttempts/$_maxReconnectAttempts)...',
      );

      // Obtener token fresco
      var freshToken = await _getFreshDriverToken();

      // Si el token está expirado, intentar refresh
      if (freshToken == null || TokenValidator.isTokenExpired(freshToken)) {
        print('⚠️ [Conductor] Token expirado o nulo, intentando refresh...');
        try {
          final refresher = GetIt.instance<DriverRemoteDataSource>();
          final newToken = await refresher.refreshToken();

          if (newToken != null) {
            freshToken = newToken;
            print('✅ [Conductor] Token refrescado exitosamente');
          } else {
            print('❌ [Conductor] Falló el refresh del token');
          }
        } catch (e) {
          print('❌ [Conductor] Error en refresh: $e');
        }
      }

      // Verificar de nuevo si el token es válido
      if (freshToken != null && !TokenValidator.isTokenExpired(freshToken)) {
        _isDriverReconnecting = false; // Permitir nueva reconexión si falla
        final success = await connectDriver(_conductorId!, freshToken);

        if (success) {
          print('✅ [Conductor] Reconexión exitosa');
          _driverReconnectAttempts = 0;
        } else {
          print(
            '❌ [Conductor] Reconexión falló, se programará siguiente intento',
          );
        }
      } else {
        print('❌ [Conductor] No hay token válido disponible para reconectar');
        _isDriverReconnecting = false;
        // Programar siguiente intento de todos modos
        _scheduleDriverReconnect(currentConductorId);
      }
    });
  }

  /// �🔑 Obtener token fresco de pasajero desde SharedPreferences
  Future<String?> _getFreshPassengerToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('access_token');
      if (token != null && token.isNotEmpty) {
        print(
          '🔑 [WebSocket] Token fresco de pasajero obtenido: ${token.substring(0, 20)}...',
        );
        return token;
      } else {
        print('⚠️ [WebSocket] No hay token de pasajero en SharedPreferences');
        return null;
      }
    } catch (e) {
      print('❌ [WebSocket] Error obteniendo token fresco de pasajero: $e');
      return null;
    }
  }

  /// 🔑 Obtener token fresco de conductor desde SharedPreferences
  Future<String?> _getFreshDriverToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('driver_access_token');
      if (token != null && token.isNotEmpty) {
        print(
          '🔑 [WebSocket] Token fresco de conductor obtenido: ${token.substring(0, 20)}...',
        );
        return token;
      } else {
        print('⚠️ [WebSocket] No hay token de conductor en SharedPreferences');
        return null;
      }
    } catch (e) {
      print('❌ [WebSocket] Error obteniendo token fresco de conductor: $e');
      return null;
    }
  }

  /// 🧹 Limpiar completamente el estado anterior del WebSocketService
  Future<void> _cleanupPreviousState() async {
    print('🧹 Limpiando estado previo...');
    print(
      '🧹 Estado anterior: _token=${_token?.substring(0, 20)}..., _conductorId=$_conductorId, _pasajeroId=$_pasajeroId, _isConnected=$_isConnected',
    );

    // Limpiar tokens y IDs anteriores
    _token = null;
    _conductorId = null;
    _pasajeroId = null;
    _isConnected = false;

    // Limpiar lista de solicitudes
    _currentRequests.clear();
    _nearbyRequestsController.add(List.from(_currentRequests));

    // Desconectar socket si existe
    if (_socket != null) {
      try {
        print('🧹 Desconectando socket anterior...');
        _socket!.disconnect();
        _socket!.dispose();
      } catch (e) {
        print('⚠️ Error limpiando socket anterior: $e');
      }
      _socket = null;
    }

    // Limpiar también cualquier estado de SharedPreferences del otro tipo de usuario
    await _clearCrossUserContamination();

    print('✅ Estado anterior limpiado completamente');
  }

  /// 🧹 Limpiar contaminación cruzada entre pasajero y conductor
  Future<void> _clearCrossUserContamination() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // Verificar qué tokens existen actualmente
      final accessToken = prefs.getString('access_token');
      final driverAccessToken = prefs.getString('driver_access_token');
      final sessionCookies = prefs.getString('session_cookies');
      final driverSessionCookies = prefs.getString('driver_session_cookies');

      print('🧹 Tokens existentes en SharedPreferences:');
      print(
        '   access_token: ${accessToken?.substring(0, 20)}... (${accessToken != null ? 'EXISTE' : 'NO EXISTE'})',
      );
      print(
        '   driver_access_token: ${driverAccessToken?.substring(0, 20)}... (${driverAccessToken != null ? 'EXISTE' : 'NO EXISTE'})',
      );
      print(
        '   session_cookies: ${sessionCookies != null ? 'EXISTE' : 'NO EXISTE'}',
      );
      print(
        '   driver_session_cookies: ${driverSessionCookies != null ? 'EXISTE' : 'NO EXISTE'}',
      );
    } catch (e) {
      print('⚠️ Error verificando tokens en SharedPreferences: $e');
    }
  }
}
