import 'package:shared_preferences/shared_preferences.dart';
import 'package:joya_express/core/network/api_exceptions.dart';
import 'package:joya_express/data/models/driver_response_model.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_endpoints.dart';
import '../services/session_service.dart';
import '../services/connection_manager.dart';
import '../services/auth_refresh_service.dart'; // ✅ NUEVO IMPORT
import '../services/token_verification_service.dart'; // ✅ NUEVO IMPORT
import '../services/passenger_auth_refresh_service.dart'; // ✅ NUEVO IMPORT

/// Servicio encargado de gestionar todas las operaciones de conductor
class DriverRemoteDataSource {
  final ApiClient _apiClient;

  DriverRemoteDataSource({required ApiClient apiClient})
    : _apiClient = apiClient;

  /// Registra un nuevo conductor
  Future<DriverResponse> register({
    required String dni,
    required String nombreCompleto,
    required String telefono,
    required String password,
    required String placa,
    required String fotoBrevete,
    String? fotoPerfil,
    String? fotoLateral,
    DateTime? fechaExpiracionBrevete,
  }) async {
    final response = await _apiClient.post(ApiEndpoints.driverRegister, {
      'dni': dni,
      'nombre_completo': nombreCompleto,
      'telefono': telefono,
      'password': password,
      'placa': placa,
      'foto_brevete': fotoBrevete,
      if (fotoPerfil != null) 'foto_perfil': fotoPerfil,
      if (fotoLateral != null) 'foto_lateral': fotoLateral,
      if (fechaExpiracionBrevete != null)
        'fecha_expiracion_brevete': fechaExpiracionBrevete.toIso8601String(),
    });
    final driverResponse = DriverResponse.fromJson(response);
    if (driverResponse.accessToken != null) {
      await _apiClient.saveTokens(
        accessToken: driverResponse.accessToken!,
        refreshToken: response['data']['refreshToken'] as String?,
      );
      await _saveDriverTokens(
        accessToken: driverResponse.accessToken!,
        refreshToken: response['data']['refreshToken'] as String?,
      );
    }

    return driverResponse;
  }

  /// Login de conductor
  Future<DriverLoginResponse> login(String dni, String password) async {
    // ✅ PASO 1: Limpiar sesión anterior
    await SessionService.clearDriverSession();

    // ✅ PASO 2: Realizar login
    final response = await _apiClient.post(ApiEndpoints.driverLogin, {
      'dni': dni,
      'password': password,
    });

    final accessToken = response['data']['accessToken'] as String?;
    final refreshToken = response['data']['refreshToken'] as String?;
    final conductorData =
        response['data']['conductor'] as Map<String, dynamic>?;

    // Debug: Mostrar qué tokens llegaron del backend
    print('🔍 [Login] Tokens recibidos del backend:');
    print(
      '   - accessToken: ${accessToken != null ? "✅ PRESENTE" : "❌ AUSENTE"}',
    );
    print(
      '   - refreshToken: ${refreshToken != null ? "✅ PRESENTE" : "❌ AUSENTE"}',
    );
    print(
      '   - conductorData: ${conductorData != null ? "✅ PRESENTE" : "❌ AUSENTE"}',
    );

    if (accessToken != null && conductorData != null) {
      // ✅ PASO 3: Guardar tokens
      await _apiClient.saveTokens(
        accessToken: accessToken,
        refreshToken: refreshToken,
      );

      // ✅ PASO 4: Guardar sesión persistente
      await SessionService.saveDriverSession(
        conductorId: conductorData['id'].toString(),
        accessToken: accessToken,
        driverData: conductorData,
      );

      // ✅ PASO 5: Establecer tipo de usuario
      await SessionService.setUserType('driver');

      // ✅ PASO 6: Guardar token del conductor en key específica
      await _saveDriverTokens(
        accessToken: accessToken,
        refreshToken: refreshToken,
      );

      // ✅ PASO 7: Conectar al WebSocket como conductor
      print('🔄 [Login] Iniciando conexión WebSocket con token fresco...');
      print(
        '🔑 [Login] Token para WebSocket: ${accessToken.substring(0, 30)}...',
      );

      await ConnectionManager.instance.switchToDriver(
        conductorData['id'].toString(),
        accessToken,
      );

      // ✅ PASO 8: Iniciar auto-refresh del token y detener el de pasajero
      print('🔄 [Login] Iniciando auto-refresh de tokens de conductor...');
      PassengerAuthRefreshService.instance.stopAutoRefresh(); // ⚠️ Detener refresh de pasajero
      AuthRefreshService.instance.startAutoRefresh();

      // Verificar que el token se guardó correctamente
      await _verifyTokenSaved(accessToken);

      // Test completo de verificación de tokens
      await TokenVerificationService.testTokenFlow();
    }

    return DriverLoginResponse.fromJson(response);
  }

