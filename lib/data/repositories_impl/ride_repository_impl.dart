import 'package:joya_express/core/network/api_exceptions.dart';
import 'package:joya_express/domain/entities/ride_request_entity.dart';
import 'package:joya_express/domain/repositories/ride_repository.dart';
import 'package:joya_express/data/models/ride_request_model.dart';
import 'dart:developer' as developer;
import 'package:joya_express/data/datasources/ride_remote_datasource.dart';

class RideRepositoryImpl implements RideRepository {
  final RideRemoteDataSource _remoteDataSource;
  // Constructor que recibe una instancia de RideRemoteDataSource
  RideRepositoryImpl({required RideRemoteDataSource remoteDataSource})
    : _remoteDataSource = remoteDataSource;

  @override
  Future<RideRequest> createRideRequest(RideRequest request) async {
    try {
      developer.log(
        '🔄 Creando solicitud de viaje en el repositorio...',
        name: 'RideRepositoryImpl',
      );
      // Convierte la entidad del dominio a modelo de datos
      // Esto es necesario porque el datasource trabaja con modelos, no entidades
      final rideModel = RideRequestModel(
        origenLat: request.origenLat,
        origenLng: request.origenLng,
        destinoLat: request.destinoLat,
        destinoLng: request.destinoLng,
        origenDireccion: request.origenDireccion,
        destinoDireccion: request.destinoDireccion,
        precioSugerido: request.precioSugerido,
        notas: request.notas,
        metodoPagoPreferido: request.metodoPagoPreferido,
      );
      // Delega la operación al datasource remoto y retorna el resultado
      // El resultado ya es un RideModel, que es también un RideRequestEntity
      final result = await _remoteDataSource.createRideRequest(rideModel);
      developer.log(
        '✅ Solicitud de viaje creada exitosamente en el repositorio',
        name: 'RideRepositoryImpl',
      );
      return result;
    } on ApiException catch (e) {
      developer.log(
        '❌ Error en el repositorio: ${e.message}',
        name: 'RideRepositoryImpl',
      );
      rethrow;
    }
  }

  @override
  Future<RideRequest> getRideRequest(String id) async {
    try {
      developer.log(
        '🔍 Obteniendo detalles del viaje $id en el repositorio...',
        name: 'RideRepositoryImpl',
      );

      final result = await _remoteDataSource.getRideRequest(id);
      developer.log(
        '✅ Detalles del viaje obtenidos exitosamente en el repositorio',
        name: 'RideRepositoryImpl',
      );
      return result;
    } on ApiException catch (e) {
      developer.log(
        '❌ Error al obtener detalles del viaje: ${e.message}',
        name: 'RideRepositoryImpl',
      );
      rethrow;
    }
  }

  @override
  Future<List<RideRequest>> getActiveRideRequests() async {
    try {
      developer.log(
        '📋 Obteniendo viajes activos en el repositorio...',
        name: 'RideRepositoryImpl',
      );

      final result = await _remoteDataSource.getActiveRideRequests();
      developer.log(
        '✅ ${result.length} viajes activos obtenidos en el repositorio',
        name: 'RideRepositoryImpl',
      );
      return result;
    } on ApiException catch (e) {
      developer.log(
        '❌ Error al obtener viajes activos: ${e.message}',
        name: 'RideRepositoryImpl',
      );
      rethrow;
    }
  }

  @override
  Future<void> cancelRideRequest(String id) async {
    try {
      developer.log(
        '❌ Cancelando viaje $id en el repositorio...',
        name: 'RideRepositoryImpl',
      );

      await _remoteDataSource.cancelRideRequest(id);
      developer.log(
        '✅ Viaje cancelado exitosamente en el repositorio',
        name: 'RideRepositoryImpl',
      );
    } on ApiException catch (e) {
      developer.log(
        '❌ Error al cancelar viaje: ${e.message}',
        name: 'RideRepositoryImpl',
      );
      rethrow;
    }
  }

  @override
  Future<void> cancelAndDeleteActiveSearch() async {
    try {
      developer.log(
        '🗑️ Cancelando y eliminando búsqueda activa en el repositorio...',
        name: 'RideRepositoryImpl',
      );

      await _remoteDataSource.cancelAndDeleteActiveSearch();
      developer.log(
        '✅ Búsqueda activa eliminada exitosamente en el repositorio',
        name: 'RideRepositoryImpl',
      );
    } on ApiException catch (e) {
      developer.log(
        '❌ Error al eliminar búsqueda activa: ${e.message}',
        name: 'RideRepositoryImpl',
      );
      rethrow;
    }
  }

