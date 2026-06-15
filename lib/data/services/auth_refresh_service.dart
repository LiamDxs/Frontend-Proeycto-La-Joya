import 'dart:async';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:get_it/get_it.dart';
import '../datasources/driver_remote_datasource.dart';
import 'websocket_service.dart';
import 'session_service.dart';

class AuthRefreshService {
  static AuthRefreshService? _instance;
  Timer? _refreshTimer;
  bool _isRefreshing = false;

  static AuthRefreshService get instance {
    _instance ??= AuthRefreshService._();
    return _instance!;
  }

  AuthRefreshService._();

  /// Iniciar refresh automático cada 10 minutos
  /// CORREGIDO: Antes era cada 6 días, inútil para tokens de 15 min
  /// Ahora verifica cada 10 min y renueva si faltan menos de 5 min
  void startAutoRefresh() {
    // Limpiar timer anterior si existe
    stopAutoRefresh();

    print('🔄 [AuthRefresh] Iniciando auto-refresh cada 10 minutos');

    // Ejecutar cada 10 minutos para tokens de 15 min
    // Esto asegura que siempre haya tiempo para renovar antes de expirar
    _refreshTimer = Timer.periodic(
      const Duration(minutes: 10), // CORREGIDO: era Duration(days: 6)
      (_) => _checkAndRefreshIfNeeded(), // Verificar y renovar si necesario
    );

    // También verificar inmediatamente si necesita refresh
    _checkAndRefreshIfNeeded();
  }

  /// Detener refresh automático
  void stopAutoRefresh() {
    if (_refreshTimer != null) {
      _refreshTimer!.cancel();
      _refreshTimer = null;
      print('⏹️ [AuthRefresh] Auto-refresh detenido');
    }
  }

  /// Verificar si el token necesita refresh y ejecutarlo
  Future<void> _checkAndRefreshIfNeeded() async {
    try {
      // ⚠️ IMPORTANTE: Solo refrescar si el usuario actual es CONDUCTOR
      final userType = await SessionService.getUserType();
      if (userType != 'driver') {
        print('🔄 [AuthRefresh] Usuario no es conductor, saltando refresh de conductor');
        return; // No refrescar, los servicios de pasajero se encargan
      }

      final prefs = await SharedPreferences.getInstance();
      final driverToken = prefs.getString('driver_access_token');

      if (driverToken != null) {
        final tokenExpiry = _getTokenExpiry(driverToken);
        final now = DateTime.now().millisecondsSinceEpoch / 1000;
        final timeUntilExpiry = tokenExpiry - now;

        print(
          '🔍 [AuthRefresh] Token expira en ${(timeUntilExpiry / 60).round()} minutos',
        );

        // Solo renovar si expira en menos de 5 minutos (300 segundos)
        // Esto evita renovaciones innecesarias con tokens de 15 minutos
        if (timeUntilExpiry < 300) {
          print(
            '⚠️ [AuthRefresh] Token expira en menos de 5 minutos, renovando...',
          );
          await _performRefresh();
        } else {
          print(
            '✅ [AuthRefresh] Token aún válido por ${(timeUntilExpiry / 60).round()} minutos',
          );
        }
      }
    } catch (e) {
      print('❌ [AuthRefresh] Error verificando expiración: $e');
    }
  }

  /// Realizar refresh del token
  Future<bool> _performRefresh() async {
    if (_isRefreshing) {
      print('🔄 [AuthRefresh] Ya se está ejecutando un refresh, saltando...');
      return false;
    }

    // ⚠️ Verificar tipo de usuario antes de refrescar
    final userType = await SessionService.getUserType();
    if (userType != 'driver') {
      print('🔄 [AuthRefresh] Usuario no es conductor, cancelando refresh de conductor');
      return false;
    }

    _isRefreshing = true;

    try {
      print('🔄 [AuthRefresh] Iniciando refresh del token...');

      final prefs = await SharedPreferences.getInstance();
      final refreshToken = prefs.getString('driver_refresh_token');

      if (refreshToken == null) {
        print('⚠️ [AuthRefresh] No hay refresh token disponible');
        print(
          '🔍 [AuthRefresh] Esto es normal si el backend no envía refresh tokens',
        );
        print(
          '💡 [AuthRefresh] El usuario deberá hacer login nuevamente cuando expire',
        );
        return false;
      }

      // Llamar al endpoint de refresh
      final newAccessToken = await _callRefreshEndpoint();

      if (newAccessToken != null) {
        // Guardar el nuevo token
        await prefs.setString('driver_access_token', newAccessToken);

        // Actualizar sesión persistente
        final session = await SessionService.getDriverSession();
        if (session != null) {
          await SessionService.saveDriverSession(
            conductorId: session['conductorId'],
            accessToken: newAccessToken,
            driverData: jsonDecode(session['driverData'] ?? '{}'),
          );
        }

        // Re-autenticar el WebSocket
        await _reAuthWebSocket(newAccessToken);

        print('✅ [AuthRefresh] Token renovado exitosamente');
        return true;
      } else {
        print('❌ [AuthRefresh] Falló el refresh, requiere login');
        return false;
      }
    } catch (e) {
      print('❌ [AuthRefresh] Error en refresh: $e');
      return false;
    } finally {
      _isRefreshing = false;
    }
  }

