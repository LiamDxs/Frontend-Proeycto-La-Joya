// lib/presentation/providers/ride_provider_legacy.dart
import 'package:flutter/foundation.dart';
import 'package:joya_express/domain/entities/ride_request_entity.dart';
import 'package:joya_express/domain/usecases/create_ride_request_usecase.dart';
import 'package:joya_express/domain/usecases/cancel_and_delete_active_search_usecase.dart';
import 'package:joya_express/domain/usecases/cancel_ride_request_usecase.dart';

/// Versión legacy de RideProvider que funciona con Provider (no Riverpod)
/// Esta clase se usa para mantener compatibilidad con el sistema de inyección GetIt
class RideProviderLegacy extends ChangeNotifier {
  final CreateRideRequestUseCase _createRideRequestUseCase;
  final CancelAndDeleteActiveSearchUseCase _cancelAndDeleteActiveSearchUseCase;
  final CancelRideRequestUseCase _cancelRideRequestUseCase;

  RideRequest? _currentRide;
  List<RideRequest> _activeRides = [];
  bool _isLoading = false;
  String? _error;

  RideProviderLegacy(
    this._createRideRequestUseCase,
    this._cancelAndDeleteActiveSearchUseCase,
    this._cancelRideRequestUseCase,
  );

  // Getters
  RideRequest? get currentRide => _currentRide;
  List<RideRequest> get activeRides => _activeRides;
  bool get isLoading => _isLoading;
  String? get error => _error;

  // Crear solicitud de viaje
  Future<void> createRideRequest({
    required String origen,
    required String destino,
    required double origenLat,
    required double origenLng,
    required double destinoLat,
    required double destinoLng,
    String? notas,
    double? precioUsuario,
    String? metodoPago,
  }) async {
    try {
      _setLoading(true);
      _clearError();

      // Normalizar el método de pago para compatibilidad con el backend
      String selectedMethod = metodoPago ?? 'efectivo';
      if (selectedMethod.toLowerCase() == 'plin') {
        selectedMethod = 'transferencia';
      }

      // Crear objeto RideRequest
      final request = RideRequest(
        id: null, // Se generará en el backend
        origenLat: origenLat,
        origenLng: origenLng,
        destinoLat: destinoLat,
        destinoLng: destinoLng,
        origenDireccion: origen,
        destinoDireccion: destino,
        precioSugerido: precioUsuario, // Usar el precio del usuario
        notas: notas,
        metodoPagoPreferido:
            selectedMethod, // Usar método seleccionado o por defecto
        estado: 'pendiente',
        fechaCreacion: DateTime.now(),
      );

      final ride = await _createRideRequestUseCase(request);

      _currentRide = ride;
      _activeRides.add(ride);

      print('✅ Solicitud de viaje creada: ${ride.id}');
    } catch (e) {
      _setError('Error creando solicitud: $e');
      print('❌ Error creando solicitud: $e');
    } finally {
      _setLoading(false);
    }
  }

  // Cancelar solicitud activa
  Future<void> cancelActiveSearch() async {
    try {
      _setLoading(true);
      _clearError();

      if (_currentRide != null && _currentRide!.id != null) {
        // ✅ Cancelar el viaje específico por su ID
        print('❌ Cancelando viaje específico: ${_currentRide!.id}');
        await _cancelRideRequestUseCase(_currentRide!.id!);

        // Limpiar el viaje actual de la memoria
        _activeRides.removeWhere((ride) => ride.id == _currentRide!.id);
        _currentRide = null;

        print('✅ Viaje cancelado exitosamente');
      } else {
        // ✅ Fallback: usar cancelación general si no hay ID específico
        print('⚠️ No hay viaje específico, usando cancelación general');
        await _cancelAndDeleteActiveSearchUseCase();
      }
    } catch (e) {
      _setError('Error cancelando búsqueda: $e');
      print('❌ Error cancelando búsqueda: $e');
    } finally {
      _setLoading(false);
    }
  }

  // Limpiar estado
  void clearCurrentRide() {
    _currentRide = null;
    _clearError();
    notifyListeners();
  }

  // Métodos privados para gestión de estado
  void _setLoading(bool loading) {
    _isLoading = loading;
    notifyListeners();
  }

  void _setError(String error) {
    _error = error;
    notifyListeners();
  }

  void _clearError() {
    _error = null;
    notifyListeners();
  }

  @override
  void dispose() {
    // Limpiar recursos si es necesario
    super.dispose();
  }
}
