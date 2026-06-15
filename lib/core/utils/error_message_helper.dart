import 'dart:async';
import 'dart:io';
import '../network/api_exceptions.dart';

/// Utilidad para convertir errores técnicos en mensajes amigables
class ErrorMessageHelper {
  /// Convierte cualquier error en un mensaje amigable para el usuario
  static String getUserFriendlyMessage(dynamic error) {
    // Errores de API personalizados
    if (error is ApiException) {
      return _handleApiException(error);
    }

    // Errores de red básicos
    if (error is SocketException) {
      return 'No hay conexión a internet. Verifica tu conexión y vuelve a intentar.';
    }

    if (error is HttpException) {
      return 'Error de conexión. Por favor verifica tu conexión a internet.';
    }

    // Timeout
    if (error is TimeoutException) {
      return 'La solicitud tardó demasiado. Verifica tu conexión e intenta nuevamente.';
    }

    // Error genérico
    return _extractMessageFromError(error);
  }

  /// Maneja excepciones de la API personalizadas
  static String _handleApiException(ApiException error) {
    final statusCode = error.statusCode;

    // Errores de autenticación
    if (error is AuthException) {
      if (statusCode == 401) {
        if (error.message.toLowerCase().contains('credenciales') ||
            error.message.toLowerCase().contains('password') ||
            error.message.toLowerCase().contains('contraseña')) {
          return 'Usuario o contraseña incorrectos';
        }
        if (error.message.toLowerCase().contains('no existe') ||
            error.message.toLowerCase().contains('not found')) {
          return 'No existe una cuenta con ese número de teléfono';
        }
        return 'Credenciales incorrectas. Verifica tu número y contraseña';
      }
      if (statusCode == 403) {
        return 'No tienes permisos para realizar esta acción';
      }
      return 'Error de autenticación';
    }

    // Errores de validación
    if (error is ValidationException) {
      if (error.message.toLowerCase().contains('ya existe') ||
          error.message.toLowerCase().contains('already exists')) {
        return 'Ya existe una cuenta con este número de teléfono';
      }
      if (error.message.toLowerCase().contains('código') ||
          error.message.toLowerCase().contains('code')) {
        return 'Código de verificación inválido o expirado';
      }
      // Devolver el mensaje original si es claro
      return _sanitize(error.message);
    }

    // Errores de servidor
    if (error is ServerException) {
      if (statusCode == 500) {
        return 'Error en el servidor. Estamos trabajando para solucionarlo';
      }
      if (statusCode == 503) {
        return 'El servicio no está disponible temporalmente. Intenta más tarde';
      }
      return 'Error del servidor. Por favor intenta más tarde';
    }

    // Errores de red
    if (error is NetworkException) {
      return 'No hay conexión a internet. Verifica tu conexión y vuelve a intentar';
    }

    // Otros errores con código de estado
    if (statusCode != null) {
      switch (statusCode) {
        case 400:
          return 'Los datos enviados son incorrectos';
        case 404:
          return 'No se encontró el recurso solicitado';
        case 409:
          return 'Ya existe un registro con estos datos';
        case 422:
          return 'Los datos proporcionados no son válidos';
        case 429:
          return 'Demasiados intentos. Por favor espera unos minutos';
        default:
          return _sanitize(error.message);
      }
    }

    return error.message;
  }

  /// Extrae mensaje de un error genérico
  static String _extractMessageFromError(dynamic error) {
    final errorString = error.toString().toLowerCase();

    // Patrones comunes de errores
    if (errorString.contains('socket') ||
        errorString.contains('network') ||
        errorString.contains('connection')) {
      return 'No hay conexión a internet. Verifica tu conexión';
    }

    if (errorString.contains('timeout')) {
      return 'La solicitud tardó demasiado. Intenta nuevamente';
    }

    if (errorString.contains('certificate') ||
        errorString.contains('ssl') ||
        errorString.contains('tls')) {
      return 'Error de seguridad en la conexión';
    }

    if (errorString.contains('format') || errorString.contains('parse')) {
      return 'Error al procesar la respuesta del servidor';
    }

    // Mensaje genérico
    return 'Ocurrió un error inesperado. Por favor intenta nuevamente';
  }

  /// Detecta UUIDs
  static final RegExp _uuidRegex = RegExp(
    r'[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}',
  );

  /// Detecta mensajes tecnicos que no deben ver el usuario
  static final RegExp _technicalRegex = RegExp(
    r'(exception|stack|undefined|null|typeerror|cannot read|\bat\b|sequelize|econnrefused|\{.*\})',
    caseSensitive: false,
  );

