import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../datasources/auth_local_datasource.dart';
import '../datasources/auth_remote_datasource.dart';
import '../../domain/entities/user_entity.dart';
import '../models/user_model.dart';
import 'token_validator.dart';
import 'session_service.dart';

/// Gestor de estado de autenticación similar a Firebase Auth
/// Maneja la persistencia automática y verificación de sesión
class AuthStateManager extends ChangeNotifier {
  static const String _sessionValidKey = 'session_valid';
  static const String _sessionTimestampKey = 'session_timestamp';
  static const String _tokenExpiryKey = 'token_expiry';

  final AuthLocalDataSource _localDataSource;
  final AuthRemoteDataSource _remoteDataSource;

  UserEntity? _currentUser;
  bool _isInitialized = false;
  Timer? _tokenRefreshTimer;

  AuthStateManager({
    required AuthLocalDataSource localDataSource,
    required AuthRemoteDataSource remoteDataSource,
  }) : _localDataSource = localDataSource,
       _remoteDataSource = remoteDataSource;

  UserEntity? get currentUser => _currentUser;
  bool get isAuthenticated => _currentUser != null;
  bool get isInitialized => _isInitialized;

  /// Inicializa el estado de autenticación al arrancar la app
  Future<void> initialize() async {
    try {
      print('🔐 AuthStateManager - Inicializando...');

      // Verificar tipo de usuario primero
      final userType = await SessionService.getUserType();
      if (userType == 'driver') {
        print('🔐 [AuthStateManager] Usuario es conductor, AuthStateManager no gestionará tokens');
        _isInitialized = true;
        notifyListeners();
        return;
      }

      // Verificar si hay una sesión válida guardada
      final hasValidSession = await _hasValidSession();

      if (hasValidSession) {
        print('🔐 Sesión válida encontrada, cargando usuario...');
        await _loadUserFromLocal();

        if (_currentUser != null) {
          print('🔐 Usuario cargado: ${_currentUser!.fullName}');
          await _scheduleTokenRefresh();
        }
      } else {
        print('🔐 No hay sesión válida, limpiando datos...');
        await _clearInvalidSession();
      }

      _isInitialized = true;
      notifyListeners();
    } catch (e) {
      print('🔐 Error inicializando AuthStateManager: $e');
      await _clearInvalidSession();
      _isInitialized = true;
      notifyListeners();
    }
  }

  /// Establece un usuario autenticado y persiste la sesión
  Future<void> setAuthenticatedUser(UserEntity user) async {
    try {
      _currentUser = user;

      // Marcar sesión como válida con timestamp
      await _markSessionValid();

      // Programar refresh de token
      await _scheduleTokenRefresh();

      print('🔐 Usuario autenticado y sesión persistida: ${user.fullName}');
      notifyListeners();
    } catch (e) {
      print('🔐 Error estableciendo usuario autenticado: $e');
    }
  }

  /// Cierra la sesión y limpia todos los datos
  Future<void> signOut() async {
    try {
      // Cancelar timer de refresh
      _tokenRefreshTimer?.cancel();

      // Limpiar datos locales
      await _localDataSource.clearAll();
      await _clearSessionMarkers();

      // Intentar logout remoto (no crítico si falla)
      try {
        await _remoteDataSource.logout();
      } catch (e) {
        print('🔐 Warning: Error en logout remoto: $e');
      }

      _currentUser = null;
      print('🔐 Sesión cerrada completamente');
      notifyListeners();
    } catch (e) {
      print('🔐 Error cerrando sesión: $e');
    }
  }

  /// Verifica si hay una sesión válida guardada
  Future<bool> _hasValidSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // Verificar marcador de sesión válida
      final isSessionValid = prefs.getBool(_sessionValidKey) ?? false;
      if (!isSessionValid) return false;

      // Verificar timestamp de sesión (máximo 30 días)
      final sessionTimestamp = prefs.getInt(_sessionTimestampKey) ?? 0;
      final now = DateTime.now().millisecondsSinceEpoch;
      final daysSinceSession = (now - sessionTimestamp) / (1000 * 60 * 60 * 24);

      if (daysSinceSession > 30) {
        print(
          '🔐 Sesión expirada por tiempo (${daysSinceSession.toStringAsFixed(1)} días)',
        );
        return false;
      }

      // Verificar que existan tokens
      final accessToken = await _localDataSource.getAccessToken();
      final user = await _localDataSource.getUser();

