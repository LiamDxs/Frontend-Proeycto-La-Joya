import 'package:joya_express/core/network/api_client.dart';
import 'package:joya_express/core/network/api_endpoints.dart';
import 'package:joya_express/core/network/api_exceptions.dart';
import 'package:joya_express/data/models/ride_request_model.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:developer' as developer;
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../services/passenger_session_service.dart';

/// Servicio encargado de gestionar todas las operaciones relacionadas con viajes
class RideRemoteDataSource {
  final ApiClient _apiClient;

  RideRemoteDataSource({required ApiClient apiClient}) : _apiClient = apiClient;

  /// Crea una nueva solicitud de viaje
  Future<RideRequestModel> createRideRequest(RideRequestModel request) async {
    try {
      developer.log(
        '🚗 Creando solicitud de viaje...',
        name: 'RideRemoteDataSource',
      );

      final response = await _apiClient.post(
        ApiEndpoints.createRide,
        request.toJson(),
      );

      developer.log(
        '✅ Solicitud de viaje creada exitosamente',
        name: 'RideRemoteDataSource',
      );
      return RideRequestModel.fromJson(response['data']);
    } on AuthException catch (e) {
      developer.log(
        '🔑 Error de autenticación: ${e.message}',
        name: 'RideRemoteDataSource',
      );
      await _refreshToken();
      return createRideRequest(request);
    } on ValidationException catch (e) {
      developer.log(
        '❌ Error de validación: ${e.message}',
        name: 'RideRemoteDataSource',
      );
      rethrow;
    } on ServerException catch (e) {
      developer.log(
        '🔥 Error del servidor: ${e.message}',
        name: 'RideRemoteDataSource',
      );
      rethrow;
    } catch (e) {
      developer.log('❌ Error inesperado: $e', name: 'RideRemoteDataSource');
      rethrow;
    }
  }

  /// Obtiene los detalles de un viaje específico
  Future<RideRequestModel> getRideRequest(String id) async {
    try {
      developer.log(
        '🔍 Obteniendo detalles del viaje $id...',
        name: 'RideRemoteDataSource',
      );

      final response = await _apiClient.get('${ApiEndpoints.getRide}$id');

      developer.log(
        '✅ Detalles del viaje obtenidos exitosamente',
        name: 'RideRemoteDataSource',
      );
      return RideRequestModel.fromJson(response['data']);
    } on AuthException catch (e) {
      developer.log(
        '🔑 Error de autenticación: ${e.message}',
        name: 'RideRemoteDataSource',
      );
      await _refreshToken();
      return getRideRequest(id);
    } catch (e) {
      developer.log(
        '❌ Error al obtener detalles del viaje: $e',
        name: 'RideRemoteDataSource',
      );
      rethrow;
    }
  }

  /// Obtiene la lista de viajes activos
  Future<List<RideRequestModel>> getActiveRideRequests() async {
    try {
      developer.log(
        '📋 Obteniendo viajes activos...',
        name: 'RideRemoteDataSource',
      );

      final response = await _apiClient.get(ApiEndpoints.getActiveRides);
      final responseData = response['data'];
      final List<dynamic> ridesData =
          responseData is List ? responseData : (responseData['rides'] ?? []);

      developer.log(
        '✅ ${ridesData.length} viajes activos obtenidos',
        name: 'RideRemoteDataSource',
      );
      return ridesData.map((data) => RideRequestModel.fromJson(data)).toList();
    } on AuthException catch (e) {
      developer.log(
        '🔑 Error de autenticación: ${e.message}',
        name: 'RideRemoteDataSource',
      );
      await _refreshToken();
      return getActiveRideRequests();
    } catch (e) {
      developer.log(
        '❌ Error al obtener viajes activos: $e',
        name: 'RideRemoteDataSource',
      );
      rethrow;
    }
  }

