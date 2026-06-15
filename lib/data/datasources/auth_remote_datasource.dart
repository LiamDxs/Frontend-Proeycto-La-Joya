import 'package:get_it/get_it.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_endpoints.dart';
import '../models/auth_response_model.dart';
import '../models/user_model.dart';
import '../models/api_response_model.dart';
import '../services/passenger_session_service.dart';
import '../services/websocket_service.dart';

/// Servicio encargado de gestionar todas las operaciones de autenticación
/// que requieren comunicación remota con el backend
class AuthRemoteDataSource {
  final ApiClient _apiClient;

  /// Constructor que permite inyectar un ApiClient personalizado (útil para testing)
  AuthRemoteDataSource({ApiClient? apiClient})
    : _apiClient = apiClient ?? ApiClient();

  /// Envía un código de verificación al número de teléfono proporcionado.
  Future<SendCodeResponse> sendCode(String phone) async {
    //print(' [AUTH_REMOTE] Enviando código para: $phone');
    //print(' [AUTH_REMOTE] Endpoint: ${ApiEndpoints.sendCode}');
    //print(' [AUTH_REMOTE] Base URL: ${ApiEndpoints.baseUrl}');

    final response = await _apiClient.post(ApiEndpoints.sendCode, {
      'telefono': phone,
    });

    //print(' [AUTH_REMOTE] Respuesta recibida: $response');

    final apiResponse = ApiResponse.fromJson(response, null);
    return SendCodeResponse.fromJson(response);
  }

  /// Verifica el código recibido por el usuario para el número de teléfono dado.
  Future<VerifyCodeResponse> verifyCode(String phone, String code) async {
    final response = await _apiClient.post(ApiEndpoints.verifyCode, {
      'telefono': phone,
      'codigo': code,
    });

    return VerifyCodeResponse.fromJson(response);
  }

  /// Registra un nuevo usuario con los datos proporcionados.
  Future<UserModel> register({
    required String phone,
    required String tempToken,
    required String password,
    required String fullName,
    String? email,
    String? profilePhoto,
  }) async {
    final response = await _apiClient.post(ApiEndpoints.register, {
      'telefono': phone,
      'tempToken': tempToken,
      'password': password,
      'nombre_completo': fullName,
      if (email != null) 'email': email,
      if (profilePhoto != null) 'foto_perfil': profilePhoto,
    });

    // Extraer y guardar el token del registro
    final accessToken = response['data']['accessToken'] as String?;
    final refreshToken = response['data']['refreshToken'] as String?;

    //print(
    //  '🔑 [AUTH_REMOTE] Token de registro extraído: ${accessToken?.substring(0, 20)}...',
    //);

    if (accessToken != null) {
      await _apiClient.saveTokens(
        accessToken: accessToken,
        refreshToken: refreshToken,
      );
      print('✅ [AUTH_REMOTE] Token de registro guardado en ApiClient');
    } else {
      print(
        '❌ [AUTH_REMOTE] No se encontró accessToken en respuesta de registro',
      );
    }

    final loginResponse = LoginResponse.fromJson(response);
    return loginResponse.user;
  }

  /// Inicia sesión con el número de teléfono y contraseña.
  Future<UserModel> login(String phone, String password) async {
    final response = await _apiClient.post(ApiEndpoints.login, {
      'telefono': phone,
      'password': password,
    });
    // 1. Extraer el token de la respuesta JSON
    final accessToken = response['data']['accessToken'] as String?;
    final refreshToken = response['data']['refreshToken'] as String?;

    print(
      '🔑 [AUTH_REMOTE] Token extraído: ${accessToken?.substring(0, 20)}...',
    );

    if (accessToken != null) {
      await _apiClient.saveTokens(
        accessToken: accessToken,
        refreshToken: refreshToken,
      );
      print('✅ [AUTH_REMOTE] Token guardado en ApiClient');
    } else {
      print('❌ [AUTH_REMOTE] No se encontró accessToken en la respuesta');
    }

    final loginResponse = LoginResponse.fromJson(response);
    return loginResponse.user;
  }

  /// Solicita el envío de un código para recuperar la contraseña.
  Future<void> forgotPassword(String phone) async {
    await _apiClient.post(ApiEndpoints.forgotPassword, {'telefono': phone});
  }

  /// Restablece la contraseña usando el código recibido y la nueva contraseña.
  Future<void> resetPassword(
    String phone,
    String code,
    String newPassword,
  ) async {
    await _apiClient.post(ApiEndpoints.resetPassword, {
      'telefono': phone,
      'codigo': code,
      'nuevaPassword': newPassword,
    });
  }

  /// Obtiene los datos del usuario actualmente autenticado.
  Future<UserModel> getCurrentUser() async {
    final response = await _apiClient.get(ApiEndpoints.profile);
    return UserModel.fromJson(response['data'] ?? {});
  }

