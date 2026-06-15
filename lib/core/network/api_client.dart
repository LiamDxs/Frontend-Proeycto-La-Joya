import 'dart:io';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'api_endpoints.dart';
import 'api_exceptions.dart';

class ApiClient {
  static final ApiClient _instance = ApiClient._internal();
  factory ApiClient() => _instance;
  ApiClient._internal();
  final http.Client _client = http.Client();
  String? _accessToken;
  bool _isRefreshing = false;

  Future<void> saveTokens({
    required String accessToken,
    String? refreshToken,
  }) async {
    _accessToken = accessToken;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('access_token', accessToken);
    //print('💾 [API_CLIENT] Access token guardado: ${accessToken.substring(0, 20)}...');
    
    if (refreshToken != null) {
      await prefs.setString('refresh_token', refreshToken);
     // print('💾 [API_CLIENT] Refresh token guardado: ${refreshToken.substring(0, 20)}...');
    } else {
      //print('⚠️ [API_CLIENT] No se recibió refresh token para guardar');
    }
  }

  /// Carga el token de refresco desde el almacenamiento.
  Future<String?> getRefreshToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('refresh_token');
  }

  /// Carga el token de acceso desde el almacenamiento.
  /// Útil al iniciar la app para ver si ya hay una sesión.
  Future<String?> loadAccessToken() async {
    if (_accessToken != null) return _accessToken;
    final prefs = await SharedPreferences.getInstance();
    _accessToken = prefs.getString('access_token');
    return _accessToken;
  }

  /// Limpia los tokens al cerrar sesión.
  Future<void> clearTokens() async {
    _accessToken = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('access_token');
    await prefs.remove('refresh_token');
  }

  Future<Map<String, dynamic>> get(
    String endpoint, {
    bool isDriver = false,
  }) async {
    try {
      final headers = await _getHeaders(isDriver: isDriver);
      final response = await _client
          .get(Uri.parse('${ApiEndpoints.baseUrl}$endpoint'), headers: headers)
          .timeout(const Duration(seconds: 30));
      
      // Si es 401, intentar refresh y reintentar
      if (response.statusCode == 401) {
        final refreshed = await _tryRefreshToken(isDriver: isDriver);
        if (refreshed) {
          // Reintentar con nuevo token
          final newHeaders = await _getHeaders(isDriver: isDriver);
          final retryResponse = await _client
              .get(Uri.parse('${ApiEndpoints.baseUrl}$endpoint'), headers: newHeaders)
              .timeout(const Duration(seconds: 30));
          return _handleResponse(retryResponse, isDriver: isDriver);
        }
      }
      
      return _handleResponse(response, isDriver: isDriver);
    } catch (e) {
      throw _handleError(e);
    }
  }

  // POST Request con manejo de cookies
  Future<Map<String, dynamic>> post(
    String endpoint,
    Map<String, dynamic> body, {
    bool isDriver = false,
  }) async {
    try {
      final fullUrl = '${ApiEndpoints.baseUrl}$endpoint';
      print('🌐 [API_CLIENT] POST URL: $fullUrl');
      print('📦 [API_CLIENT] Body: $body');

      final headers = await _getHeaders(isDriver: isDriver);
      final response = await _client
          .post(Uri.parse(fullUrl), headers: headers, body: json.encode(body))
          .timeout(const Duration(seconds: 30));

      // Si es 401, intentar refresh y reintentar (excepto para endpoints de refresh)
      if (response.statusCode == 401 && !endpoint.contains('/refresh')) {
        final refreshed = await _tryRefreshToken(isDriver: isDriver);
        if (refreshed) {
          // Reintentar con nuevo token
          final newHeaders = await _getHeaders(isDriver: isDriver);
          final retryResponse = await _client
              .post(Uri.parse(fullUrl), headers: newHeaders, body: json.encode(body))
              .timeout(const Duration(seconds: 30));
          return _handleResponse(retryResponse, isDriver: isDriver);
        }
      }

      return _handleResponse(response, isDriver: isDriver);
    } catch (e) {
      throw _handleError(e);
    }
  }

  // PUT Request con manejo de cookies
  Future<Map<String, dynamic>> put(
    String endpoint,
    Map<String, dynamic> body, {
    bool isDriver = false,
  }) async {
    try {
      final headers = await _getHeaders(isDriver: isDriver);
      final response = await _client
          .put(
            Uri.parse('${ApiEndpoints.baseUrl}$endpoint'),
            headers: headers,
            body: json.encode(body),
          )
          .timeout(const Duration(seconds: 30));

      // Si es 401, intentar refresh y reintentar
      if (response.statusCode == 401) {
        final refreshed = await _tryRefreshToken(isDriver: isDriver);
        if (refreshed) {
          final newHeaders = await _getHeaders(isDriver: isDriver);
          final retryResponse = await _client
              .put(
                Uri.parse('${ApiEndpoints.baseUrl}$endpoint'),
                headers: newHeaders,
                body: json.encode(body),
              )
              .timeout(const Duration(seconds: 30));
          return _handleResponse(retryResponse, isDriver: isDriver);
        }
      }

      return _handleResponse(response, isDriver: isDriver);
    } catch (e) {
      throw _handleError(e);
    }
  }

  // PATCH Request con manejo de cookies
  Future<Map<String, dynamic>> patch(
    String endpoint,
    Map<String, dynamic> body, {
    bool isDriver = false,
  }) async {
    try {
      final headers = await _getHeaders(isDriver: isDriver);
      final response = await _client
          .patch(
            Uri.parse('${ApiEndpoints.baseUrl}$endpoint'),
            headers: headers,
            body: json.encode(body),
          )
          .timeout(const Duration(seconds: 30));

      // Si es 401, intentar refresh y reintentar
      if (response.statusCode == 401) {
        final refreshed = await _tryRefreshToken(isDriver: isDriver);
        if (refreshed) {
          final newHeaders = await _getHeaders(isDriver: isDriver);
          final retryResponse = await _client
              .patch(
                Uri.parse('${ApiEndpoints.baseUrl}$endpoint'),
                headers: newHeaders,
                body: json.encode(body),
              )
              .timeout(const Duration(seconds: 30));
          return _handleResponse(retryResponse, isDriver: isDriver);
        }
      }

      return _handleResponse(response, isDriver: isDriver);
    } catch (e) {
      throw _handleError(e);
    }
  }

  // DELETE Request con manejo de cookies
  Future<Map<String, dynamic>> delete(
    String endpoint, {
    bool isDriver = false,
  }) async {
    try {
      final headers = await _getHeaders(isDriver: isDriver);
      final response = await _client
          .delete(
            Uri.parse('${ApiEndpoints.baseUrl}$endpoint'),
            headers: headers,
          )
          .timeout(const Duration(seconds: 30));

      // Si es 401, intentar refresh y reintentar
      if (response.statusCode == 401) {
        final refreshed = await _tryRefreshToken(isDriver: isDriver);
        if (refreshed) {
          final newHeaders = await _getHeaders(isDriver: isDriver);
          final retryResponse = await _client
              .delete(
                Uri.parse('${ApiEndpoints.baseUrl}$endpoint'),
                headers: newHeaders,
              )
              .timeout(const Duration(seconds: 30));
          return _handleResponse(retryResponse, isDriver: isDriver);
        }
      }

      return _handleResponse(response, isDriver: isDriver);
    } catch (e) {
      throw _handleError(e);
    }
  }

  // Obtener headers con cookies de sesión
  Future<Map<String, String>> _getHeaders({bool isDriver = false}) async {
    final headers = Map<String, String>.from(ApiEndpoints.jsonHeaders);
    final prefs = await SharedPreferences.getInstance();
    String? token;

    if (isDriver) {
      token = prefs.getString('driver_access_token');
    } else {
      token = prefs.getString('access_token');
    }

    if (token != null) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  // Limpiar cookies de sesión

  /// Intenta refrescar el token cuando se recibe un 401
  Future<bool> _tryRefreshToken({bool isDriver = false}) async {
    // Prevenir múltiples refreshes simultáneos
    if (_isRefreshing) {
      print('🔄 [API_CLIENT] Refresh ya en progreso, esperando...');
      // Esperar hasta que termine el refresh actual
      int attempts = 0;
      while (_isRefreshing && attempts < 50) {
        await Future.delayed(const Duration(milliseconds: 100));
        attempts++;
      }
      // Verificar si el refresh fue exitoso
      final prefs = await SharedPreferences.getInstance();
      final token = isDriver 
          ? prefs.getString('driver_access_token')
          : prefs.getString('access_token');
      return token != null;
    }

    _isRefreshing = true;
    
    try {
      print('🔄 [API_CLIENT] Intentando refresh del token ${isDriver ? "de conductor" : "de pasajero"}...');
      
      final prefs = await SharedPreferences.getInstance();
      
      // Obtener refresh token apropiado
      String? refreshToken;
      if (isDriver) {
        refreshToken = prefs.getString('driver_refresh_token') ?? 
                      prefs.getString('refresh_token');
      } else {
        refreshToken = prefs.getString('refresh_token');
      }

      if (refreshToken == null) {
        print('❌ [API_CLIENT] No hay refresh token disponible');
        return false;
      }

      // Determinar endpoint de refresh
      final refreshEndpoint = isDriver 
          ? ApiEndpoints.driverRefresh 
          : ApiEndpoints.refresh;

      // Realizar petición de refresh
      final refreshHeaders = Map<String, String>.from(ApiEndpoints.jsonHeaders);
      final refreshResponse = await _client
          .post(
            Uri.parse('${ApiEndpoints.baseUrl}$refreshEndpoint'),
            headers: refreshHeaders,
            body: json.encode({'refreshToken': refreshToken}),
          )
          .timeout(const Duration(seconds: 30));

      if (refreshResponse.statusCode == 200) {
        final responseData = json.decode(refreshResponse.body);
        final newAccessToken = responseData['data']?['accessToken'] as String?;
        final newRefreshToken = responseData['data']?['refreshToken'] as String?;

        //print('🔄 [API_CLIENT] Refresh response - accessToken: ${newAccessToken != null}, refreshToken: ${newRefreshToken != null}');

        if (newAccessToken != null) {
          // Guardar nuevos tokens
          _accessToken = newAccessToken;
          if (isDriver) {
            await prefs.setString('driver_access_token', newAccessToken);
            print('💾 [API_CLIENT] Driver access token guardado');
            if (newRefreshToken != null) {
              await prefs.setString('driver_refresh_token', newRefreshToken);
              print('💾 [API_CLIENT] Driver refresh token ROTADO y guardado: ${newRefreshToken.substring(0, 20)}...');
            }
          } else {
            await prefs.setString('access_token', newAccessToken);
            print('💾 [API_CLIENT] Passenger access token guardado');
            if (newRefreshToken != null) {
              await prefs.setString('refresh_token', newRefreshToken);
              print('💾 [API_CLIENT] Passenger refresh token ROTADO y guardado: ${newRefreshToken.substring(0, 20)}...');
            } else {
              print('⚠️ [API_CLIENT] Backend NO devolvió nuevo refresh token!');
            }
          }

          print('✅ [API_CLIENT] Token refrescado exitosamente');
          return true;
        }
      } else {
     //   print('❌ [API_CLIENT] Refresh response status: ${refreshResponse.statusCode}');
      print('❌ [API_CLIENT] Refresh response body: ${refreshResponse.body}');
      }

      //print('❌ [API_CLIENT] Falló el refresh del token');
      return false;
    } catch (e) {
      print('❌ [API_CLIENT] Error refrescando token: $e');
      return false;
    } finally {
      _isRefreshing = false;
    }
  }

  Map<String, dynamic> _handleResponse(http.Response response, {bool isDriver = false}) {
    final statusCode = response.statusCode;

    if (statusCode >= 200 && statusCode < 300) {
      try {
        if (response.body.isEmpty) {
          return {};
        }
        final decoded = json.decode(response.body);
        if (decoded is Map<String, dynamic>) {
          return decoded;
        } else {
          throw ApiException(
            message: 'Respuesta inesperada del servidor (no es un objeto JSON)',
            statusCode: statusCode,
          );
        }
      } catch (e) {
        throw ApiException(
          message: 'Error al procesar respuesta del servidor',
          statusCode: statusCode,
        );
      }
    } else {
      _handleHttpError(response, isDriver: isDriver);
    }

    throw ApiException(message: 'Respuesta inesperada del servidor');
  }

  // Manejar errores HTTP específicos
  // MEJORADO: Ahora detecta 'token_expired' del backend para hacer refresh automático
  void _handleHttpError(http.Response response, {bool isDriver = false}) {
    final statusCode = response.statusCode;
    String message = 'Error desconocido';
    String? errorType;

    try {
      final errorBody = json.decode(response.body);
      message = errorBody['message'] ?? message;
      errorType = errorBody['type'] as String?; // NUEVO: capturar tipo de error
    } catch (e) {
      // No hacer nada
    }

    switch (statusCode) {
      case 400:
        throw ValidationException(message: message);
      case 401:
        // MEJORADO: Distinguir entre token expirado vs inválido
        if (errorType == 'token_expired') {
          print('⏰ [API_CLIENT] Token expirado detectado, se intentará refresh automático');
        }
        throw AuthException(message: message);
      case 403:
        throw AuthException(message: 'Acceso denegado');
      case 404:
        throw ApiException(message: 'Recurso no encontrado', statusCode: 404);
      case 409:
        throw ValidationException(message: message);
      case 500:
        throw ServerException(
          message: 'Error interno del servidor',
          statusCode: 500,
        );
      default:
        throw ApiException(message: message, statusCode: statusCode);
    }
  }

  // Manejar errores generales
  Exception _handleError(dynamic error) {
    if (error is ApiException) {
      return error;
    } else if (error is SocketException) {
      return NetworkException(message: 'Sin conexión a internet');
    } else if (error is HttpException) {
      return NetworkException(message: 'Error de red');
    } else {
      return ApiException(message: 'Error inesperado: ${error.toString()}');
    }
  }

  void dispose() {
    _client.close();
  }
}
