import 'dart:async';
import 'dart:convert';
import 'package:socket_io_client/socket_io_client.dart' as IO;
import '../../core/network/api_endpoints.dart';
import '../models/ride_request_model.dart';

class WebSocketService {
  IO.Socket? _socket;
  bool _isConnected = false;
  String? _conductorId;
  String? _token;

  // ✅ Mantiene la lista de solicitudes actual
  List<RideRequestModel> _currentRequests = [];

  // --- STREAMCONTROLLERS PARA EVENTOS ---
  final _nearbyRequestsController =
      StreamController<List<RideRequestModel>>.broadcast();
  final _rideOfferAcceptedController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _rideCancelledController =
      StreamController<Map<String, dynamic>>.broadcast();

  // --- NUEVO STREAM CONTROLLER PARA PASAJERO ---
  final _priceAcceptedController =
      StreamController<Map<String, dynamic>>.broadcast();
  // --- FIN DE LA MODIFICACIÓN ---

  // --- STREAMS PÚBLICOS ---
  Stream<List<RideRequestModel>> get nearbyRequestsStream =>
      _nearbyRequestsController.stream;
  Stream<Map<String, dynamic>> get rideOfferAcceptedStream =>
      _rideOfferAcceptedController.stream;
  Stream<Map<String, dynamic>> get rideCancelledStream =>
      _rideCancelledController.stream;
  Stream<Map<String, dynamic>> get priceAcceptedStream =>
      _priceAcceptedController.stream;

  bool get isConnected => _isConnected;

  // --- NUEVO MÉTODO PARA CONECTAR PASAJERO ---
  Future<bool> connectPassenger(String userId, String token) async {
    try {
      // Desconectar conexión anterior si existe
      if (_socket != null) {
        print('🔌 [Pasajero] Desconectando socket anterior...');
        _socket!.disconnect();
        _socket!.dispose();
        _socket = null;
        _isConnected = false;
      }

      _token = token;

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
            .setAuth({'token': token, 'type': 'pasajero', 'id': userId})
            .setExtraHeaders({'ngrok-skip-browser-warning': 'true'})
            .build(),
      );

      _socket!.onConnect((_) {
        print('✅ [Pasajero] Socket.IO conectado exitosamente');
        _isConnected = true;
        _socket!.emit('auth', {
          'token': token,
          'userType': 'pasajero',
          'userId': userId,
        });
      });

      _socket!.onDisconnect((_) {
        print('💔 [Pasajero] Socket.IO desconectado');
        _isConnected = false;
      });

      _socket!.onConnectError((error) {
        print('❌ [Pasajero] Error conectando Socket.IO: $error');
        _isConnected = false;
      });

      _socket!.onError((error) {
        print('❌ [Pasajero] Error Socket.IO: $error');
      });

      _setupPassengerEvents(); // Configurar eventos para el pasajero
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
  // --- FIN DEL NUEVO MÉTODO ---

  /// 🔌 Conectar conductor al WebSocket usando Socket.IO
  Future<bool> connectDriver(String conductorId, String token) async {
    try {
      // Desconectar conexión anterior si existe
      if (_socket != null) {
        print('🔌 [Conductor] Desconectando socket anterior...');
        _socket!.disconnect();
        _socket!.dispose();
        _socket = null;
        _isConnected = false;
      }

      _conductorId = conductorId;
      _token = token;

      String serverUrl = ApiEndpoints.baseUrl;
      print('🔌 [Conductor] Conectando Socket.IO a: $serverUrl');
      print('🔑 [Conductor] Token recibido: ${token.substring(0, 30)}...');
      print('🔑 [Conductor] Token completo longitud: ${token.length}');
      print('👤 [Conductor] Conductor ID: $conductorId');

      _socket = IO.io(
        serverUrl,
        IO.OptionBuilder()
            .setTransports(['websocket', 'polling'])
            .enableAutoConnect()
            .enableReconnection()
            .setReconnectionAttempts(5)
            .setReconnectionDelay(3000)
            .setAuth({'token': token, 'type': 'conductor', 'id': conductorId})
            .setExtraHeaders({'ngrok-skip-browser-warning': 'true'})
            .build(),
      );

      _socket!.onConnect((_) {
        print('✅ [Conductor] Socket.IO conectado exitosamente');
        print(
          '🔑 [Conductor] Verificando token antes de auth: ${token.substring(0, 30)}...',
        );
        _isConnected = true;
        _socket!.emit('auth', {
          'token': token,
          'userType': 'conductor',
          'userId': conductorId,
        });
        print('📤 [Conductor] Evento auth enviado con userType: conductor');
      });

      _socket!.onDisconnect((_) {
        print('💔 [Conductor] Socket.IO desconectado');
        _isConnected = false;
        _handleDisconnection();
      });

      _socket!.onConnectError((error) {
        print('❌ [Conductor] Error conectando Socket.IO: $error');
        _isConnected = false;
      });

      _socket!.onError((error) {
        print('❌ [Conductor] Error Socket.IO: $error');
        _handleError(error);
      });

      _setupBusinessEvents();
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
        if (data is Map<String, dynamic> && data.containsKey('rides')) {
          final List<dynamic> ridesData = data['rides'];
          final rides =
              ridesData.map((d) => RideRequestModel.fromJson(d)).toList();

          // ✅ Reemplaza la lista actual y notifica
          _currentRequests = rides;
          _nearbyRequestsController.add(List.from(_currentRequests));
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

  // --- NUEVO MÉTODO PARA EVENTOS DEL PASAJERO ---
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

    _socket!.on('auth_success', (data) {
      print('✅ [Pasajero] Autenticación exitosa: $data');
    });

    _socket!.on('auth_error', (data) {
      print('❌ [Pasajero] Error de autenticación: $data');
    });
  }
  // --- FIN DEL NUEVO MÉTODO ---

  void _handleError(dynamic error) {
    print('❌ Error Socket.IO: $error');
    _isConnected = false;
  }

  void _handleDisconnection() {
    print('💔 Socket.IO desconectado');
    _isConnected = false;

    Future.delayed(const Duration(seconds: 3), () {
      if (!_isConnected && _conductorId != null && _token != null) {
        print('🔄 Intentando reconectar Socket.IO...');
        connectDriver(_conductorId!, _token!);
      }
    });
  }

  void sendLocationUpdate(double lat, double lng) {
    if (_socket != null && _isConnected) {
      _socket!.emit('location:update', {
        'conductorId': _conductorId,
        'lat': lat,
        'lng': lng,
        'timestamp': DateTime.now().toIso8601String(),
      });
      print('📤 Ubicación enviada: lat=$lat, lng=$lng');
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

  void dispose() {
    print('🔌 Desconectando y limpiando WebSocketService...');
    _isConnected = false;
    _conductorId = null;
    _token = null;

    // Cerrar los StreamControllers
    _nearbyRequestsController.close();
    _rideOfferAcceptedController.close();
    _rideCancelledController.close();
    _priceAcceptedController.close(); // <-- Añadir esto

    _socket?.disconnect();
    _socket?.dispose();
    _socket = null;
  }

  Map<String, dynamic> getConnectionStats() {
    return {
      'is_connected': _isConnected,
      'conductor_id': _conductorId,
      'has_token': _token != null,
      'socket_connected': _socket?.connected ?? false,
      'timestamp': DateTime.now().toIso8601String(),
    };
  }
}
