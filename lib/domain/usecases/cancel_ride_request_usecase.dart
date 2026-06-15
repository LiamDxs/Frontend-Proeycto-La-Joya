// lib/domain/usecases/cancel_ride_request_usecase.dart
import 'dart:developer' as developer;
import '../repositories/ride_repository.dart';

/// Use case para cancelar un viaje específico por su ID
class CancelRideRequestUseCase {
  final RideRepository _repository;

  CancelRideRequestUseCase(this._repository);

  /// Cancela un viaje específico
  ///
  /// [rideId] - ID del viaje a cancelar
  ///
  /// Throws [Exception] si hay errores durante la cancelación
  Future<void> call(String rideId) async {
    try {
      developer.log(
        'Cancelando viaje específico: $rideId',
        name: 'CancelRideRequestUseCase',
      );

      await _repository.cancelRideRequest(rideId);

      developer.log(
        'Viaje cancelado exitosamente: $rideId',
        name: 'CancelRideRequestUseCase',
      );
    } catch (e) {
      developer.log(
        'Error cancelando viaje: $e',
        name: 'CancelRideRequestUseCase',
      );
      rethrow;
    }
  }
}
