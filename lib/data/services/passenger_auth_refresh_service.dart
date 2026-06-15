import 'dart:async';
import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'token_validator.dart';
import '../datasources/auth_remote_datasource.dart';
import 'websocket_service.dart';
import 'session_service.dart';

/// Servicio de auto-refresh de tokens para pasajeros
class PassengerAuthRefreshService {
  static final PassengerAuthRefreshService _instance = PassengerAuthRefreshService._internal();
  static PassengerAuthRefreshService get instance => _instance;
  
  PassengerAuthRefreshService._internal();
  
  Timer? _refreshTimer;
  bool _isRefreshing = false;
  
  /// Intervalo de verificación: cada 5 minutos (más frecuente para evitar expiración)
  static const Duration _checkInterval = Duration(minutes: 5);
  
  /// Margen de seguridad en segundos: renovar si faltan menos de 3 minutos para expirar
  static const int _expirationMarginSeconds = 180; // 3 minutos
  
  /// Inicia el servicio de auto-refresh
  void startAutoRefresh() {
    print('🔄 [PassengerAuthRefresh] Iniciando servicio de auto-refresh de tokens');
    
    // Cancelar timer anterior si existe
    _refreshTimer?.cancel();
    
    // Verificar inmediatamente al iniciar
    _checkAndRefreshIfNeeded();
    
    // Configurar verificación periódica cada 5 minutos
    _refreshTimer = Timer.periodic(_checkInterval, (_) {
      _checkAndRefreshIfNeeded();
    });
  }
  
  /// Detiene el servicio de auto-refresh
  void stopAutoRefresh() {
    print('⏹️ [PassengerAuthRefresh] Deteniendo servicio de auto-refresh');
    _refreshTimer?.cancel();
    _refreshTimer = null;
  }
  
  /// Verifica si el token necesita ser renovado y lo renueva si es necesario
  Future<void> _checkAndRefreshIfNeeded() async {
    if (_isRefreshing) {
      print('🔄 [PassengerAuthRefresh] Ya hay un refresh en progreso, ignorando...');
      return;
    }
    
    try {
      // ⚠️ IMPORTANTE: Solo refrescar si el usuario actual es PASAJERO
      final userType = await SessionService.getUserType();
      if (userType == 'driver') {
        print('🔄 [PassengerAuthRefresh] Usuario es conductor, saltando refresh de pasajero');
        return; // No refrescar, el AuthRefreshService del conductor se encarga
      }

      final prefs = await SharedPreferences.getInstance();
      final accessToken = prefs.getString('access_token');
      final refreshToken = prefs.getString('refresh_token');
      
      print('🔍 [PassengerAuthRefresh] Verificando tokens...');
      print('   - Access token presente: ${accessToken != null && accessToken.isNotEmpty}');
      print('   - Refresh token presente: ${refreshToken != null && refreshToken.isNotEmpty}');
      
      if (accessToken == null || accessToken.isEmpty) {
        print('⚠️ [PassengerAuthRefresh] No hay access token, el usuario no está logueado');
        return;
      }
      
      if (refreshToken == null || refreshToken.isEmpty) {
        print('⚠️ [PassengerAuthRefresh] No hay refresh token disponible');
        return;
      }
      
      // Verificar si el token está expirado o próximo a expirar
      final isExpired = TokenValidator.isTokenExpired(accessToken);
      final isAboutToExpire = _isTokenAboutToExpire(accessToken);
      
      if (isExpired) {
        print('⚠️ [PassengerAuthRefresh] Token EXPIRADO, renovando inmediatamente...');
        await _performRefresh();
      } else if (isAboutToExpire) {
        print('🔄 [PassengerAuthRefresh] Token próximo a expirar (menos de 3 min), renovando preventivamente...');
        await _performRefresh();
      } else {
        final tokenInfo = TokenValidator.getTokenInfo(accessToken);
        if (tokenInfo != null && tokenInfo['exp'] != null) {
          final expDate = DateTime.fromMillisecondsSinceEpoch(tokenInfo['exp'] * 1000);
          final remaining = expDate.difference(DateTime.now());
          print('✅ [PassengerAuthRefresh] Token válido, expira en: ${remaining.inMinutes} minutos');
        } else {
          print('✅ [PassengerAuthRefresh] Token válido');
        }
      }
    } catch (e) {
      print('❌ [PassengerAuthRefresh] Error verificando token: $e');
    }
  }
  