  /// Logout de conductor
  Future<void> logout() async {
    try {
      // ✅ PASO 1: Detener auto-refresh
      print('⏹️ [Logout] Deteniendo auto-refresh...');
      AuthRefreshService.instance.stopAutoRefresh();

      // ✅ PASO 2: Cambiar a modo pasajero (desconecta y reconecta como pasajero)
      print('🔄 [Logout] Cambiando a modo pasajero...');
      await ConnectionManager.instance.switchToPassenger();

      // ✅ PASO 3: Limpiar sesión persistente
      await SessionService.clearDriverSession();

      // ✅ PASO 4: Limpiar tokens del ApiClient
      await _apiClient.clearTokens();

      // ✅ PASO 5: Limpiar tokens específicos del conductor
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('driver_access_token');
      await prefs.remove('driver_refresh_token');
      await prefs.remove('driver_session_cookies');
      await prefs.remove('conductor_id');

      print('✅ [Conductor] Logout completado. Cambiado a modo pasajero.');
    } catch (e) {
      print('❌ [Conductor] Error en logout: $e');
    }
  }

  /// Refrescar token automáticamente
  /// MEJORADO: Ahora guarda el nuevo refresh token rotado del backend
  Future<String> refreshToken() async {
    try {
      print('🔄 [Conductor] Renovando token...');
      final prefs = await SharedPreferences.getInstance();

      // Obtener el refresh token del conductor o, en su defecto, el general
      String? refreshToken =
          prefs.getString('driver_refresh_token') ??
          prefs.getString('refresh_token');

      print('🔍 [Conductor] Refresh token encontrado: ${refreshToken?.substring(0, 50)}...');

      if (refreshToken == null) {
        throw Exception('No hay refresh token disponible');
      }

      final response = await _apiClient.post('/api/conductor-auth/refresh', {
        'refreshToken': refreshToken,
      });

      //print('📥 [Conductor] Respuesta completa: $response');

      final newAccessToken = response['data']['accessToken'] as String?;
      final newRefreshToken = response['data']['refreshToken'] as String?; // NUEVO: recibir refresh rotado

     // print('🔑 [Conductor] Nuevo access token: ${newAccessToken?.substring(0, 30)}...');
      // print('🔑 [Conductor] Nuevo refresh token: ${newRefreshToken != null ? newRefreshToken.substring(0, 50) + "..." : "NULL (⚠️ IMPORTANTE!)"}');

      if (newAccessToken == null) {
        throw Exception('Respuesta inválida del servidor');
      }

      // Guardar ambos tokens (access + refresh rotado)
      await _apiClient.saveTokens(
        accessToken: newAccessToken,
        refreshToken: newRefreshToken, // NUEVO: guardar refresh rotado
      );

      await _saveDriverTokens(
        accessToken: newAccessToken,
        refreshToken: newRefreshToken, // NUEVO: guardar refresh rotado
      );

      print('✅ [Conductor] Token renovado exitosamente');
      if (newRefreshToken != null) {
       // print('🔄 [Conductor] Refresh token rotado y guardado (sliding window activo)');
        // Verificar que se guardó correctamente
        final verifyToken = prefs.getString('driver_refresh_token');
        //print('🔍 [Conductor] Verificación: Token guardado = ${verifyToken?.substring(0, 50)}...');
        if (verifyToken == newRefreshToken) {
          print('✅ [Conductor] Token verificado correctamente - coincide con el nuevo');
        } else {
          print('⚠️ [Conductor] TOKEN NO COINCIDE! Guardado: ${verifyToken?.substring(0, 30)}..., Esperado: ${newRefreshToken.substring(0, 30)}...');
        }
      } else {
        print('⚠️ [Conductor] ⚠️ Backend NO devolvió nuevo refresh token - usando el anterior');
      }
      return newAccessToken;
    } catch (e) {
      print('❌ [Conductor] Error renovando token: $e');
      rethrow;
    }
  }

  /// Verificar sesión existente del conductor
  Future<bool> checkExistingSession() async {
    try {
      final session = await SessionService.getDriverSession();
      if (session != null) {
        // Verificar si el token sigue siendo válido
        try {
          await _apiClient.get(ApiEndpoints.driverProfile, isDriver: true);
          // ✅ NUEVO: Verificar si necesita refresh
          final needsRefresh =
              await AuthRefreshService.instance.isTokenNearExpiry();
          if (needsRefresh) {
            print(
              '⚠️ [Conductor] Token próximo a expirar, ejecutando refresh...',
            );
            await AuthRefreshService.instance.manualRefresh();
          }

          // ✅ NUEVO: Iniciar auto-refresh para sesión existente
          AuthRefreshService.instance.startAutoRefresh();

          print('✅ [Conductor] Sesión existente válida');
          return true;
        } catch (e) {
          print('❌ [Conductor] Token expirado, limpiando sesión');
          await SessionService.clearDriverSession();
          return false;
        }
      }
      return false;
    } catch (e) {
      print('❌ [Conductor] Error verificando sesión: $e');
      return false;
    }
  }

