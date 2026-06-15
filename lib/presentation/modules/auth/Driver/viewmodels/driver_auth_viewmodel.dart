// lib/presentation/viewmodels/driver_auth_viewmodel.dart
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dio/dio.dart';
import 'package:joya_express/core/network/api_exceptions.dart';
import 'package:joya_express/core/utils/error_message_helper.dart';
import 'package:joya_express/domain/entities/driver_entity.dart';
import 'package:joya_express/domain/repositories/driver_repository.dart';
import 'package:joya_express/data/services/file_upload_service.dart';
import 'package:joya_express/data/services/registration_image_upload_service.dart';
import 'package:joya_express/data/models/driver_model.dart';
import 'package:joya_express/data/services/websocket_service.dart';
import 'package:joya_express/core/di/service_locator.dart';
import 'package:joya_express/core/network/dio_factory.dart';
import 'package:joya_express/data/datasources/driver_local_datasource.dart';

/// ViewModel para la autenticación y gestión de conductores.
class DriverAuthViewModel extends ChangeNotifier {
  final DriverRepository _repository;
  final FileUploadService _fileUploadService;
  late final RegistrationImageUploadService _registrationUploadService;

  bool _isLoading = false;
  String? _error;
  DriverEntity? _currentDriver;
  bool _isAuthenticated = false;

  DriverAuthViewModel(this._repository, this._fileUploadService) {
    // Inicializar servicio de subida para registro
    _registrationUploadService = RegistrationImageUploadService(
      DioFactory.createRegistrationDio(),
    );

    // Diagnóstico en constructor
    _diagnosticInit();
  }

  void _diagnosticInit() {
    print('=== DIAGNÓSTICO VIEWMODEL ===');
    print('Repository: ${_repository.runtimeType}');
    print('FileUploadService: ${_fileUploadService.runtimeType}');
    print('FileUploadService baseUrl: ${_fileUploadService.baseUrl}');
    print('============================');
  }

  // Getters
  bool get isLoading => _isLoading;
  String? get error => _error;
  DriverEntity? get currentDriver => _currentDriver;
  bool get isAuthenticated => _isAuthenticated;

  // Obtener token de las cookies para WebSocket
  Future<String?> getAccessToken() async {
    try {
      print('🔑 Intentando obtener token de acceso...');

      // Usar SharedPreferences directamente para obtener cookies
      final prefs = await SharedPreferences.getInstance();
      final cookies = prefs.getString('session_cookies');

      print(
        '🍪 Cookies obtenidas de SharedPreferences: ${cookies != null ? "✅" : "❌"}',
      );

      // Extraer el accessToken de las cookies
      if (cookies != null && cookies.isNotEmpty) {
        final cookieParts = cookies.split(';');
        for (final part in cookieParts) {
          final trimmed = part.trim();
          if (trimmed.startsWith('accessToken=')) {
            final token = trimmed.substring('accessToken='.length);
            print(
              '✅ Token encontrado: ${token.length > 20 ? "${token.substring(0, 20)}..." : token}',
            );
            return token;
          }
        }
        print('⚠️ Token accessToken no encontrado en cookies');
      } else {
        print('⚠️ No hay cookies disponibles');
      }

      // Intentar obtener token desde el perfil del conductor
      if (_currentDriver != null) {
        print('🔄 Intentando generar token desde perfil del conductor...');
        final driverToken =
            'driver_${_currentDriver!.id}_${DateTime.now().millisecondsSinceEpoch}';
        print(
          '👤 Token de conductor generado: ${driverToken.substring(0, 20)}...',
        );
        return driverToken;
      }

      // Fallback: generar token temporal
      final tempToken =
          'fallback_token_${DateTime.now().millisecondsSinceEpoch}';
      print('🆘 Token de respaldo generado: $tempToken');
      return tempToken;
    } catch (e) {
      print('❌ Error obteniendo token: $e');

      // Fallback final: generar token temporal
      final tempToken =
          'fallback_token_${DateTime.now().millisecondsSinceEpoch}';
      print('🆘 Token de respaldo generado: $tempToken');
      return tempToken;
    }
  }

