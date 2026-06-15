import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:joya_express/data/services/auth_persistence_service.dart';
import 'package:joya_express/data/services/auth_state_manager.dart';
import 'package:joya_express/data/datasources/auth_local_datasource.dart';
import 'package:joya_express/data/services/simple_image_upload_service.dart';
import 'package:joya_express/core/network/dio_factory.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../../domain/entities/user_entity.dart';
import '../../../../../domain/repositories/auth_repository.dart';
import '../../../../../data/models/auth_response_model.dart';
import '../../../../../shared/utils/phone_formatter.dart';
import 'package:joya_express/data/services/websocket_service.dart';
import 'package:joya_express/core/di/service_locator.dart';
import 'package:joya_express/core/utils/error_message_helper.dart';

enum AuthState { initial, loading, success, error }

/// ViewModel para manejar la lógica de autenticación
class AuthViewModel extends ChangeNotifier {
  final AuthRepository _authRepository;
  AuthStateManager? _authStateManager;

  AuthViewModel({required AuthRepository authRepository})
    : _authRepository = authRepository;

  // Setter para AuthStateManager (se inyectará desde main.dart)
  void setAuthStateManager(AuthStateManager authStateManager) {
    _authStateManager = authStateManager;
  }

  // Variables para almacenar datos de usuario
  String? _profilePhotoPath;
  String? get profilePhotoPath => _profilePhotoPath;

  // Estados
  AuthState _state = AuthState.initial;
  String? _errorMessage;
  UserEntity? _currentUser;
  SendCodeResponse? _sendCodeResponse;
  VerifyCodeResponse? _verifyCodeResponse;
  String? _currentPhone;
  String? _tempPassword;
  String? get tempPassword => _tempPassword;

  // Getters
  AuthState get state => _state;
  String? get errorMessage => _errorMessage;
  UserEntity? get currentUser => _currentUser;
  SendCodeResponse? get sendCodeResponse => _sendCodeResponse;
  VerifyCodeResponse? get verifyCodeResponse => _verifyCodeResponse;
  String? get currentPhone => _currentPhone;
  bool get isLoading => _state == AuthState.loading;
  bool get isAuthenticated => _currentUser != null;

  // URLs predefinidas para diferentes tipos de usuarios
  static const List<String> _defaultProfilePhotos = [
    'https://images.icon-icons.com/2483/PNG/512/user_icon_149851.png',
  ];

  // Inicializar desde estado persistido con validación
  Future<void> initializeFromPersistedState() async {
    try {
      final isValid = await AuthPersistenceService.isStateValid();
      if (!isValid) {
        print('AuthFlow - Estado expirado, limpiando...');
        await AuthPersistenceService.clearAuthFlowState();
        return;
      }

      final authState = await AuthPersistenceService.getAuthFlowState();

      if (authState['phoneNumber'] != null) {
        _currentPhone = authState['phoneNumber'];
        print('AuthFlow - Teléfono recuperado: $_currentPhone');
      }

      if (authState['tempToken'] != null) {
        // Recrear VerifyCodeResponse si existe el token
        _verifyCodeResponse = VerifyCodeResponse(
          tempToken: authState['tempToken']!,
          message: authState['message'] ?? '',
          telefono: authState['telefono'] ?? '',
          userExists: authState['userExists'] == true,
        );
        print('AuthFlow - Token temporal recuperado');
      }

      notifyListeners();
    } catch (e) {
      print('AuthFlow - Error al inicializar: $e');
      await AuthPersistenceService.clearAuthFlowState();
    }
  }