      return accessToken != null && user != null;
    } catch (e) {
      print('🔐 Error verificando sesión válida: $e');
      return false;
    }
  }

  /// Carga el usuario desde almacenamiento local
  Future<void> _loadUserFromLocal() async {
    try {
      final userModel = await _localDataSource.getUser();
      if (userModel != null) {
        _currentUser = _mapToEntity(userModel);
      }
    } catch (e) {
      print('🔐 Error cargando usuario local: $e');
    }
  }

  /// Marca la sesión como válida con timestamp
  Future<void> _markSessionValid() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_sessionValidKey, true);
      await prefs.setInt(
        _sessionTimestampKey,
        DateTime.now().millisecondsSinceEpoch,
      );

      // Obtener expiración del accessToken
      final accessToken = await _localDataSource.getAccessToken();
      if (accessToken != null) {
        final tokenInfo = TokenValidator.getTokenInfo(accessToken);
        final exp = tokenInfo?['exp'];

        if (exp is int) {
          await prefs.setInt(_tokenExpiryKey, exp * 1000);
        } else {
          // Fallback a 24 horas si no existe el claim exp
          final tokenExpiry = DateTime.now().add(const Duration(hours: 24));
          await prefs.setInt(
            _tokenExpiryKey,
            tokenExpiry.millisecondsSinceEpoch,
          );
        }
      }
    } catch (e) {
      print('🔐 Error marcando sesión válida: $e');
    }
  }

  /// Limpia marcadores de sesión
  Future<void> _clearSessionMarkers() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_sessionValidKey);
      await prefs.remove(_sessionTimestampKey);
      await prefs.remove(_tokenExpiryKey);
    } catch (e) {
      print('🔐 Error limpiando marcadores de sesión: $e');
    }
  }

  /// Limpia sesión inválida
  Future<void> _clearInvalidSession() async {
    try {
      await _localDataSource.clearAll();
      await _clearSessionMarkers();
      _currentUser = null;
    } catch (e) {
      print('🔐 Error limpiando sesión inválida: $e');
    }
  }

  /// Programa el refresh automático del token
  Future<void> _scheduleTokenRefresh() async {
    try {
      _tokenRefreshTimer?.cancel();

      // ⚠️ No programar refresh si el usuario es conductor
      final userType = await SessionService.getUserType();
      if (userType == 'driver') {
        print('🔐 [AuthStateManager] Usuario es conductor, no programar refresh de pasajero');
        return;
      }

      final prefs = await SharedPreferences.getInstance();
      final tokenExpiry = prefs.getInt(_tokenExpiryKey) ?? 0;
      final now = DateTime.now().millisecondsSinceEpoch;

      // Tiempo para refrescar el token antes de que expire. Usamos 1 minuto
      // de margen para tokens de corta duración (15 minutos actualmente).
      const refreshMarginMs = 60 * 1000; // 1 minuto
      final timeUntilExpiry = tokenExpiry - now;
      final timeUntilRefresh = timeUntilExpiry - refreshMarginMs;

      if (timeUntilRefresh > 0) {
        _tokenRefreshTimer = Timer(
          Duration(milliseconds: timeUntilRefresh),
          _refreshToken,
        );

        final minutes = timeUntilRefresh / (1000 * 60);
        print(
          '🔐 Token refresh programado en ${minutes.toStringAsFixed(1)} minutos',
        );
      } else {
        // Token ya expirado o por expirar, refresh inmediato
        await _refreshToken();
      }
    } catch (e) {
      print('🔐 Error programando refresh de token: $e');
    }
  }

  /// Refresca el token de autenticación
  Future<void> _refreshToken() async {
    try {
      // ⚠️ IMPORTANTE: Solo refrescar si el usuario actual es PASAJERO
      // AuthStateManager usa AuthRemoteDataSource que llama a /api/auth/refresh
      // Si el usuario es conductor, no debemos usar este refresh
      final userType = await SessionService.getUserType();
      if (userType == 'driver') {
        print('🔐 [AuthStateManager] Usuario es conductor, saltando refresh de pasajero');
        _tokenRefreshTimer?.cancel();
        return; // No refrescar, el AuthRefreshService del conductor se encarga
      }

      print('🔐 [AuthStateManager] Refrescando token de pasajero...');

      final success = await _remoteDataSource.refreshToken();

      if (success) {
        // Actualizar timestamp de sesión
        await _markSessionValid();
        // Programar siguiente refresh
        await _scheduleTokenRefresh();
        print('🔐 [AuthStateManager] Token de pasajero refrescado exitosamente');
      } else {
        print('🔐 [AuthStateManager] Refresh falló, reintentando en 1 minuto');
        _tokenRefreshTimer?.cancel();
        _tokenRefreshTimer = Timer(
          const Duration(minutes: 1),
          _refreshToken,
        );
      }
    } catch (e) {
      print('🔐 [AuthStateManager] Error en refresh: $e, reintentando en 1 minuto');
      _tokenRefreshTimer?.cancel();
      _tokenRefreshTimer = Timer(
        const Duration(minutes: 1),
        _refreshToken,
      );
    }
  }

  /// Convierte UserModel a UserEntity
  UserEntity _mapToEntity(UserModel userModel) {
    return UserEntity(
      id: userModel.id,
      phone: userModel.telefono,
      fullName: userModel.nombreCompleto,
      email: userModel.email,
      profilePhoto: userModel.fotoPerfil,
      createdAt: userModel.createdAt,
    );
  }

  @override
  void dispose() {
    _tokenRefreshTimer?.cancel();
    super.dispose();
  }
}