  // Limpiar errores
  void clearError() {
    _error = null;
    notifyListeners();
  }

  // Verificar si hay sesión activa
  Future<void> checkAuthStatus() async {
    try {
      _isLoading = true;
      notifyListeners();

      final driver = await _repository.getProfile();
      _currentDriver = driver;
      _isAuthenticated = true;
      print('✅ Auth status verificado: Usuario autenticado');
    } catch (e) {
      _isAuthenticated = false;
      _currentDriver = null;
      print('ℹ️ Auth status: No hay sesión activa');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Carga el conductor persistido en el almacenamiento local
  Future<void> loadDriverFromLocal() async {
    try {
      final localDataSource = sl<DriverLocalDataSource>();
      final driver = await localDataSource.getDriver();
      _currentDriver = driver;
      _isAuthenticated = driver != null;
      if (driver != null) {
        print('✅ [DriverAuth] Conductor cargado desde almacenamiento local');
      } else {
        print('ℹ️ [DriverAuth] No se encontró conductor local');
      }
      notifyListeners();
    } catch (e) {
      print('❌ [DriverAuth] Error cargando conductor local: $e');
    }
  }

  // Subir archivo durante el registro (sin autenticación)
  Future<String?> uploadFileForRegistration(
    String filePath,
    String type,
  ) async {
    try {
      print('=== INICIO DEBUG UPLOAD REGISTRO ===');
      print('Archivo: $filePath');
      print('Tipo: $type');

      // Verificar que el archivo existe
      final file = File(filePath);
      if (!await file.exists()) {
        print('❌ ERROR: El archivo no existe en la ruta: $filePath');
        _setError('El archivo no existe');
        return null;
      }

      final fileSize = await file.length();
      print('📁 Tamaño del archivo: $fileSize bytes');

      if (fileSize == 0) {
        print('❌ ERROR: El archivo está vacío');
        _setError('El archivo está vacío');
        return null;
      }

      _setLoading(true);

      print('🚀 Iniciando upload para registro...');
      final url = await _registrationUploadService.uploadImage(
        file: file,
        type: type,
      );

      print('✅ Upload exitoso, URL: $url');
      print('=== FIN DEBUG UPLOAD REGISTRO ===');
      _setLoading(false);
      return url;
    } catch (e) {
      print('=== ERROR EN UPLOAD REGISTRO ===');
      print('❌ Error: $e');
      print('❌ Tipo de error: ${e.runtimeType}');
      print('❌ Stack trace: ${StackTrace.current}');
      _setError(ErrorMessageHelper.getUserFriendlyMessage(e));
      _setLoading(false);
      return null;
    }
  }

  // Subir archivo con diagnóstico mejorado (para usuarios autenticados)
  Future<String?> uploadFile(String filePath, String type) async {
    try {
      print('=== INICIO DEBUG UPLOAD ===');
      print('Archivo: $filePath');
      print('Tipo: $type');
      print('FileUploadService baseUrl: ${_fileUploadService.baseUrl}');

      // Verificar que el archivo existe
      final file = File(filePath);
      if (!await file.exists()) {
        print('❌ ERROR: El archivo no existe en la ruta: $filePath');
        _setError('El archivo no existe');
        return null;
      }

      final fileSize = await file.length();
      print('📁 Tamaño del archivo: $fileSize bytes');

      if (fileSize == 0) {
        print('❌ ERROR: El archivo está vacío');
        _setError('El archivo está vacío');
        return null;
      }

      _setLoading(true);

      print('🚀 Iniciando upload...');
      final url = await _fileUploadService.uploadFile(filePath, type);

      if (url.isNotEmpty) {
        print('✅ Upload exitoso, URL: $url');
        print('=== FIN DEBUG UPLOAD ===');
        _setLoading(false);
        return url;
      } else {
        print('❌ Upload falló: URL vacía o nula');
        _setError('Error al subir archivo: respuesta vacía del servidor');
        _setLoading(false);
        return null;
      }
    } catch (e) {
      print('=== ERROR EN UPLOAD ===');
      print('❌ Error: $e');
      print('❌ Tipo de error: ${e.runtimeType}');
      print('❌ Stack trace: ${StackTrace.current}');
      _setError(ErrorMessageHelper.getUserFriendlyMessage(e));
      _setLoading(false);
      return null;
    }
  }

  // Registro de conductor
  Future<bool> register({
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
    try {
      print('🔐 Iniciando registro de conductor...');
      _setLoading(true);
      clearError();

      final driver = await _repository.register(
        dni: dni,
        nombreCompleto: nombreCompleto,
        telefono: telefono,
        password: password,
        placa: placa,
        fotoBrevete: fotoBrevete,
        fotoPerfil: fotoPerfil,
        fotoLateral: fotoLateral,
        fechaExpiracionBrevete: fechaExpiracionBrevete,
      );

      _currentDriver = driver;
      _isAuthenticated = true;
      _setLoading(false);
      print('✅ Registro exitoso');
      return true;
    } catch (e) {
      print('❌ Error en registro: $e');
      _handleError(e);
      _setLoading(false);
      return false;
    }
  }

  // Login de conductor
  Future<bool> login(String dni, String password) async {
    try {
      print('🔐 Iniciando login...');
      _setLoading(true);
      clearError();

      final driver = await _repository.login(dni, password);
      _currentDriver = driver;
      _isAuthenticated = true;

      // Guardar conductor ID para reconexión WebSocket
      await _saveConductorId(driver.id.toString());

      _setLoading(false);
      print('✅ Login exitoso');
      return true;
    } catch (e) {
      print('❌ Error en login: $e');
      _handleError(e);
      _setLoading(false);
      return false;
    }
  }

  // Logout de conductor
  Future<void> logout() async {
    try {
      print('🚪 Iniciando logout del conductor...');
      _setLoading(true);

      // 🔌 DESCONECTAR WEBSOCKET AL CERRAR SESIÓN
      print('🔌 Desconectando WebSocket por logout...');
      final socketService = sl<WebSocketService>();
      try {
        await socketService.disconnect();
        print('✅ WebSocket desconectado exitosamente (logout)');
      } catch (e) {
        print('❌ Error desconectando WebSocket en logout: $e');
      }

      // 📝 ACTUALIZAR BD A OCUPADO AL CERRAR SESIÓN
      print('📝 Actualizando estado a ocupado en BD por logout...');
      try {
        await _repository.setAvailability(false);
        print('✅ Estado actualizado a ocupado en BD (logout)');
      } catch (e) {
        print('❌ Error actualizando estado en BD durante logout: $e');
        // No es crítico, continuar con logout
      }

      // Primero intentar hacer logout en el backend
      try {
        await _repository.logout();
        print('✅ Logout del backend exitoso');
      } catch (e) {
        // Si falla el logout del backend, continuar con el logout local
        print('⚠️ Error en logout del backend: $e');
      }

      // Limpiar conductor ID guardado
      await _clearConductorId();

      // Siempre limpiar el estado local independientemente del resultado del backend
      _currentDriver = null;
      _isAuthenticated = false;
      clearError();
      print('✅ Logout local completado');
    } catch (e) {
      // Manejar cualquier error pero aún así limpiar el estado local
      print('❌ Error general en logout: $e');
      _currentDriver = null;
      _isAuthenticated = false;
      clearError();
    } finally {
      _setLoading(false);
    }
  }

  // Resto de métodos sin cambios...
  Future<void> getProfile() async {
    try {
      _setLoading(true);
      final driver = await _repository.getProfile();
      _currentDriver = driver;
      _isAuthenticated = true;
      _setLoading(false);
    } catch (e) {
      _handleError(e);
      _setLoading(false);
    }
  }

  Future<bool> updateProfile({
    String? nombreCompleto,
    String? telefono,
    String? fotoPerfil,
  }) async {
    try {
      _setLoading(true);
      clearError();

      final driver = await _repository.updateProfile(
        nombreCompleto: nombreCompleto,
        telefono: telefono,
        fotoPerfil: fotoPerfil,
      );

      _currentDriver = driver;
      _setLoading(false);
      return true;
    } catch (e) {
      _handleError(e);
      _setLoading(false);
      return false;
    }
  }

  Future<bool> addVehicle({
    required String placa,
    required String fotoLateral,
  }) async {
    try {
      _setLoading(true);
      clearError();

      await _repository.addVehicle({
        'placa': placa,
        'foto_lateral': fotoLateral,
      });

      await _refreshProfile();
      _setLoading(false);
      return true;
    } catch (e) {
      _handleError(e);
      _setLoading(false);
      return false;
    }
  }

  Future<List<VehiculoEntity>> fetchVehicles() async {
    try {
      _setLoading(true);
      clearError();

      final data = await _repository.getVehicles();
      final vehicles =
          data
              .map((e) => VehiculoModel.fromJson(e as Map<String, dynamic>))
              .toList();

      if (_currentDriver != null) {
        _currentDriver = _currentDriver!.copyWith(vehiculos: vehicles);
        notifyListeners();
      }

      _setLoading(false);
      return vehicles;
    } catch (e) {
      _handleError(e);
      _setLoading(false);
      return [];
    }
  }

  Future<bool> updateVehicle(
    String id, {
    required String placa,
    String? fotoLateral,
  }) async {
    try {
      _setLoading(true);
      clearError();

      await _repository.updateVehicle(id, {
        'placa': placa,
        if (fotoLateral != null) 'foto_lateral': fotoLateral,
      });

      await _refreshProfile();
      _setLoading(false);
      return true;
    } catch (e) {
      _handleError(e);
      _setLoading(false);
      return false;
    }
  }

  Future<bool> deleteVehicle(String id) async {
    try {
      _setLoading(true);
      clearError();

      await _repository.deleteVehicle(id);
      await _refreshProfile();
      _setLoading(false);
      return true;
    } catch (e) {
      _handleError(e);
      _setLoading(false);
      return false;
    }
  }

  Future<bool> uploadDocument({
    required String fotoBrevete,
    DateTime? fechaExpiracion,
  }) async {
    try {
      _setLoading(true);
      clearError();

      await _repository.uploadDocument({
        'foto_brevete': fotoBrevete,
        if (fechaExpiracion != null)
          'fecha_expiracion': fechaExpiracion.toIso8601String(),
      });

      await _refreshProfile();
      _setLoading(false);
      return true;
    } catch (e) {
      _handleError(e);
      _setLoading(false);
      return false;
    }
  }

  Future<bool> setAvailability(bool disponible) async {
    try {
      _setLoading(true);
      clearError();

      // Las coordenadas son opcionales
      // El conductor puede cambiar disponibilidad sin GPS
      await _repository.setAvailability(disponible);

      if (_currentDriver != null) {
        _currentDriver = _currentDriver!.copyWith(disponible: disponible);
        notifyListeners();
      }

      _setLoading(false);
      return true;
    } catch (e) {
      _handleError(e);
      _setLoading(false);
      return false;
    }
  }

  /// 🔄 Sincronizar disponibilidad desde DriverHomeViewModel
  /// Este método se llama cuando DriverHomeViewModel cambia la disponibilidad
  void syncAvailabilityFromHome(bool disponible) {
    print('🔄 [DriverAuthViewModel] Sincronizando disponibilidad: $disponible');
    if (_currentDriver != null) {
      _currentDriver = _currentDriver!.copyWith(disponible: disponible);
      notifyListeners();
      print('✅ [DriverAuthViewModel] Estado sincronizado en drawer');
    }
  }

  Future<bool> updateLocation(double? lat, double? lng) async {
    try {
      _setLoading(true);
      clearError();

      await _repository.updateLocation(lat, lng);

      if (_currentDriver != null) {
        _currentDriver = _currentDriver!.copyWith(
          ubicacionLat: lat,
          ubicacionLng: lng,
        );
        notifyListeners();
      }

      _setLoading(false);
      return true;
    } catch (e) {
      _handleError(e);
      _setLoading(false);
      return false;
    }
  }

  Future<List<dynamic>> getAvailableDrivers(
    double lat,
    double lng,
    double radius,
  ) async {
    try {
      _setLoading(true);
      clearError();

      final drivers = await _repository.getAvailableDrivers(lat, lng, radius);
      _setLoading(false);
      return drivers;
    } catch (e) {
      _handleError(e);
      _setLoading(false);
      return [];
    }
  }

  // Métodos auxiliares privados
  void _setLoading(bool loading) {
    _isLoading = loading;
    notifyListeners();
  }

  void _setError(String error) {
    _error = error;
    notifyListeners();
  }

  /// Guarda el conductor ID para reconexión WebSocket
  Future<void> _saveConductorId(String conductorId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('conductor_id', conductorId);
      print('🔑 Conductor ID guardado para reconexión: $conductorId');
    } catch (e) {
      print('❌ Error guardando conductor ID: $e');
    }
  }

  /// Limpia el conductor ID guardado
  Future<void> _clearConductorId() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('conductor_id');
      print('🔑 Conductor ID limpiado');
    } catch (e) {
      print('❌ Error limpiando conductor ID: $e');
    }
  }