  @override
  Future<Map<String, dynamic>> makeDriverOffer({
    required String rideId,
    required double tarifaPropuesta,
    String? mensaje,
  }) async {
    try {
      developer.log(
        '💰 Enviando oferta del conductor en el repositorio...',
        name: 'RideRepositoryImpl',
      );

      final result = await _remoteDataSource.makeDriverOffer(
        rideId: rideId,
        tarifaPropuesta: tarifaPropuesta,
        mensaje: mensaje,
      );

      developer.log(
        '✅ Oferta enviada exitosamente en el repositorio',
        name: 'RideRepositoryImpl',
      );
      return result;
    } on ApiException catch (e) {
      developer.log(
        '❌ Error al enviar oferta: ${e.message}',
        name: 'RideRepositoryImpl',
      );
      rethrow;
    }
  }

  @override
  Future<Map<String, dynamic>> acceptOriginalPrice({
    required String rideId,
    String? mensaje,
  }) async {
    try {
      developer.log(
        '✅ Aceptando precio original en el repositorio...',
        name: 'RideRepositoryImpl',
      );

      final result = await _remoteDataSource.acceptOriginalPrice(
        rideId: rideId,
        mensaje: mensaje,
      );

      developer.log(
        '✅ Precio original aceptado exitosamente en el repositorio',
        name: 'RideRepositoryImpl',
      );
      return result;
    } on ApiException catch (e) {
      developer.log(
        '❌ Error al aceptar precio original: ${e.message}',
        name: 'RideRepositoryImpl',
      );
      rethrow;
    }
  }

  @override
  Future<Map<String, dynamic>> createDriverCounterOffer({
    required String offerId,
    required double nuevaTarifa,
    String? mensaje,
  }) async {
    try {
      developer.log(
        '🔄 Creando contraoferta del conductor en el repositorio...',
        name: 'RideRepositoryImpl',
      );

      final result = await _remoteDataSource.createDriverCounterOffer(
        offerId: offerId,
        nuevaTarifa: nuevaTarifa,
        mensaje: mensaje,
      );

      developer.log(
        '✅ Contraoferta creada exitosamente en el repositorio',
        name: 'RideRepositoryImpl',
      );
      return result;
    } on ApiException catch (e) {
      developer.log(
        '❌ Error al crear contraoferta: ${e.message}',
        name: 'RideRepositoryImpl',
      );
      rethrow;
    }
  }

  @override
  Future<Map<String, dynamic>> acceptDriverOffer({
    required String offerId,
    required String rideId,
  }) async {
    try {
      developer.log(
        '🟢 Aceptando oferta del conductor en el repositorio...',
        name: 'RideRepositoryImpl',
      );

      final result = await _remoteDataSource.acceptDriverOffer(
        offerId: offerId,
        rideId: rideId,
      );

      developer.log(
        '✅ Oferta aceptada exitosamente en el repositorio',
        name: 'RideRepositoryImpl',
      );

      return result;
    } on ApiException catch (e) {
      developer.log(
        '❌ Error al aceptar oferta: ${e.message}',
        name: 'RideRepositoryImpl',
      );
      rethrow;
    }
  }

  @override
  Future<Map<String, dynamic>> rejectDriverOffer({
    required String offerId,
    required String rideId,
  }) async {
    try {
      developer.log(
        '🔴 Rechazando oferta del conductor en el repositorio...',
        name: 'RideRepositoryImpl',
      );

      final result = await _remoteDataSource.rejectDriverOffer(
        offerId: offerId,
        rideId: rideId,
      );

      developer.log(
        '✅ Oferta rechazada exitosamente en el repositorio',
        name: 'RideRepositoryImpl',
      );

      return result;
    } on ApiException catch (e) {
      developer.log(
        '❌ Error al rechazar oferta: ${e.message}',
        name: 'RideRepositoryImpl',
      );
      rethrow;
    }
  }

  @override
  Future<void> acceptCounterOffer(String offerId) async {
    // Implementación pendiente
    throw UnimplementedError();
  }

  @override
  Future<void> rejectCounterOffer(String offerId) async {
    // Implementación pendiente
    throw UnimplementedError();
  }

  // --- Métodos de Navegación ---

  @override
  Future<void> notifyDriverArrived(String rideId) async {
    try {
      await _remoteDataSource.notifyDriverArrived(rideId);
    } on ApiException {
      rethrow;
    }
  }

  @override
  Future<void> startTrip(String rideId) async {
    try {
      await _remoteDataSource.startTrip(rideId);
    } on ApiException {
      rethrow;
    }
  }

  @override
  Future<Map<String, dynamic>> completeTrip(String rideId) async {
    try {
      final result = await _remoteDataSource.completeTrip(rideId);
      return result;
    } on ApiException {
      rethrow;
    }
  }

  @override
  Future<void> notifyPassengerArrived(String rideId) async {
    try {
      await _remoteDataSource.notifyPassengerArrived(rideId);
    } on ApiException {
      rethrow;
    }
  }
}