  // Enviar código de verificación
  Future<bool> sendVerificationCode(String phone) async {
    try {
      _setState(AuthState.loading);

      final formattedPhone = PhoneFormatter.formatToInternational(phone);
      _currentPhone = formattedPhone;

      _sendCodeResponse = await _authRepository.sendCode(formattedPhone);

      // Guardar inmediatamente después del envío exitoso
      await AuthPersistenceService.saveAuthFlowState(
        phoneNumber: formattedPhone,
        currentStep: 'code_sent',
      );

      print(
        'AuthFlow - Código enviado y estado guardado para: $formattedPhone',
      );
      _setState(AuthState.success);
      return true;
    } catch (e) {
      print('AuthFlow - Error enviando código: $e');
      _setError(e.toString());
      return false;
    }
  }

  // Verificar código
  Future<bool> verifyCode(String code) async {
    try {
      // Asegurar que tenemos los datos necesarios
      await _ensureAuthData();

      if (_currentPhone == null) {
        _setError('No se encontró el número de teléfono. Reinicia el proceso.');
        return false;
      }

      _setState(AuthState.loading);
      print('AuthFlow - Verificando código para: $_currentPhone');

      _verifyCodeResponse = await _authRepository.verifyCode(
        _currentPhone!,
        code,
      );

      // Guardar token inmediatamente
      await AuthPersistenceService.saveAuthFlowState(
        phoneNumber: _currentPhone!,
        tempToken: _verifyCodeResponse?.tempToken,
        currentStep: 'code_verified',
      );

      print('AuthFlow - Código verificado y token guardado');
      _setState(AuthState.success);
      return true;
    } catch (e) {
      print('AuthFlow - Error verificando código: $e');
      _setCodeVerificationError(e);
      return false;
    }
  }

  // Asegurar que tenemos todos los datos necesarios
  Future<void> _ensureAuthData() async {
    if (_currentPhone == null || _verifyCodeResponse?.tempToken == null) {
      print('AuthFlow - Datos faltantes, recuperando de persistencia...');
      await initializeFromPersistedState();
    }
  }

  /// Determina si una ruta es local (archivo del dispositivo)
  bool _isLocalPath(String? path) {
    if (path == null) return false;
    return path.startsWith('/') ||
        path.startsWith('file://') ||
        path.contains('cache') ||
        path.contains('documents') ||
        path.contains('storage');
  }

  /// Obtiene una URL predefinida aleatoria o basada en el nombre
  String _getDefaultProfilePhotoUrl(String? fullName) {
    if (fullName == null || fullName.isEmpty) {
      return _defaultProfilePhotos.first;
    }

    // Usar el hash del nombre para obtener consistencia
    final hash = fullName.hashCode.abs();
    final index = hash % _defaultProfilePhotos.length;
    return _defaultProfilePhotos[index];
  }

  /// Guarda la imagen de perfil localmente para la UI
  void saveProfilePhoto(String path) {
    _profilePhotoPath = path;
    notifyListeners();
  }

  /// Actualiza la foto de perfil del usuario actual
  Future<void> updateUserProfilePhoto(String imageUrl) async {
    if (_currentUser != null) {
      try {
        // 1. Actualizar en el backend
        final dio = DioFactory.createQuickDio();

        // Obtener token
        final prefs = await SharedPreferences.getInstance();
        final token = prefs.getString('access_token');

        if (token != null) {
          final response = await dio.put(
            '/api/auth/update-profile-photo',
            data: {'profilePhotoUrl': imageUrl},
            options: Options(
              headers: {
                'Authorization': 'Bearer $token',
                'Content-Type': 'application/json',
              },
            ),
          );

          if (response.statusCode == 200) {
            print('✅ [AUTH_VIEWMODEL] Foto actualizada en backend');
          }
        }

        // 2. Actualizar localmente
        _currentUser = UserEntity(
          id: _currentUser!.id,
          phone: _currentUser!.phone,
          fullName: _currentUser!.fullName,
          email: _currentUser!.email,
          profilePhoto: imageUrl,
          createdAt: _currentUser!.createdAt,
        );

        // 3. Actualizar en el almacenamiento local
        final localDataSource = AuthLocalDataSource();
        await localDataSource.updateUserProfilePhoto(imageUrl);

        // 4. Actualizar en el AuthStateManager si existe
        if (_authStateManager != null) {
          await _authStateManager!.setAuthenticatedUser(_currentUser!);
        }

        notifyListeners();
        print(
          '✅ [AUTH_VIEWMODEL] Usuario actualizado con nueva foto: $imageUrl',
        );
      } catch (e) {
        print('❌ [AUTH_VIEWMODEL] Error actualizando foto: $e');
        // Aún así actualizar localmente
        _currentUser = UserEntity(
          id: _currentUser!.id,
          phone: _currentUser!.phone,
          fullName: _currentUser!.fullName,
          email: _currentUser!.email,
          profilePhoto: imageUrl,
          createdAt: _currentUser!.createdAt,
        );
        notifyListeners();
      }
    }
  }