  /// Llamar al endpoint de refresh
  Future<String?> _callRefreshEndpoint() async {
    try {
      final driverDataSource = GetIt.instance<DriverRemoteDataSource>();
      final result = await driverDataSource.refreshToken();

      return result;
    } catch (e) {
      print('❌ [AuthRefresh] Error llamando refresh endpoint: $e');
      return null;
    }
  }

  /// Re-autenticar el WebSocket con el nuevo token
  /// CORREGIDO: Ahora reconecta completamente el WebSocket en lugar de solo emitir 'auth'
  /// El middleware del WebSocket valida el token en el handshake, no en eventos
  Future<void> _reAuthWebSocket(String newToken) async {
    try {
      final webSocketService = GetIt.instance<WebSocketService>();

      if (webSocketService.isConnected) {
        print('🔄 [AuthRefresh] Reconectando WebSocket con token fresco...');

        // Obtener conductor ID
        final session = await SessionService.getDriverSession();
        final conductorId = session?['conductorId'];

        if (conductorId != null) {
          // ✅ CORREGIDO: Desconectar y reconectar completamente
          // Solo emitir 'auth' NO funciona porque el middleware
          // valida el token en el handshake inicial, no en eventos posteriores
          await webSocketService.disconnect();
          
          // Esperar un momento antes de reconectar
          await Future.delayed(const Duration(milliseconds: 500));
          
          // Reconectar con el nuevo token
          final success = await webSocketService.connectDriver(conductorId, newToken);
          
          if (success) {
            print('✅ [AuthRefresh] WebSocket de conductor reconectado con token fresco');
          } else {
            print('❌ [AuthRefresh] Falló la reconexión del WebSocket de conductor');
          }
        }
      }
    } catch (e) {
      print('❌ [AuthRefresh] Error re-autenticando WebSocket: $e');
    }
  }

  /// Extraer expiración del token JWT
  double _getTokenExpiry(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return 0;

      final payload = parts[1];

      // Añadir padding si es necesario
      String paddedPayload = payload;
      while (paddedPayload.length % 4 != 0) {
        paddedPayload += '=';
      }

      // Decodificar base64
      final decoded = base64Decode(paddedPayload);
      final decodedString = utf8.decode(decoded);
      final payloadMap = jsonDecode(decodedString);

      return (payloadMap['exp'] ?? 0).toDouble();
    } catch (e) {
      print('❌ [AuthRefresh] Error decodificando token: $e');
      return 0;
    }
  }

  /// Refresh manual (para llamar desde la UI)
  Future<bool> manualRefresh() async {
    print('🔄 [AuthRefresh] Refresh manual solicitado');
    return await _performRefresh();
  }

  /// Verificar si el token está próximo a expirar
  Future<bool> isTokenNearExpiry() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final driverToken = prefs.getString('driver_access_token');

      if (driverToken == null) return true;

      final tokenExpiry = _getTokenExpiry(driverToken);
      final now = DateTime.now().millisecondsSinceEpoch / 1000;

      // Consideramos "próximo a expirar" si faltan menos de 24 horas
      return (tokenExpiry - now) < 86400;
    } catch (e) {
      print('❌ [AuthRefresh] Error verificando expiración: $e');
      return true;
    }
  }

  /// Limpiar y detener todo
  void dispose() {
    stopAutoRefresh();
    _instance = null;
  }
}