  /// Verifica si el token está próximo a expirar (dentro del margen de seguridad)
  bool _isTokenAboutToExpire(String token) {
    try {
      final tokenInfo = TokenValidator.getTokenInfo(token);
      if (tokenInfo == null || tokenInfo['exp'] == null) {
        return true; // Si no podemos leer el token, asumimos que necesita refresh
      }
      
      final exp = tokenInfo['exp'] as int;
      final expirationDate = DateTime.fromMillisecondsSinceEpoch(exp * 1000);
      final now = DateTime.now();
      final timeUntilExpiration = expirationDate.difference(now).inSeconds;
      
      print('🔍 [PassengerAuthRefresh] Tiempo hasta expiración: $timeUntilExpiration segundos');
      
      // Renovar si faltan menos de 3 minutos (180 segundos)
      return timeUntilExpiration < _expirationMarginSeconds;
    } catch (e) {
      print('❌ [PassengerAuthRefresh] Error calculando expiración: $e');
      return true;
    }
  }
  
  /// Realiza el refresh del token
  Future<bool> _performRefresh() async {
    if (_isRefreshing) return false;
    
    _isRefreshing = true;
    
    try {
      // ⚠️ Verificar tipo de usuario antes de refrescar
      final userType = await SessionService.getUserType();
      if (userType == 'driver') {
        print('🔄 [PassengerAuthRefresh] Usuario es conductor, cancelando refresh de pasajero');
        _isRefreshing = false;
        return false;
      }

      print('🔄 [PassengerAuthRefresh] Iniciando refresh de token...');
      
      // Obtener el datasource de autenticación
      // Verificar si está registrado antes de intentar obtenerlo
      if (!GetIt.instance.isRegistered<AuthRemoteDataSource>()) {
        print('⚠️ [PassengerAuthRefresh] AuthRemoteDataSource no está registrado en GetIt, saltando refresh');
        _isRefreshing = false;
        return false;
      }
      
      final authDataSource = GetIt.instance<AuthRemoteDataSource>();
      
      // Realizar el refresh (retorna bool, el token se guarda internamente)
      final success = await authDataSource.refreshToken();
      
      if (success) {
        print('✅ [PassengerAuthRefresh] Token renovado exitosamente');
        
        // Obtener el nuevo token guardado
        final prefs = await SharedPreferences.getInstance();
        final newToken = prefs.getString('access_token');
        
        if (newToken != null && newToken.isNotEmpty) {
          // Verificar que el nuevo token sea válido
          final newTokenInfo = TokenValidator.getTokenInfo(newToken);
          if (newTokenInfo != null && newTokenInfo['exp'] != null) {
            final expDate = DateTime.fromMillisecondsSinceEpoch(newTokenInfo['exp'] * 1000);
            print('✅ [PassengerAuthRefresh] Nuevo token expira: $expDate');
          }
          
          // Reconectar WebSocket con el nuevo token
          await _reconnectWebSocketWithNewToken(newToken);
        }
        
        _isRefreshing = false;
        return true;
      } else {
        print('❌ [PassengerAuthRefresh] Falló la renovación del token');
        _isRefreshing = false;
        return false;
      }
    } catch (e) {
      print('❌ [PassengerAuthRefresh] Error durante el refresh: $e');
      _isRefreshing = false;
      return false;
    }
  }
  
  /// Reconecta el WebSocket con el nuevo token
  Future<void> _reconnectWebSocketWithNewToken(String newToken) async {
    try {
      print('🔌 [PassengerAuthRefresh] Reconectando WebSocket con nuevo token...');
      
      final webSocketService = WebSocketService();
      
      // Desconectar completamente el socket actual
      await webSocketService.disconnect();
      
      // Esperar un momento para asegurar desconexión limpia
      await Future.delayed(const Duration(milliseconds: 500));
      
      // Reconectar con el nuevo token
      final prefs = await SharedPreferences.getInstance();
      final userId = prefs.getString('user_id');
      
      if (userId != null && userId.isNotEmpty) {
        await webSocketService.connectPassenger(userId, newToken);
        print('✅ [PassengerAuthRefresh] WebSocket reconectado exitosamente');
      } else {
        print('⚠️ [PassengerAuthRefresh] No se pudo reconectar WebSocket: userId no disponible');
      }
    } catch (e) {
      print('❌ [PassengerAuthRefresh] Error reconectando WebSocket: $e');
    }
  }
  
  /// Fuerza un refresh inmediato del token
  Future<bool> forceRefresh() async {
    print('🔄 [PassengerAuthRefresh] Forzando refresh de token...');
    return await _performRefresh();
  }
  
  /// Verifica si el servicio está activo
  bool get isActive => _refreshTimer != null && _refreshTimer!.isActive;
}