  /// Actualiza el perfil completo del usuario (nombre y email)
  Future<bool> updateUserProfile({
    required String nombreCompleto,
    String? email,
  }) async {
    if (_currentUser == null) {
      _setError('No hay usuario autenticado');
      return false;
    }

    try {
      _setState(AuthState.loading);

      print('👤 [AUTH_VIEWMODEL] Actualizando perfil de usuario...');
      print('   - Nombre: $nombreCompleto');
      print('   - Email: $email');

      final dio = DioFactory.createQuickDio();
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('access_token');

      if (token == null) {
        _setError('No se encontró token de autenticación');
        return false;
      }

      final response = await dio.put(
        '/api/auth/profile',
        data: {
          'nombreCompleto': nombreCompleto,
          if (email != null && email.isNotEmpty) 'email': email,
        },
        options: Options(
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
        ),
      );

      if (response.statusCode == 200) {
        print('✅ [AUTH_VIEWMODEL] Perfil actualizado en backend');

        // Actualizar usuario local
        _currentUser = UserEntity(
          id: _currentUser!.id,
          phone: _currentUser!.phone,
          fullName: nombreCompleto,
          email: email ?? _currentUser!.email,
          profilePhoto: _currentUser!.profilePhoto,
          createdAt: _currentUser!.createdAt,
        );

        // Actualizar en el almacenamiento local
        final localDataSource = AuthLocalDataSource();
        await localDataSource.updateUserProfile(
          nombreCompleto: nombreCompleto,
          email: email,
        );

        // Actualizar en el AuthStateManager si existe
        if (_authStateManager != null) {
          await _authStateManager!.setAuthenticatedUser(_currentUser!);
        }

        _setState(AuthState.success);
        notifyListeners();
        print('✅ [AUTH_VIEWMODEL] Perfil actualizado localmente');
        return true;
      }

      _setError('Error al actualizar perfil');
      return false;
    } catch (e) {
      print('❌ [AUTH_VIEWMODEL] Error actualizando perfil: $e');
      _setError('Error al actualizar perfil: $e');
      return false;
    }
  }

