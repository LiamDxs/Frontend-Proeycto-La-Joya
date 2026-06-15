import 'package:dio/dio.dart';
import 'package:joya_express/core/config/app_config.dart';

/// Factory para crear instancias de Dio configuradas centralizadamente
class DioFactory {
  /// Crear instancia de Dio con configuración estándar
  static Dio createDio({
    Duration? connectTimeout,
    Duration? receiveTimeout,
    Duration? sendTimeout,
  }) {
    return Dio(
      BaseOptions(
        baseUrl: AppConfig.baseUrl, // ✅ Siempre usa la configuración centralizada
        connectTimeout: connectTimeout ?? AppConfig.connectTimeout,
        receiveTimeout: receiveTimeout ?? AppConfig.receiveTimeout,
        sendTimeout: sendTimeout ?? AppConfig.sendTimeout,
        headers: {
          'ngrok-skip-browser-warning': 'true',
        },
      ),
    );
  }

  /// Crear instancia de Dio para uploads (timeouts más largos)
  static Dio createUploadDio() {
    return Dio(
      BaseOptions(
        baseUrl: AppConfig.baseUrl, // ✅ Siempre usa la configuración centralizada
        connectTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 60),
        sendTimeout: const Duration(seconds: 60),
        headers: {
          'ngrok-skip-browser-warning': 'true',
        },
      ),
    );
  }

  /// Crear instancia de Dio para registro (sin autenticación)
  static Dio createRegistrationDio() {
    return Dio(
      BaseOptions(
        baseUrl: AppConfig.baseUrl, // ✅ Siempre usa la configuración centralizada
        connectTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 60),
        sendTimeout: const Duration(seconds: 60),
        headers: {
          'ngrok-skip-browser-warning': 'true',
        },
      ),
    );
  }

  /// Crear instancia de Dio para operaciones rápidas
  static Dio createQuickDio() {
    return Dio(
      BaseOptions(
        baseUrl: AppConfig.baseUrl, // ✅ Siempre usa la configuración centralizada
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 30),
        sendTimeout: const Duration(seconds: 30),
        headers: {
          'ngrok-skip-browser-warning': 'true',
        },
      ),
    );
  }
}
