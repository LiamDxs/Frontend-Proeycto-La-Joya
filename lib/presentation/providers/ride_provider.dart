import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// SOLUCIÓN 1: Asegurarse de que esta importación exista y sea correcta.
import 'package:joya_express/domain/entities/ride_request_entity.dart';
import 'package:joya_express/domain/usecases/create_ride_request_usecase.dart';
import 'package:joya_express/domain/usecases/cancel_and_delete_active_search_usecase.dart';
import 'dart:developer' as developer;
import 'package:joya_express/core/utils/error_message_helper.dart';
import 'socket_provider.dart'; // Importamos los providers del socket

// --- PLACEHOLDERS PARA CORREGIR ERRORES ---
// Estos providers se implementarán correctamente en sus propios archivos.

final createRideRequestUseCaseProvider = Provider<CreateRideRequestUseCase>((ref) {
  throw UnimplementedError('Implementar createRideRequestUseCaseProvider');
});

final cancelAndDeleteActiveSearchUseCaseProvider = Provider<CancelAndDeleteActiveSearchUseCase>((ref) {
  throw UnimplementedError('Implementar cancelAndDeleteActiveSearchUseCaseProvider');
});

// --- PROVIDER PRINCIPAL ---

final rideProvider = ChangeNotifierProvider.autoDispose((ref) {
  final createRideUseCase = ref.watch(createRideRequestUseCaseProvider);
  final cancelRideUseCase = ref.watch(cancelAndDeleteActiveSearchUseCaseProvider);

  // Esta línea ya no dará error.
  final provider = RideProvider(createRideUseCase, cancelRideUseCase, ref);
  return provider;
});

class RideProvider extends ChangeNotifier {
  final CreateRideRequestUseCase _createRideRequestUseCase;
  final CancelAndDeleteActiveSearchUseCase _cancelAndDeleteActiveSearchUseCase;
  // SOLUCIÓN 2: Cambiar el tipo de 'AutoDisposeChangeNotifierProviderRef' a 'Ref'.
  final Ref _ref;

  RideRequest? _currentRide;
  List<RideRequest> _activeRides = [];
  bool _isLoading = false;
  String? _error;

  RideProvider(
    this._createRideRequestUseCase,
    this._cancelAndDeleteActiveSearchUseCase,
    this._ref, // El constructor ahora acepta el tipo 'Ref' más genérico.
  ) {
    _listenToRideUpdates();
  }

  void _listenToRideUpdates() {
    _ref.listen<AsyncValue<Map<String, dynamic>>>(rideOfferAcceptedProvider, (previous, next) {
      final data = next.value;
      if (data != null) {
        if (_currentRide != null && _currentRide!.id == data['rideId']) {
          developer.log('✅ ¡Nuestro viaje fue aceptado por un conductor!', name: 'RideProvider');
          notifyListeners();
        }
      }
    });
  }

  // Getters
  RideRequest? get currentRide => _currentRide;
  List<RideRequest> get activeRides => _activeRides;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<bool> createRideRequest(RideRequest request) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      developer.log('🚗 Iniciando creación de solicitud de viaje...', name: 'RideProvider');

      _currentRide = await _createRideRequestUseCase(request);
      _activeRides.add(_currentRide!);

      developer.log('✅ Solicitud de viaje creada exitosamente', name: 'RideProvider');

      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _isLoading = false;
      _error = ErrorMessageHelper.getUserFriendlyMessage(e);
      developer.log('❌ Error al crear solicitud de viaje: $e', name: 'RideProvider');
      notifyListeners();
      return false;
    }
  }

  void clearState() {
    _currentRide = null;
    _error = null;
    notifyListeners();
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }

  Future<bool> cancelAndDeleteActiveSearch() async {
    try {
      developer.log('🗑️ Cancelando y eliminando búsqueda activa...', name: 'RideProvider');

      await _cancelAndDeleteActiveSearchUseCase();

      _currentRide = null;
      _activeRides.clear();
      _error = null;

      developer.log('✅ Búsqueda activa eliminada exitosamente', name: 'RideProvider');

      notifyListeners();
      return true;
    } catch (e) {
      _error = ErrorMessageHelper.getUserFriendlyMessage(e);
      developer.log('❌ Error al eliminar búsqueda activa: $e', name: 'RideProvider');
      notifyListeners();
      return false;
    }
  }
}