  // Registrar con manejo completo de imagen y persistencia
  Future<bool> register({
    required String password,
    required String fullName,
    String? email,
    String? profilePhoto,
  }) async {
    try {
      // Asegurar datos necesarios
      await _ensureAuthData();

      if (_currentPhone == null || _verifyCodeResponse?.tempToken == null) {
        _setError('Faltan datos de verificación. Reinicia el proceso.');
        return false;
      }

      _setState(AuthState.loading);

      // Durante el registro, usar URL predefinida primero
      String? photoUrlForBackend;
      String? localImagePath; // Guardar la ruta local para subir después

      print('🔍 [AUTH_VIEWMODEL] Procesando imagen de perfil...');
      print('   - profilePhoto: $profilePhoto');
      print(
        '   - _isLocalPath: ${profilePhoto != null ? _isLocalPath(profilePhoto) : 'N/A'}',
      );

      if (profilePhoto != null && _isLocalPath(profilePhoto)) {
        print(
          'AuthFlow - Imagen local detectada, se subirá después del registro',
        );
        localImagePath = profilePhoto; // Guardar para subir después
        photoUrlForBackend = _getDefaultProfilePhotoUrl(
          fullName,
        ); // Usar predefinida temporalmente
      } else if (profilePhoto != null) {
        print('AuthFlow - Usando URL remota: $profilePhoto');
        photoUrlForBackend = profilePhoto;
      } else {
        print('AuthFlow - No hay imagen, usando URL predefinida');
        photoUrlForBackend = _getDefaultProfilePhotoUrl(fullName);
      }

      print(
        '🔍 [AUTH_VIEWMODEL] URL temporal para backend: $photoUrlForBackend',
      );

      print(
        'AuthFlow - Registrando usuario con phone: $_currentPhone, token: ${_verifyCodeResponse!.tempToken}',
      );

      _currentUser = await _authRepository.register(
        phone: _currentPhone!,
        tempToken: _verifyCodeResponse!.tempToken,
        password: password,
        fullName: fullName,
        email: email,
        profilePhoto: photoUrlForBackend,
      );

      // Notificar al AuthStateManager sobre el nuevo usuario autenticado
      if (_authStateManager != null && _currentUser != null) {
        await _authStateManager!.setAuthenticatedUser(_currentUser!);
      }

      // Subir imagen local si existe (ahora que tenemos token)
      if (localImagePath != null) {
        print('AuthFlow - Subiendo imagen local después del registro...');
        try {
          final dio = DioFactory.createUploadDio();
          final uploadService = SimpleImageUploadService(dio);
          final s3Url = await uploadService.uploadImage(
            file: File(localImagePath),
            type: 'profile',
          );

          // Actualizar la foto de perfil del usuario
          await updateUserProfilePhoto(s3Url);
          print('AuthFlow - ✅ Imagen subida y perfil actualizado: $s3Url');
        } catch (e) {
          print('AuthFlow - ❌ Error subiendo imagen después del registro: $e');
          // No es crítico, el usuario ya está registrado
        }
      }

      // Limpiar estado después del registro exitoso
      await AuthPersistenceService.clearAuthFlowState();

      print('AuthFlow - Usuario registrado exitosamente y sesión persistida');
      _setState(AuthState.success);
      return true;
    } catch (e) {
      print('AuthFlow - Error en registro: $e');
      _setRegistrationError(e);
      return false;
    }
  }

  // Iniciar sesión
  Future<Map<String, dynamic>?> login(String phone, String password) async {
    try {
      _setState(AuthState.loading);

      final formattedPhone = PhoneFormatter.formatToInternational(phone);
      _currentPhone = formattedPhone;

      _currentUser = await _authRepository.login(formattedPhone, password);

      // Notificar al AuthStateManager sobre el usuario autenticado
      if (_authStateManager != null && _currentUser != null) {
        await _authStateManager!.setAuthenticatedUser(_currentUser!);
      }

      // Después de que el login y el guardado son exitosos, lee el token
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString(
        'access_token',
      ); // Corregido: usar 'access_token' en lugar de 'token'

      if (_currentUser?.id == null || token == null) {
        _setError(
          'Login exitoso, pero no se pudieron recuperar los datos de sesión.',
        );
        return null;
      }

      print('AuthFlow - Usuario logueado exitosamente y sesión persistida');
      _setState(AuthState.success);

      return {'userId': _currentUser!.id, 'token': token};
    } catch (e) {
      _setLoginError(e);
      return null;
    }
  }

  // Recuperar contraseña
  Future<bool> forgotPassword(String phone) async {
    try {
      _setState(AuthState.loading);

      final formattedPhone = PhoneFormatter.formatToInternational(phone);
      await _authRepository.forgotPassword(formattedPhone);

      _setState(AuthState.success);
      return true;
    } catch (e) {
      _setError(e.toString());
      return false;
    }
  }

