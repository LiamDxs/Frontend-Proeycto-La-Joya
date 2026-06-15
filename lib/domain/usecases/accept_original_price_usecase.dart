import 'package:joya_express/domain/repositories/ride_repository.dart';
import 'dart:developer' as developer;

/// Caso de uso que encapsula la lógica de negocio para que el conductor
/// acepte el precio original sugerido por el pasajero sin ofertar
class AcceptOriginalPriceUseCase {
  final RideRepository _repository;

  /// Constructor que recibe el repositorio por inyección de dependencia
  AcceptOriginalPriceUseCase(this._repository);

  /// Método que ejecuta el caso de uso
  /// Acepta el precio original sin crear una oferta personalizada
  /// Parámetros:
  /// - rideId: ID del viaje a aceptar
  /// - mensaje: Mensaje opcional del conductor
  /// Retorna: Future<Map<String, dynamic>> con la respuesta del servidor
  /// Lanza excepciones si hay errores de red o del servidor
  Future<Map<String, dynamic>> call({
    required String rideId,
    String? mensaje,
  }) async {
    try {
      developer.log(
        '✅ Ejecutando caso de uso: Aceptar precio original',
        name: 'AcceptOriginalPriceUseCase',
      );

      developer.log(
        '📋 Parámetros: rideId=$rideId, mensaje=${mensaje ?? "sin mensaje"}',
        name: 'AcceptOriginalPriceUseCase',
      );

      // Delegar la operación al repositorio
      final result = await _repository.acceptOriginalPrice(
        rideId: rideId,
        mensaje: mensaje,
      );

      developer.log(
        '✅ Caso de uso completado exitosamente - Precio original aceptado',
        name: 'AcceptOriginalPriceUseCase',
      );

      return result;
    } catch (e) {
      developer.log(
        '❌ Error en caso de uso: $e',
        name: 'AcceptOriginalPriceUseCase',
      );
      rethrow;
    }
  }
}
