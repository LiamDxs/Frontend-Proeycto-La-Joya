// lib/presentation/modules/auth/Driver/viewmodels/driver_home_viewmodel.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import 'package:joya_express/presentation/providers/socket_provider.dart';
import 'package:joya_express/domain/repositories/driver_repository.dart';
import 'package:joya_express/core/di/service_locator.dart';
import 'package:joya_express/presentation/modules/auth/Driver/viewmodels/driver_auth_viewmodel.dart';
import 'package:provider/provider.dart' as legacy_provider;

// Provider para el ViewModel del conductor
final driverHomeViewModelProvider = ChangeNotifierProvider.autoDispose((ref) {
  return DriverHomeViewModel(ref);
});

class DriverHomeViewModel extends ChangeNotifier with WidgetsBindingObserver {
  final Ref _ref;
  late final DriverRepository _driverRepository;

  // Estado del conductor
  bool _disponible = false;
  String? _error;
  Timer? _pingTimer;
  Timer? _locationTimer;
  Position? _currentPosition;
  String? _conductorId;
  String? _token;

  // Getters
  bool get disponible => _disponible;
  String? get error => _error;
  Position? get currentPosition => _currentPosition;

  // Constructor
  DriverHomeViewModel(this._ref) {
    _driverRepository = sl<DriverRepository>();
    WidgetsBinding.instance.addObserver(this);
  }

  /// 🚀 Inicializar conductor con WebSocket
  Future<void> init(String conductorId, String token) async {
    print('🚀 Inicializando DriverHomeViewModel...');

    try {
      _conductorId = conductorId;
      _token = token;
      // 1. Inicializar ubicación GPS
      await _initializeLocation();

      // 2. Conectar WebSocket usando el provider
      final socketService = _ref.read(socketServiceProvider);
      final connected = await socketService.connectDriver(conductorId, token);

      if (connected) {
        print('✅ WebSocket conectado a través del servicio.');

        // 3. Configurar ping para mantener conexión
        _pingTimer = Timer.periodic(const Duration(seconds: 30), (_) {
          socketService.ping();
        });

        // ✅ SINCRONIZAR con el estado real de la BD
        await _checkCurrentAvailabilityStatus();
        _error = null;
        print(
          '📋 Conductor conectado. Estado sincronizado desde BD: $_disponible',
        );
      } else {
        print('❌ Error conectando WebSocket.');
        _error = 'No se pudo conectar al servidor en tiempo real.';
        _disponible = false;
      }
    } catch (e) {
      print('❌ Error en init: $e');
      _error = 'Error de inicialización: $e';
      _disponible = false;
    }

    notifyListeners();
  }

  /// 🔍 Verificar estado actual de disponibilidad en el backend
  Future<void> _checkCurrentAvailabilityStatus() async {
    try {
      print('🔍 Verificando estado actual de disponibilidad en backend...');

      // Obtener perfil del conductor que incluye el estado de disponibilidad
      final profile = await _driverRepository.getProfile();

      // Actualizar estado local con el estado real del backend
      _disponible = profile.disponible;

      print('📋 Estado de disponibilidad desde backend: $_disponible');

      if (_disponible) {
        print(
          '✅ Conductor ya estaba disponible, iniciando actualizaciones de ubicación...',
        );
        await _startLocationUpdates();
      }

      // ✅ SINCRONIZAR con el drawer
      _syncWithDriverAuth(_disponible, null);
      notifyListeners();
    } catch (e) {
      print('⚠️ Error verificando estado de disponibilidad: $e');
      // No es crítico, mantener estado local
    }
  }