  // Resetear contraseña
  Future<bool> resetPassword(
    String phone,
    String code,
    String newPassword,
  ) async {
    try {
      _setState(AuthState.loading);

      final formattedPhone = PhoneFormatter.formatToInternational(phone);
      await _authRepository.resetPassword(formattedPhone, code, newPassword);

      _setState(AuthState.success);
      return true;
    } catch (e) {
      _setError(e.toString());
      return false;
    }
  }

  // Cargar usuario actual con verificación de sesión persistente
  Future<void> loadCurrentUser() async {
    try {
      _setState(AuthState.loading);

      // Si tenemos AuthStateManager, usarlo para verificar sesión
      if (_authStateManager != null) {
        await _authStateManager!.initialize();
        if (_authStateManager!.isAuthenticated) {
          _currentUser = _authStateManager!.currentUser;
          print(
            '🔐 Usuario cargado desde AuthStateManager: ${_currentUser!.fullName}',
          );
          _setState(AuthState.success);
          return;
        }
      }

      // Fallback al método tradicional
      _currentUser = await _authRepository.getCurrentUser();
      _setState(_currentUser != null ? AuthState.success : AuthState.initial);
    } catch (e) {
      _setError(e.toString());
    }
  }

  // Verificar si hay una sesión válida persistida
  Future<bool> hasValidPersistedSession() async {
    try {
      if (_authStateManager != null) {
        await _authStateManager!.initialize();
        return _authStateManager!.isAuthenticated;
      }

      // Fallback: verificar usando AuthLocalDataSource directamente
      final localDataSource = AuthLocalDataSource();
      return await localDataSource.hasActiveSession();
    } catch (e) {
      print('🔐 Error verificando sesión persistida: $e');
      return false;
    }
  }

  // Cerrar sesión con AuthStateManager
  Future<void> logout() async {
    try {
      _setState(AuthState.loading);

      final socketService = sl<WebSocketService>();
      await socketService.disconnect();

      // Si tenemos AuthStateManager, usarlo
      if (_authStateManager != null) {
        await _authStateManager!.signOut();
      } else {
        // Fallback al método tradicional
        await _authRepository.logout();
      }

      _currentUser = null;
      _currentPhone = null;
      _sendCodeResponse = null;
      _verifyCodeResponse = null;

      // Limpiar también la persistencia
      await AuthPersistenceService.clearAuthFlowState();
      _setState(AuthState.initial);
    } catch (e) {
      _setError(e.toString());
    }
  }

  //Guardar imagen de perfil
  // Método duplicado eliminado para evitar conflicto de nombres.
  // Guardar contraseña temporal
  void saveTempPassword(String password) {
    _tempPassword = password;
    notifyListeners();
  }

  // Limpiar error
  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  // Helpers privados
  void _setState(AuthState newState) {
    _state = newState;
    _errorMessage = null;
    notifyListeners();
  }

  // Establecer error con traducción a mensaje amigable
  void _setError(dynamic error) {
    _state = AuthState.error;
    // Traducir error técnico a mensaje amigable
    _errorMessage = ErrorMessageHelper.getUserFriendlyMessage(error);
    notifyListeners();
  }

  // Establecer error de login específico
  void _setLoginError(dynamic error) {
    _state = AuthState.error;
    _errorMessage = ErrorMessageHelper.getLoginErrorMessage(error);
    notifyListeners();
  }

  // Establecer error de registro específico
  void _setRegistrationError(dynamic error) {
    _state = AuthState.error;
    _errorMessage = ErrorMessageHelper.getRegistrationErrorMessage(error);
    notifyListeners();
  }

  // Establecer error de verificación de código específico
  void _setCodeVerificationError(dynamic error) {
    _state = AuthState.error;
    _errorMessage = ErrorMessageHelper.getCodeVerificationErrorMessage(error);
    notifyListeners();
  }
}