  void _handleError(dynamic error) {
    String message = 'Error desconocido';

    if (error is ValidationException) {
      message = error.message;
    } else if (error is AuthException) {
      message = error.message;
      _currentDriver = null;
      _isAuthenticated = false;
    } else if (error is NetworkException) {
      message = error.message;
    } else if (error is ServerException) {
      message = 'Error del servidor. Por favor, intenta más tarde.';
    } else {
      message = ErrorMessageHelper.getUserFriendlyMessage(error);
    }

    _setError(message);
  }

  Future<void> _refreshProfile() async {
    try {
      final driver = await _repository.getProfile();
      _currentDriver = driver;
    } catch (e) {
      debugPrint('Error refrescando perfil: $e');
    }
  }

  // ========================================
  // MÉTODOS PARA SUBIDA DE IMÁGENES A S3
  // ========================================

  /// Actualizar foto de perfil del conductor
  Future<void> updateDriverProfilePhoto(String imageUrl) async {
    try {
      // 1. Actualizar en el backend
      final dio = DioFactory.createQuickDio();

      // Obtener token
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('driver_access_token'); // Clave correcta

      if (token != null) {
        final response = await dio.put(
          '/api/conductor-auth/update-profile-photo',
          data: {'profilePhotoUrl': imageUrl},
          options: Options(
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
          ),
        );

        if (response.statusCode == 200) {
          print('✅ [DRIVER_AUTH] Foto de perfil actualizada en backend');

          // 2. Actualizar el conductor actual localmente
          if (_currentDriver != null) {
            _currentDriver = DriverEntity(
              id: _currentDriver!.id,
              dni: _currentDriver!.dni,
              nombreCompleto: _currentDriver!.nombreCompleto,
              telefono: _currentDriver!.telefono,
              fotoPerfil: imageUrl, // Nueva foto
              estado: _currentDriver!.estado,
              totalViajes: _currentDriver!.totalViajes,
              disponible: _currentDriver!.disponible,
              fechaRegistro: _currentDriver!.fechaRegistro,
            );
            notifyListeners();
          }
        }
      }
    } catch (e) {
      print('❌ [DRIVER_AUTH] Error actualizando foto de perfil: $e');
    }
  }

  /// Actualizar foto del vehículo
  Future<void> updateVehiclePhoto(String imageUrl, {String? vehicleId}) async {
    try {
      // 1. Actualizar en el backend
      final dio = DioFactory.createQuickDio();

      // Obtener token
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('driver_access_token'); // Clave correcta

      if (token != null) {
        final response = await dio.put(
          '/api/conductor-auth/update-vehicle-photo',
          data: {
            'vehiclePhotoUrl': imageUrl,
            if (vehicleId != null) 'vehicleId': vehicleId,
          },
          options: Options(
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
          ),
        );

        if (response.statusCode == 200) {
          print('✅ [DRIVER_AUTH] Foto del vehículo actualizada en backend');
          // Aquí podrías actualizar el estado local del vehículo si lo tienes
        }
      }
    } catch (e) {
      print('❌ [DRIVER_AUTH] Error actualizando foto del vehículo: $e');
    }
  }
}