  /// Cancela un viaje existente
  Future<void> cancelRideRequest(String id) async {
    try {
      developer.log('❌ Cancelando viaje $id...', name: 'RideRemoteDataSource');

      await _apiClient.delete('${ApiEndpoints.cancelRide}$id');

      developer.log(
        '✅ Viaje cancelado exitosamente',
        name: 'RideRemoteDataSource',
      );
    } on AuthException catch (e) {
      developer.log(
        '🔑 Error de autenticación: ${e.message}',
        name: 'RideRemoteDataSource',
      );
      await _refreshToken();
      return cancelRideRequest(id);
    } catch (e) {
      developer.log(
        '❌ Error al cancelar viaje: $e',
        name: 'RideRemoteDataSource',
      );
      rethrow;
    }
  }

  /// Cancela y elimina completamente la búsqueda activa del usuario
  Future<void> cancelAndDeleteActiveSearch() async {
    try {
      developer.log(
        '🗑️ Cancelando y eliminando búsqueda activa...',
        name: 'RideRemoteDataSource',
      );

      await _apiClient.delete(ApiEndpoints.cancelAndDeleteSearch);

      developer.log(
        '✅ Búsqueda activa eliminada exitosamente',
        name: 'RideRemoteDataSource',
      );
    } on AuthException catch (e) {
      developer.log(
        '🔑 Error de autenticación: ${e.message}',
        name: 'RideRemoteDataSource',
      );
      await _refreshToken();
      return cancelAndDeleteActiveSearch();
    } catch (e) {
      developer.log(
        '❌ Error al eliminar búsqueda activa: $e',
        name: 'RideRemoteDataSource',
      );
      rethrow;
    }
  }