  /// Obtener perfil del conductor
  Future<Map<String, dynamic>> getProfile() async {
    try {
      return await _apiClient.get(ApiEndpoints.driverProfile, isDriver: true);
    } catch (e) {
      // Si hay error 401, intentar refresh automático
      if (e is AuthException) {
        await refreshToken();
        return await _apiClient.get(ApiEndpoints.driverProfile, isDriver: true);
      }
      rethrow;
    }
  }

  /// Actualizar perfil
  Future<Map<String, dynamic>> updateProfile(Map<String, dynamic> data) async {
    try {
      return await _apiClient.put(
        ApiEndpoints.driverProfile,
        data,
        isDriver: true,
      );
    } catch (e) {
      if (e is AuthException) {
        await refreshToken();
        return await _apiClient.put(
          ApiEndpoints.driverProfile,
          data,
          isDriver: true,
        );
      }
      rethrow;
    }
  }

  /// Agregar vehículo
  Future<Map<String, dynamic>> addVehicle(Map<String, dynamic> data) async {
    try {
      return await _apiClient.post(ApiEndpoints.driverVehicles, data);
    } catch (e) {
      if (e is AuthException) {
        await refreshToken();
        return await _apiClient.post(ApiEndpoints.driverVehicles, data);
      }
      rethrow;
    }
  }

  /// Listar vehículos
  Future<List<dynamic>> getVehicles() async {
    try {
      final response = await _apiClient.get(
        ApiEndpoints.driverVehicles,
        isDriver: true,
      );
      return response['data'] as List<dynamic>;
    } catch (e) {
      if (e is AuthException) {
        await refreshToken();
        final response = await _apiClient.get(
          ApiEndpoints.driverVehicles,
          isDriver: true,
        );
        return response['data'] as List<dynamic>;
      }
      rethrow;
    }
  }

  /// Actualizar vehículo
  Future<Map<String, dynamic>> updateVehicle(
    String id,
    Map<String, dynamic> data,
  ) async {
    try {
      return await _apiClient.put(
        '${ApiEndpoints.driverVehicles}/$id',
        data,
        isDriver: true,
      );
    } catch (e) {
      if (e is AuthException) {
        await refreshToken();
        return await _apiClient.put(
          '${ApiEndpoints.driverVehicles}/$id',
          data,
          isDriver: true,
        );
      }
      rethrow;
    }
  }

  /// Eliminar vehículo
  Future<void> deleteVehicle(String id) async {
    try {
      await _apiClient.delete(
        '${ApiEndpoints.driverVehicles}/$id',
        isDriver: true,
      );
    } catch (e) {
      if (e is AuthException) {
        await refreshToken();
        await _apiClient.delete(
          '${ApiEndpoints.driverVehicles}/$id',
          isDriver: true,
        );
      } else {
        rethrow;
      }
    }
  }

  /// Subir/actualizar documentos
  Future<Map<String, dynamic>> uploadDocument(Map<String, dynamic> data) async {
    try {
      return await _apiClient.post(ApiEndpoints.driverDocuments, data);
    } catch (e) {
      if (e is AuthException) {
        await refreshToken();
        return await _apiClient.post(ApiEndpoints.driverDocuments, data);
      }
      rethrow;
    }
  }

  /// Actualizar ubicación
  Future<void> updateLocation(double? lat, double? lng) async {
    try {
      await _apiClient.put(ApiEndpoints.driverLocation, {
        'lat': lat,
        'lng': lng,
      }, isDriver: true);
    } catch (e) {
      if (e is AuthException) {
        await refreshToken();
        await _apiClient.put(ApiEndpoints.driverLocation, {
          'lat': lat,
          'lng': lng,
        }, isDriver: true);
      } else {
        rethrow;
      }
    }
  }

