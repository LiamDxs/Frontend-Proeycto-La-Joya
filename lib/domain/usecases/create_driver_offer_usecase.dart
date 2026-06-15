import 'package:joya_express/domain/repositories/ride_repository.dart';
import 'dart:developer' as developer;

/// Caso de uso que encapsula la lógica de negocio para que el conductor
/// cree una oferta personalizada para una solicitud de viaje
class CreateDriverOfferUseCase {
  final RideRepository _repository;

  /// Constructor que recibe el repositorio por inyección de dependencia
  CreateDriverOfferUseCase(this._repository);

  /// Método que ejecuta el caso de uso
  /// Crea una oferta personalizada del conductor
  /// Parámetros:
  /// - rideId: ID del viaje para el cual hacer la oferta
  /// - tarifaPropuesta: Precio propuesto por el conductor
  /// - mensaje: Mensaje opcional del conductor
  /// Retorna: Future<Map<String, dynamic>> con la respuesta del servidor
  /// Lanza excepciones si hay errores de red o del servidor
  Future<Map<String, dynamic>> call({
    required String rideId,
    required double tarifaPropuesta,
    String? mensaje,
  }) async {
    try {
      developer.log(
        '💰 Ejecutando caso de uso: Crear oferta del conductor',
        name: 'CreateDriverOfferUseCase',
      );

      developer.log(
        '📋 Parámetros: rideId=$rideId, tarifa=$tarifaPropuesta, mensaje=${mensaje ?? "sin mensaje"}',
        name: 'CreateDriverOfferUseCase',
      );

      // Delegar la operación al repositorio
      final result = await _repository.makeDriverOffer(
        rideId: rideId,
        tarifaPropuesta: tarifaPropuesta,
        mensaje: mensaje,
      );

      developer.log(
        '✅ Caso de uso completado exitosamente - Oferta creada',
        name: 'CreateDriverOfferUseCase',
      );

      return result;
    } catch (e) {
      developer.log(
        '❌ Error en caso de uso: $e',
        name: 'CreateDriverOfferUseCase',
      );
      rethrow;
    }
  }
}