  /// Envía una oferta del conductor para un viaje específico
  Future<Map<String, dynamic>> makeDriverOffer({
    required String rideId,
    required double tarifaPropuesta,
    String? mensaje,
  }) async {
    try {
      developer.log(
        '💰 Enviando oferta del conductor para viaje $rideId...',
        name: 'RideRemoteDataSource',
      );

      // Obtener token específico del conductor
      final prefs = await SharedPreferences.getInstance();
      final driverToken = prefs.getString('driver_access_token');

      if (driverToken == null) {
        throw AuthException(message: 'Token de conductor no encontrado');
      }

      // Hacer la petición directamente usando HTTP
      // POST /api/rides/driver/offers
      final url = Uri.parse('${ApiEndpoints.baseUrl}/api/rides/driver/offers');

      final headers = {
        'Authorization': 'Bearer $driverToken',
        'Content-Type': 'application/json',
        'ngrok-skip-browser-warning': 'true',
      };

      final body = json.encode({
        'viaje_id': rideId, // Backend espera 'viaje_id', no 'ride_id'
        'tarifa_propuesta': tarifaPropuesta,
        if (mensaje != null) 'mensaje': mensaje,
      });

      developer.log('🌐 Enviando oferta a: $url', name: 'RideRemoteDataSource');
      developer.log('📦 Datos enviados: $body', name: 'RideRemoteDataSource');

      final response = await http.post(url, headers: headers, body: body);

      developer.log(
        '📥 Respuesta recibida - Status: ${response.statusCode}',
        name: 'RideRemoteDataSource',
      );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final responseData = json.decode(response.body);
        developer.log(
          '✅ Oferta enviada exitosamente',
          name: 'RideRemoteDataSource',
        );
        return responseData;
      } else {
        final errorData = json.decode(response.body);
        developer.log(
          '❌ Error del servidor: ${response.statusCode} - ${errorData['message']}',
          name: 'RideRemoteDataSource',
        );

        if (response.statusCode == 401) {
          throw AuthException(
            message: errorData['message'] ?? 'Sesión expirada',
          );
        } else if (response.statusCode == 400) {
          throw ValidationException(
            message: errorData['message'] ?? 'Datos inválidos',
          );
        } else if (response.statusCode == 409) {
          throw ValidationException(
            message: errorData['message'] ?? 'Conflicto en la oferta',
          );
        } else {
          throw ServerException(
            message: errorData['message'] ?? 'Error del servidor',
          );
        }
      }
    } catch (e) {
      developer.log(
        '❌ Error enviando oferta: $e',
        name: 'RideRemoteDataSource',
      );
      rethrow;
    }
  }

  /// Crea una contraoferta del conductor con precio modificado
  Future<Map<String, dynamic>> createDriverCounterOffer({
    required String offerId,
    required double nuevaTarifa,
    String? mensaje,
  }) async {
    try {
      developer.log(
        '🔄 Enviando contraoferta del conductor con tarifa: $nuevaTarifa...',
        name: 'RideRemoteDataSource',
      );

      // Obtener token específico del conductor
      final prefs = await SharedPreferences.getInstance();
      final driverToken = prefs.getString('driver_access_token');

      if (driverToken == null) {
        throw AuthException(message: 'Token de conductor no encontrado');
      }

      // Hacer la petición directamente usando la ruta del backend
      // POST /api/rides/driver/offers/:offerId/counter-offer
      final url = Uri.parse(
        '${ApiEndpoints.baseUrl}/api/rides/driver/offers/$offerId/counter-offer',
      );

      final headers = {
        'Authorization': 'Bearer $driverToken',
        'Content-Type': 'application/json',
        'ngrok-skip-browser-warning': 'true',
      };

      final body = json.encode({
        'nueva_tarifa': nuevaTarifa,
        if (mensaje != null) 'mensaje': mensaje,
      });

      developer.log(
        '🌐 Enviando contraoferta a: $url',
        name: 'RideRemoteDataSource',
      );
      developer.log('📦 Datos enviados: $body', name: 'RideRemoteDataSource');

      final response = await http.post(url, headers: headers, body: body);

      developer.log(
        '📥 Respuesta recibida - Status: ${response.statusCode}',
        name: 'RideRemoteDataSource',
      );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final responseData = json.decode(response.body);
        developer.log(
          '✅ Contraoferta enviada exitosamente',
          name: 'RideRemoteDataSource',
        );
        return responseData;
      } else {
        final errorData = json.decode(response.body);
        developer.log(
          '❌ Error del servidor: ${response.statusCode} - ${errorData['message']}',
          name: 'RideRemoteDataSource',
        );

        if (response.statusCode == 401) {
          throw AuthException(
            message: errorData['message'] ?? 'Sesión expirada',
          );
        } else if (response.statusCode == 400) {
          throw ValidationException(
            message: errorData['message'] ?? 'Datos inválidos',
          );
        } else {
          throw ServerException(
            message: errorData['message'] ?? 'Error del servidor',
          );
        }
      }
    } catch (e) {
      developer.log(
        '❌ Error enviando contraoferta: $e',
        name: 'RideRemoteDataSource',
      );
      rethrow;
    }
  }

  /// Acepta el precio original sugerido por el pasajero
  Future<Map<String, dynamic>> acceptOriginalPrice({
    required String rideId,
    String? mensaje,
  }) async {
    try {
      developer.log(
        '✅ Aceptando precio original para viaje $rideId...',
        name: 'RideRemoteDataSource',
      );

      // Obtener token específico del conductor
      final prefs = await SharedPreferences.getInstance();
      final driverToken = prefs.getString('driver_access_token');

      if (driverToken == null) {
        throw AuthException(message: 'Token de conductor no encontrado');
      }

      developer.log(
        '🔑 Usando token de conductor: ${driverToken.substring(0, 30)}...',
        name: 'RideRemoteDataSource',
      );

      // Hacer la petición directamente con el token del conductor
      final url = Uri.parse(
        '${ApiEndpoints.baseUrl}${ApiEndpoints.acceptOriginalPrice}/$rideId/accept-original-price',
      );
      final headers = {
        'Authorization': 'Bearer $driverToken',
        'Content-Type': 'application/json',
      };

      final body = {if (mensaje != null) 'mensaje': mensaje};

      final response = await http
          .post(url, headers: headers, body: json.encode(body))
          .timeout(const Duration(seconds: 30));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        developer.log(
          '✅ Precio original aceptado exitosamente',
          name: 'RideRemoteDataSource',
        );

        if (response.body.isEmpty) {
          return {};
        }

        final decoded = json.decode(response.body);
        return decoded is Map<String, dynamic> ? decoded : {};
      } else {
        throw ApiException(
          message: 'Error del servidor: ${response.body}',
          statusCode: response.statusCode,
        );
      }
    } on AuthException catch (e) {
      developer.log(
        '🔑 Error de autenticación: ${e.message}',
        name: 'RideRemoteDataSource',
      );
      await _refreshToken();
      return acceptOriginalPrice(rideId: rideId, mensaje: mensaje);
    } catch (e) {
      developer.log(
        '❌ Error al aceptar precio original: $e',
        name: 'RideRemoteDataSource',
      );
      rethrow;
    }
  }

  /// Acepta una oferta del conductor (para pasajeros)
  Future<Map<String, dynamic>> acceptDriverOffer({
    required String offerId,
    required String rideId,
  }) async {
    try {
      developer.log(
        '🟢 Aceptando oferta del conductor: $offerId para viaje: $rideId',
        name: 'RideRemoteDataSource',
      );

      // Obtener token del pasajero
      final prefs = await SharedPreferences.getInstance();
      final passengerToken = prefs.getString('access_token');

      if (passengerToken == null) {
        throw AuthException(message: 'Token de pasajero no encontrado');
      }

      // POST /api/rides/:rideId/offers/:offerId/accept
      final url = Uri.parse(
        '${ApiEndpoints.baseUrl}/api/rides/$rideId/offers/$offerId/accept',
      );

      final headers = {
        'Authorization': 'Bearer $passengerToken',
        'Content-Type': 'application/json',
        'ngrok-skip-browser-warning': 'true',
      };

      developer.log(
        '🌐 Aceptando oferta en: $url',
        name: 'RideRemoteDataSource',
      );

      final response = await http.post(
        url,
        headers: headers,
        body: json.encode({}),
      );

      developer.log(
        '� Respuesta recibida - Status: ${response.statusCode}',
        name: 'RideRemoteDataSource',
      );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final responseData = json.decode(response.body);
        developer.log(
          '✅ Oferta aceptada exitosamente',
          name: 'RideRemoteDataSource',
        );
        return responseData;
      } else if (response.statusCode == 401) {
        throw AuthException(message: 'Token de acceso expirado');
      } else if (response.statusCode == 404) {
        throw ApiException(message: 'Oferta no encontrada');
      } else if (response.statusCode == 409) {
        throw ApiException(message: 'La oferta ya fue procesada');
      } else {
        throw ServerException();
      }
    } catch (e) {
      developer.log(
        '🔴 Error aceptando oferta: $e',
        name: 'RideRemoteDataSource',
      );
      rethrow;
    }
  }

  /// Rechaza una oferta del conductor (para pasajeros)
  Future<Map<String, dynamic>> rejectDriverOffer({
    required String offerId,
    required String rideId,
  }) async {
    try {
      developer.log(
        '🔴 Rechazando oferta del conductor: $offerId para viaje: $rideId',
        name: 'RideRemoteDataSource',
      );

      // Obtener token del pasajero
      final prefs = await SharedPreferences.getInstance();
      final passengerToken = prefs.getString('access_token');

      if (passengerToken == null) {
        throw AuthException(message: 'Token de pasajero no encontrado');
      }

      // POST /api/rides/:rideId/offers/:offerId/reject
      final url = Uri.parse(
        '${ApiEndpoints.baseUrl}/api/rides/$rideId/offers/$offerId/reject',
      );

      final headers = {
        'Authorization': 'Bearer $passengerToken',
        'Content-Type': 'application/json',
        'ngrok-skip-browser-warning': 'true',
      };

      developer.log(
        '🌐 Rechazando oferta en: $url',
        name: 'RideRemoteDataSource',
      );

      final response = await http.post(
        url,
        headers: headers,
        body: json.encode({}),
      );

      developer.log(
        '� Respuesta recibida - Status: ${response.statusCode}',
        name: 'RideRemoteDataSource',
      );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final responseData = json.decode(response.body);
        developer.log(
          '✅ Oferta rechazada exitosamente',
          name: 'RideRemoteDataSource',
        );
        return responseData;
      } else if (response.statusCode == 401) {
        throw AuthException(message: 'Token de acceso expirado');
      } else if (response.statusCode == 404) {
        throw ApiException(message: 'Oferta no encontrada');
      } else if (response.statusCode == 409) {
        throw ApiException(message: 'La oferta ya fue procesada');
      } else {
        throw ServerException(
          message: 'Error del servidor: ${response.body}',
          statusCode: response.statusCode,
        );
      }
    } on AuthException {
      rethrow;
    } on ApiException {
      rethrow;
    } catch (e) {
      developer.log(
        '🔴 Error rechazando oferta: $e',
        name: 'RideRemoteDataSource',
      );
      // Error de red o conexión
      throw ApiException(message: 'Error de conexión: $e', statusCode: null);
    }
  }

  // --- Métodos de Navegación ---

  /// Notifica que el conductor ha llegado al punto de recogida
  Future<void> notifyDriverArrived(String rideId) async {
    try {
      await _apiClient.post(
        '${ApiEndpoints.driverActions}/$rideId/driver-arrived',
        {},
        isDriver: true,
      );
    } on ApiException {
      rethrow;
    }
  }

  /// Inicia el viaje hacia el destino
  Future<void> startTrip(String rideId) async {
    try {
      await _apiClient.post(
        '${ApiEndpoints.driverActions}/$rideId/start-trip',
        {},
        isDriver: true,
      );
    } on ApiException {
      rethrow;
    }
  }

  /// Finaliza el viaje y retorna la data resultante
  Future<Map<String, dynamic>> completeTrip(String rideId) async {
    try {
      final response = await _apiClient.post(
        '${ApiEndpoints.driverActions}/$rideId/complete-trip',
        {},
        isDriver: true,
      );
      return response['data'] ?? {};
    } on ApiException {
      rethrow;
    }
  }

  /// Notifica que el pasajero ha llegado al punto de recogida
  Future<void> notifyPassengerArrived(String rideId) async {
    try {
      await _apiClient.post(
        '${ApiEndpoints.passengerActions}/$rideId/passenger-arrived',
        {},
      );
    } on ApiException {
      rethrow;
    }
  }

  /// Refresca el token de autenticación
  Future<void> _refreshToken() async {
    try {
      developer.log(
        '🔄 Intentando refrescar token...',
        name: 'RideRemoteDataSource',
      );

      // 1. Intentar obtener refresh token específico del conductor primero
      final prefs = await SharedPreferences.getInstance();
      String? refreshToken = prefs.getString('driver_refresh_token');

      if (refreshToken != null) {
        developer.log(
          '🔑 Usando refresh token específico del conductor',
          name: 'RideRemoteDataSource',
        );
      } else {
        // 2. Fallback al refresh token del ApiClient
        refreshToken = await _apiClient.getRefreshToken();
        developer.log(
          '🔑 Usando refresh token del ApiClient (fallback)',
          name: 'RideRemoteDataSource',
        );
      }

      if (refreshToken == null) {
        throw AuthException(
          message:
              'No hay token de refresco disponible. Por favor, inicie sesión.',
        );
      }

      // 3. Enviar el refreshToken al backend para obtener un nuevo accessToken
      final response = await _apiClient.post(ApiEndpoints.refresh, {
        'refreshToken': refreshToken,
      });

      final newToken = response['data']['accessToken'] as String?;
      final newRefreshToken = response['data']['refreshToken'] as String?;

      if (newToken != null) {
        await _apiClient.saveTokens(
          accessToken: newToken,
          refreshToken: newRefreshToken,
        );

        await PassengerSessionService.updatePassengerToken(newToken);
      }

      developer.log(
        '✅ Token refrescado exitosamente',
        name: 'RideRemoteDataSource',
      );
    } catch (e) {
      developer.log(
        '❌ Error refrescando token: $e',
        name: 'RideRemoteDataSource',
      );
      //await _apiClient.clearCookies();
      throw AuthException(
        message: 'Sesión expirada. Por favor, inicia sesión nuevamente.',
      );
    }
  }
}