  /// 📍 Inicializar ubicación GPS
  Future<void> _initializeLocation() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        throw Exception('Los servicios de ubicación están deshabilitados.');
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          throw Exception('Los permisos de ubicación fueron denegados.');
        }
      }

      if (permission == LocationPermission.deniedForever) {
        throw Exception(
          'Los permisos de ubicación fueron denegados permanentemente.',
        );
      }

      _currentPosition = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      if (_currentPosition != null) {
        print(
          '📍 Ubicación inicial: ${_currentPosition!.latitude}, ${_currentPosition!.longitude}',
        );
      }
    } catch (e) {
      print('❌ Error obteniendo ubicación inicial: $e');
      rethrow;
    }
  }

  /// 🔄 Cambiar disponibilidad del conductor
  Future<void> setDisponible(bool value, {BuildContext? context}) async {
    try {
      print('🔄 Cambiando disponibilidad a: $value');

      // 1. Obtener ubicación actual SIEMPRE si se está activando
      double? lat, lng;
      if (value) {
        if (_currentPosition != null) {
          lat = _currentPosition!.latitude;
          lng = _currentPosition!.longitude;
          print('📍 Usando ubicación guardada: $lat, $lng');
        } else {
          // Obtener ubicación fresca si no tenemos una guardada
          print('📍 Obteniendo ubicación fresca...');
          try {
            final position = await Geolocator.getCurrentPosition(
              desiredAccuracy: LocationAccuracy.high,
            );
            lat = position.latitude;
            lng = position.longitude;
            _currentPosition = position;
            print('📍 Ubicación fresca obtenida: $lat, $lng');
          } catch (e) {
            print('❌ Error obteniendo ubicación: $e');
            throw Exception('No se pudo obtener la ubicación. Activa el GPS.');
          }
        }

        if (lat == null || lng == null) {
          throw Exception('Ubicación requerida para activar disponibilidad');
        }

        print('📤 Enviando al backend: disponible=$value, lat=$lat, lng=$lng');
      }

      // 2. Notificar al backend PRIMERO
      await _driverRepository.setAvailability(value, lat: lat, lng: lng);
      print('✅ Disponibilidad actualizada en backend: $value');

      // 3. Actualizar estado local
      _disponible = value;
      notifyListeners();

      // 4. Sincronizar con DriverAuthViewModel para actualizar el drawer
      _syncWithDriverAuth(value, context);

      // 4. Manejar actualizaciones de ubicación y WebSocket
      if (_disponible) {
        // 🔌 RECONECTAR WEBSOCKET SI NO ESTÁ CONECTADO
        final socketService = _ref.read(socketServiceProvider);
        if (!socketService.isConnected) {
          print('🔌 Conductor disponible - Reconectando WebSocket...');
          try {
            // ✅ OPTIMIZACIÓN: Usar variables ya almacenadas
            if (_conductorId != null && _token != null) {
              final connected = await socketService.connectDriver(
                _conductorId!,
                _token!,
              );
              if (connected) {
                print('✅ WebSocket reconectado exitosamente');
              } else {
                print('❌ Error reconectando WebSocket');
                _error = 'No se pudo conectar al servidor en tiempo real.';
              }
            } else {
              print('❌ No se pudo reconectar - faltan datos de autenticación');
              _error = 'Datos de autenticación no disponibles.';
            }
          } catch (e) {
            print('❌ Error reconectando WebSocket: $e');
            _error = 'Error de conexión: $e';
          }
        } else {
          print('🔌 Conductor disponible - WebSocket ya está conectado');
        }

        await _startLocationUpdates();
        print(
          '✅ Conductor disponible - Actualizaciones de ubicación iniciadas',
        );
      } else {
        _stopLocationUpdates();
        print(
          '⏹️ Conductor no disponible - Actualizaciones de ubicación detenidas',
        );

        // 🔌 DESCONECTAR WEBSOCKET CUANDO ESTÁ OCUPADO
        print('🔌 Conductor ocupado - Desconectando WebSocket...');
        final socketService = _ref.read(socketServiceProvider);
        try {
          await socketService.disconnect();
          print('✅ WebSocket desconectado exitosamente (modo ocupado)');
        } catch (e) {
          print('❌ Error desconectando WebSocket: $e');
        }
      }
    } catch (e) {
      print('❌ Error cambiando disponibilidad: $e');
      _error = 'Error cambiando disponibilidad: $e';
      notifyListeners();
      rethrow;
    }
  }

  /// 🔄 Sincronizar disponibilidad con DriverAuthViewModel
  void _syncWithDriverAuth(bool disponible, BuildContext? context) {
    try {
      if (context != null) {
        // Usar Provider si tenemos contexto
        final driverAuthViewModel = legacy_provider
            .Provider.of<DriverAuthViewModel>(context, listen: false);
        driverAuthViewModel.syncAvailabilityFromHome(disponible);
      } else {
        // Usar service locator como fallback
        try {
          final driverAuthViewModel = sl<DriverAuthViewModel>();
          driverAuthViewModel.syncAvailabilityFromHome(disponible);
        } catch (e) {
          print('⚠️ DriverAuthViewModel no disponible en service locator: $e');
        }
      }
      print('✅ Estado sincronizado con drawer: $disponible');
    } catch (e) {
      print('⚠️ Error sincronizando con DriverAuthViewModel: $e');
      // No es crítico, continuar sin sincronización
    }
  }

  /// 📍 Iniciar actualizaciones automáticas de ubicación
  Future<void> _startLocationUpdates() async {
    _locationTimer?.cancel();

    _locationTimer = Timer.periodic(const Duration(seconds: 5), (_) async {
      try {
        final position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high,
        );

        _currentPosition = position;

        // ✅ Enviar ping de ubicación vía WebSocket para mantener Redis actualizado
        final socketService = _ref.read(socketServiceProvider);
        if (socketService.isConnected) {
          socketService.sendDriverLocationPing(
            lat: position.latitude,
            lng: position.longitude,
          );
        }

        notifyListeners();
      } catch (e) {
        print('❌ Error actualizando ubicación: $e');
      }
    });
  }

  /// ⏹️ Detener actualizaciones de ubicación
  void _stopLocationUpdates() {
    _locationTimer?.cancel();
    _locationTimer = null;
  }

  /// 💰 Hacer oferta a una solicitud
  Future<bool> makeOffer({
    required String rideId,
    required double tarifa,
    required int tiempoEstimado,
    String? mensaje,
  }) async {
    try {
      final socketService = _ref.read(socketServiceProvider);

      if (socketService.isConnected) {
        socketService.sendRideOffer(
          rideId: rideId,
          tarifa: tarifa,
          tiempoEstimado: tiempoEstimado,
          mensaje: mensaje,
        );

        print('💰 Oferta enviada para viaje: $rideId');
        return true;
      } else {
        print('❌ WebSocket no conectado, no se puede enviar oferta');
        return false;
      }
    } catch (e) {
      print('❌ Error enviando oferta: $e');
      return false;
    }
  }

  /// 📝 Actualizar solo la BD a ocupado (sin tocar WebSocket)
  Future<void> setOcupadoSilently() async {
    try {
      print('📝 Actualizando BD a ocupado silenciosamente...');
      await _driverRepository.setAvailability(false);
      _disponible = false;
      notifyListeners();
      print('✅ BD actualizada a ocupado silenciosamente');
    } catch (e) {
      print('❌ Error actualizando BD silenciosamente: $e');
    }
  }

  /// 📱 Manejo del ciclo de vida de la app
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_disponible) return; // Solo importa si está disponible

    final socketService = _ref.read(socketServiceProvider);

    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
        // App fue a background — NO cambiar disponibilidad
        // Notificar al backend para que no haga cleanup agresivo
        print('📱⬇️ App en background - manteniendo disponibilidad');
        socketService.sendAppBackground();
        break;

      case AppLifecycleState.resumed:
        // App volvió a foreground — cancelar cualquier countdown
        print('📱⬆️ App en foreground - cancelando countdown');
        socketService.sendAppForeground();
        // Reiniciar timer de ubicación si estaba disponible
        _startLocationUpdates();
        break;

      case AppLifecycleState.detached:
        // App fue terminada/killed — desactivar inmediatamente
        print('📱❌ App terminada - desactivando disponibilidad');
        socketService.sendAppTerminated();
        break;

      case AppLifecycleState.inactive:
        // App está inactiva
        break;
    }
  }

  /// 🧹 Limpiar recursos
  @override
  void dispose() {
    print('🧹 Disposing DriverHomeViewModel');
    WidgetsBinding.instance.removeObserver(this);
    _locationTimer?.cancel();
    _pingTimer?.cancel();
    super.dispose();
  }
}
