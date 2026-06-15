import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api_endpoints.dart';

/// Interceptor que maneja automáticamente el refresh de tokens JWT
/// cuando se recibe un error 401 (Unauthorized)
class AuthInterceptor extends Interceptor {
  final Dio _dio;
  bool _isRefreshing = false;
  final List<({RequestOptions requestOptions, ErrorInterceptorHandler handler})> _pendingRequests = [];

  AuthInterceptor(this._dio);

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    // Obtener el token apropiado según el tipo de usuario
    final prefs = await SharedPreferences.getInstance();
    String? token;

    // Determinar si es una petición de conductor o pasajero
    final isDriverRequest = options.path.contains('/conductor-auth/') ||
        options.path.contains('/driver/') ||
        options.extra['isDriver'] == true;

    if (isDriverRequest) {
      token = prefs.getString('driver_access_token');
    } else {
      token = prefs.getString('access_token');
    }

    // Agregar token al header si existe
    if (token != null) {
      options.headers['Authorization'] = 'Bearer $token';
    }

    handler.next(options);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    // Solo manejar errores 401 (Unauthorized)
    if (err.response?.statusCode == 401) {
      print('🔐 [AuthInterceptor] Error 401 detectado, intentando refresh...');

      // Determinar tipo de usuario
      final isDriverRequest = err.requestOptions.path.contains('/conductor-auth/') ||
          err.requestOptions.path.contains('/driver/') ||
          err.requestOptions.extra['isDriver'] == true;

      // Si ya se está refrescando, agregar esta petición a la cola
      if (_isRefreshing) {
        print('🔄 [AuthInterceptor] Refresh en progreso, encolando petición...');
        _pendingRequests.add((requestOptions: err.requestOptions, handler: handler));
        return;
      }

      // Intentar refresh del token
      final refreshSuccess = await _refreshToken(isDriverRequest);

      if (refreshSuccess) {
        print('✅ [AuthInterceptor] Token refrescado exitosamente, reintentando petición...');

        // Reintentar todas las peticiones pendientes
        await _retryPendingRequests(isDriverRequest);

        // Reintentar la petición original
        await _retryRequest(err.requestOptions, handler, isDriverRequest);
      } else {
        print('❌ [AuthInterceptor] Falló el refresh, limpiando tokens...');
        await _clearTokens(isDriverRequest);
        
        // Rechazar todas las peticiones pendientes
        _rejectPendingRequests();
        
        // Rechazar la petición original
        handler.reject(err);
      }
    } else {
      // Para otros errores, pasar al siguiente handler
      handler.next(err);
    }
  }

  /// Refresca el token de autenticación
  Future<bool> _refreshToken(bool isDriver) async {
    if (_isRefreshing) {
      return false;
    }

    _isRefreshing = true;

    try {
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
        print('❌ [AuthInterceptor] No hay refresh token disponible');
        return false;
      }

      print('🔄 [AuthInterceptor] Refrescando token ${isDriver ? "de conductor" : "de pasajero"}...');

      // Determinar endpoint de refresh
      final refreshEndpoint = isDriver 
          ? ApiEndpoints.driverRefresh 
          : ApiEndpoints.refresh;

      // Realizar petición de refresh
      final response = await _dio.post(
        refreshEndpoint,
        data: {'refreshToken': refreshToken},
        options: Options(
          headers: {
            'Content-Type': 'application/json',
            'ngrok-skip-browser-warning': 'true',
          },
        ),
      );

      if (response.statusCode == 200) {
        final data = response.data;
        final newAccessToken = data['data']?['accessToken'] as String?;
        final newRefreshToken = data['data']?['refreshToken'] as String?;

        if (newAccessToken != null) {
          // Guardar nuevos tokens
          if (isDriver) {
            await prefs.setString('driver_access_token', newAccessToken);
            if (newRefreshToken != null) {
              await prefs.setString('driver_refresh_token', newRefreshToken);
            }
          } else {
            await prefs.setString('access_token', newAccessToken);
            if (newRefreshToken != null) {
              await prefs.setString('refresh_token', newRefreshToken);
            }
          }

          print('✅ [AuthInterceptor] Token refrescado y guardado exitosamente');
          return true;
        }
      }

      return false;
    } catch (e) {
      print('❌ [AuthInterceptor] Error refrescando token: $e');
      return false;
    } finally {
      _isRefreshing = false;
    }
  }

  /// Reintenta una petición con el nuevo token
  Future<void> _retryRequest(
    RequestOptions requestOptions,
    ErrorInterceptorHandler handler,
    bool isDriver,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      String? token;

      if (isDriver) {
        token = prefs.getString('driver_access_token');
      } else {
        token = prefs.getString('access_token');
      }

      if (token == null) {
        handler.reject(DioException(
          requestOptions: requestOptions,
          error: 'No hay token disponible después del refresh',
        ));
        return;
      }

      // Actualizar headers con el nuevo token
      requestOptions.headers['Authorization'] = 'Bearer $token';

      // Reintentar la petición
      final response = await _dio.fetch(requestOptions);
      handler.resolve(response);
    } catch (e) {
      handler.reject(DioException(
        requestOptions: requestOptions,
        error: e,
      ));
    }
  }

  /// Reintenta todas las peticiones pendientes
  Future<void> _retryPendingRequests(bool isDriver) async {
    final prefs = await SharedPreferences.getInstance();
    String? token;

    if (isDriver) {
      token = prefs.getString('driver_access_token');
    } else {
      token = prefs.getString('access_token');
    }

    if (token == null) return;

    final pending = List.from(_pendingRequests);
    _pendingRequests.clear();

    for (final pendingRequest in pending) {
      try {
        pendingRequest.requestOptions.headers['Authorization'] = 'Bearer $token';
        final response = await _dio.fetch(pendingRequest.requestOptions);
        pendingRequest.handler.resolve(response);
      } catch (e) {
        pendingRequest.handler.reject(DioException(
          requestOptions: pendingRequest.requestOptions,
          error: e,
        ));
      }
    }
  }

  /// Rechaza todas las peticiones pendientes
  void _rejectPendingRequests() {
    final pending = List.from(_pendingRequests);
    _pendingRequests.clear();

    for (final pendingRequest in pending) {
      pendingRequest.handler.reject(DioException(
        requestOptions: pendingRequest.requestOptions,
        error: 'Token refresh falló',
      ));
    }
  }

  /// Limpia los tokens cuando el refresh falla
  Future<void> _clearTokens(bool isDriver) async {
    final prefs = await SharedPreferences.getInstance();
    
    if (isDriver) {
      await prefs.remove('driver_access_token');
      await prefs.remove('driver_refresh_token');
    } else {
      await prefs.remove('access_token');
      await prefs.remove('refresh_token');
    }
  }
}