  /// Cambiar disponibilidad
  Future<void> setAvailability(
    bool disponible, {
    double? lat,
    double? lng,
  }) async {
    try {
      print('🔧 [DriverRemoteDataSource] setAvailability llamado:');
      print('   disponible: $disponible');
      print('   lat: $lat');
      print('   lng: $lng');

      final data = <String, dynamic>{'disponible': disponible};

      // Las coordenadas son opcionales
      if (lat != null && lng != null) {
        data['lat'] = lat;
        data['lng'] = lng;
        print('✅ [DriverRemoteDataSource] Coordenadas agregadas al payload');
      } else {
        print('⚠️ [DriverRemoteDataSource] Sin coordenadas en el payload');
      }

      print(
        '📤 [DriverRemoteDataSource] Enviando a ${ApiEndpoints.driverAvailability}:',
      );
      print('   Payload: $data');

      final response = await _apiClient.put(
        ApiEndpoints.driverAvailability,
        data,
        isDriver: true,
      );

      print('✅ [DriverRemoteDataSource] Respuesta recibida: $response');
    } catch (e) {
      if (e is AuthException) {
        await refreshToken();
        final data = <String, dynamic>{'disponible': disponible};

        if (lat != null && lng != null) {
          data['lat'] = lat;
          data['lng'] = lng;
        }

        await _apiClient.put(
          ApiEndpoints.driverAvailability,
          data,
          isDriver: true,
        );
      } else {
        rethrow;
      }
    }
  }

  /// Buscar conductores disponibles cerca
  Future<List<dynamic>> getAvailableDrivers(
    double lat,
    double lng,
    double radius,
  ) async {
    try {
      final response = await _apiClient.get(
        '${ApiEndpoints.driverAvailability}?lat=$lat&lng=$lng&radius=$radius',
        isDriver: true,
      );
      return response['data'] as List<dynamic>;
    } catch (e) {
      if (e is AuthException) {
        await refreshToken();
        final response = await _apiClient.get(
          '${ApiEndpoints.driverAvailability}?lat=$lat&lng=$lng&radius=$radius',
          isDriver: true,
        );
        return response['data'] as List<dynamic>;
      }
      rethrow;
    }
  }

  /// Cancelar un viaje específico por su ID
  Future<void> cancelRide(String rideId) async {
    try {
      await _apiClient.delete(
        '${ApiEndpoints.cancelRide}$rideId',
        isDriver: true,
      );
    } catch (e) {
      if (e is AuthException) {
        await refreshToken();
        await _apiClient.delete(
          '${ApiEndpoints.cancelRide}$rideId',
          isDriver: true,
        );
      } else {
        rethrow;
      }
    }
  }

  /// Cancelar y eliminar toda la búsqueda activa (elimina todas las solicitudes pendientes)
  Future<void> cancelAndDeleteSearch() async {
    try {
      await _apiClient.delete(
        ApiEndpoints.cancelAndDeleteSearch,
        isDriver: true,
      );
    } catch (e) {
      if (e is AuthException) {
        await refreshToken();
        await _apiClient.delete(
          ApiEndpoints.cancelAndDeleteSearch,
          isDriver: true,
        );
      } else {
        rethrow;
      }
    }
  }

  /// Guardar tokens específicos del conductor
  Future<void> _saveDriverTokens({
    required String accessToken,
    String? refreshToken,
  }) async {
    final prefs = await SharedPreferences.getInstance();

    // Guardar tokens específicos del conductor
    await prefs.setString('driver_access_token', accessToken);
    if (refreshToken != null) {
      await prefs.setString('driver_refresh_token', refreshToken);
    }

    // También simular cookies para compatibilidad con el código existente
    final cookieString =
        'accessToken=$accessToken; HttpOnly; Secure; SameSite=Strict';
    await prefs.setString('driver_session_cookies', cookieString);

   // print('✅ [Conductor] Tokens guardados en keys específicas del conductor');
    print('   - driver_access_token: ${accessToken.substring(0, 30)}...');
    print('   - driver_session_cookies: guardadas');
  }

  /// ✅ NUEVO: Verificar que el token se guardó correctamente
  Future<void> _verifyTokenSaved(String expectedToken) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedToken = prefs.getString('driver_access_token');

      if (savedToken == null) {
        print('❌ [CRITICAL] Token de conductor NO se guardó correctamente');
        throw Exception('Token de conductor no se guardó');
      } else if (savedToken != expectedToken) {
        print('❌ [CRITICAL] Token guardado no coincide con el esperado');
        final expectedPreview =
            expectedToken.length > 20
                ? expectedToken.substring(0, 20)
                : expectedToken;
        final savedPreview =
            savedToken.length > 20 ? savedToken.substring(0, 20) : savedToken;
        print('   - Esperado: $expectedPreview...');
        print('   - Guardado: $savedPreview...');
        throw Exception('Token de conductor corrompido');
      } else {
        print('✅ [VERIFICATION] Token de conductor guardado correctamente');
        final tokenPreview =
            savedToken.length > 20 ? savedToken.substring(0, 20) : savedToken;
        print('   - Token verificado: $tokenPreview...');
      }
    } catch (e) {
      print('❌ [CRITICAL] Error verificando token guardado: $e');
      rethrow;
    }
  }
}