  /// Cierra la sesión del usuario en el backend.
  Future<void> logout() async {
    await _apiClient.post(ApiEndpoints.logout, {});
  }

  /// Actualiza el perfil del usuario (nombre y email)
  Future<UserModel> updateProfile({
    required String nombreCompleto,
    String? email,
  }) async {

    final response = await _apiClient.put(ApiEndpoints.updateProfile, {
      'nombreCompleto': nombreCompleto,
      if (email != null && email.isNotEmpty) 'email': email,
    });

    print('✅ [AUTH_REMOTE] Perfil actualizado exitosamente');

    final userData = response['data']['user'] ?? {};
    return UserModel.fromJson(userData);
  }

  /// Refresca el token de autenticación.
  /// MEJORADO: Ahora guarda el nuevo refresh token rotado del backend (sliding window)
  /// Retorna true si la operación fue exitosa.
  Future<bool> refreshToken() async {
    try {
      //print('🔄 [AUTH_REMOTE] Iniciando refresh de token de pasajero...');
      
      final storedRefreshToken = await _apiClient.getRefreshToken();
      
      //print('🔍 [AUTH_REMOTE] Refresh token encontrado: ${storedRefreshToken != null ? '${storedRefreshToken.substring(0, 50)}...' : 'NULL'}');

      if (storedRefreshToken == null) {
        //print('❌ [AUTH_REMOTE] No hay refresh token almacenado');
        return false;
      }

      // print('🌐 [AUTH_REMOTE] Enviando request a ${ApiEndpoints.refresh}');
      
      final response = await _apiClient.post(ApiEndpoints.refresh, {
        'refreshToken': storedRefreshToken,
      });

    

      final accessToken = response['data']?['accessToken'] as String?;
      final newRefreshToken = response['data']?['refreshToken'] as String?;

      //print('🔑 [AUTH_REMOTE] Nuevo access token: ${accessToken != null ? '${accessToken.substring(0, 30)}...' : 'NULL'}');
      //print('🔑 [AUTH_REMOTE] Nuevo refresh token: ${newRefreshToken != null ? '${newRefreshToken.substring(0, 50)}...' : 'NULL (⚠️ IMPORTANTE!)'}');

      if (accessToken != null) {
        // ✅ GUARDAR AMBOS TOKENS
        print('💾 [AUTH_REMOTE] Guardando tokens...');
        await _apiClient.saveTokens(
          accessToken: accessToken,
          refreshToken: newRefreshToken,
        );
        
        print('✅ [AUTH_REMOTE] Tokens guardados exitosamente');
        
        if (newRefreshToken != null) {
       //   print('🔄 [AUTH_REMOTE] ✅ Refresh token rotado y guardado (sliding window activo)');
          // Verificar que se guardó correctamente
          final verifyToken = await _apiClient.getRefreshToken();
        //  print('🔍 [AUTH_REMOTE] Verificación: Token guardado = ${verifyToken?.substring(0, 50)}...');
          if (verifyToken == newRefreshToken) {
         //   print('✅ [AUTH_REMOTE] Token verificado correctamente - coincide con el nuevo');
          } else {
          //  print('⚠️ [AUTH_REMOTE] TOKEN NO COINCIDE! Guardado: ${verifyToken?.substring(0, 30)}..., Esperado: ${newRefreshToken.substring(0, 30)}...');
          }
        } else {
         // print('⚠️ [AUTH_REMOTE] ⚠️ Backend NO devolvió nuevo refresh token - usando el anterior');
        }
        
        // ✅ RECONECTAR WEBSOCKET CON EL NUEVO TOKEN
        await _reconnectWebSocketWithNewToken(accessToken);
        
        return true;
      }

      // print('❌ [AUTH_REMOTE] No se recibió access token en la respuesta');
      return false;
    } catch (e) {
      print('❌ [AUTH_REMOTE] Stack trace: ${StackTrace.current}');
      return false;
    }
  }

  /// Reconecta el WebSocket con el nuevo token después del refresh
  Future<void> _reconnectWebSocketWithNewToken(String newToken) async {
    try {
      print('🔌 [AUTH_REMOTE] Reconectando WebSocket con nuevo token...');
      
      final webSocketService = GetIt.instance<WebSocketService>();
      
      // Verificar si hay un pasajero conectado
      if (webSocketService.userId != null) {
        await webSocketService.connectPassenger(webSocketService.userId!, newToken);
      //  print('✅ [AUTH_REMOTE] WebSocket reconectado con nuevo token');
      } else {
        print('ℹ️ [AUTH_REMOTE] No hay usuario conectado al WebSocket');
      }
    } catch (e) {
      print('⚠️ [AUTH_REMOTE] Error reconectando WebSocket: $e');
      // No lanzamos error para no interrumpir el flujo de refresh
    }
  }
}