  /// Limpia un mensaje que no es claro para el usuario.
  static String _sanitize(String raw) {
    var msg = raw.trim();

    // Quitar información que no es necesario para el usuario
    msg = msg.replaceFirst(RegExp(r'^\w*Exception:\s*'), '');
    msg = msg.replaceAll(RegExp(r'\s*\(Status:[^)]*\)'), '').trim();

    final lower = msg.toLowerCase();

    // Mensajes de error del Backend
    if (lower.contains('no pertenece') ||
        lower.contains('no autorizado') ||
        lower.contains('not authorized') ||
        lower.contains('permiso')) {
      return 'No tienes permisos para realizar esta acción';
    }
    if (lower.contains('no se puede cancelar') ||
        (lower.contains('cancelar') && lower.contains('estado'))) {
      return 'Este viaje ya no se puede cancelar';
    }
    if (lower.contains('ya no está disponible') ||
        lower.contains('expir')) {
      return 'Esta solicitud ya no está disponible';
    }
    if (lower.contains('no encontrado') || lower.contains('not found')) {
      return 'No encontramos lo que buscabas';
    }

    // Si hay información que no es necesario para el usuario
    if (_uuidRegex.hasMatch(msg) ||
        _technicalRegex.hasMatch(msg) ||
        msg.length > 120 ||
        msg.isEmpty) {
      return 'Ocurrió un problema al procesar tu solicitud. Intenta nuevamente';
    }

    // Mensaje que el usuario puede entender
    return msg;
  }

  /// Determina si el error es recuperable (el usuario puede reintentar)
  static bool isRecoverable(dynamic error) {
    if (error is NetworkException ||
        error is SocketException ||
        error is TimeoutException) {
      return true;
    }

    if (error is ApiException) {
      final statusCode = error.statusCode;
      // 5xx son recuperables (problema del servidor)
      // 429 es recuperable (rate limit)
      return statusCode != null && (statusCode >= 500 || statusCode == 429);
    }

    return false;
  }

  /// Mensaje específico para errores de login
  static String getLoginErrorMessage(dynamic error) {
    if (error is AuthException) {
      if (error.message.toLowerCase().contains('credenciales') ||
          error.message.toLowerCase().contains('password') ||
          error.message.toLowerCase().contains('contraseña')) {
        return 'Usuario o contraseña incorrectos';
      }
      if (error.message.toLowerCase().contains('no existe') ||
          error.message.toLowerCase().contains('not found')) {
        return 'No existe una cuenta con este número';
      }
      if (error.message.toLowerCase().contains('bloqueado') ||
          error.message.toLowerCase().contains('blocked')) {
        return 'Tu cuenta ha sido bloqueada. Contacta soporte';
      }
    }

    return getUserFriendlyMessage(error);
  }

  /// Mensaje específico para errores de registro
  static String getRegistrationErrorMessage(dynamic error) {
    if (error is ValidationException) {
      if (error.message.toLowerCase().contains('ya existe') ||
          error.message.toLowerCase().contains('already exists')) {
        return 'Ya existe una cuenta con este número de teléfono';
      }
      if (error.message.toLowerCase().contains('teléfono') ||
          error.message.toLowerCase().contains('phone')) {
        return 'El número de teléfono no es válido';
      }
      if (error.message.toLowerCase().contains('contraseña') ||
          error.message.toLowerCase().contains('password')) {
        return 'La contraseña no cumple los requisitos mínimos';
      }
    }

    return getUserFriendlyMessage(error);
  }

  /// Mensaje específico para errores de verificación de código
  static String getCodeVerificationErrorMessage(dynamic error) {
    if (error is ValidationException || error is AuthException) {
      if (error is ApiException &&
          (error.message.toLowerCase().contains('código') ||
              error.message.toLowerCase().contains('code'))) {
        return 'El código ingresado es incorrecto o ha expirado';
      }
      if (error is ApiException &&
          (error.message.toLowerCase().contains('expirado') ||
              error.message.toLowerCase().contains('expired'))) {
        return 'El código ha expirado. Solicita uno nuevo';
      }
    }

    return getUserFriendlyMessage(error);
  }

  /// Determina si el error es de conexión a internet
  static bool isNetworkError(dynamic error) {
    if (error is NetworkException ||
        error is SocketException ||
        error is TimeoutException) {
      return true;
    }

    final errorString = error.toString().toLowerCase();
    return errorString.contains('socket') ||
        errorString.contains('network') ||
        errorString.contains('connection') ||
        errorString.contains('timeout');
  }
}