import 'package:dio/dio.dart';
import 'dart:io';

/// Servicio para subir imágenes durante el registro (sin autenticación)
class RegistrationImageUploadService {
  final Dio _dio;

  RegistrationImageUploadService(this._dio);

  /// Subir imagen durante el registro
  ///
  /// [file] - Archivo de imagen a subir
  /// [type] - Tipo de imagen: 'profile', 'vehicle', 'document'
  ///
  /// Retorna la URL de la imagen subida
  Future<String> uploadImage({required File file, required String type}) async {
    try {
      print('📤 [REGISTRATION-UPLOAD] Iniciando subida...');
      print('📁 [REGISTRATION-UPLOAD] Archivo: ${file.path}');
      print('🖼️ [REGISTRATION-UPLOAD] Tipo: $type');

      // Verificar que el archivo existe
      if (!await file.exists()) {
        throw Exception('El archivo no existe: ${file.path}');
      }

      final fileSize = await file.length();
      print('📊 [REGISTRATION-UPLOAD] Tamaño: $fileSize bytes');

      if (fileSize == 0) {
        throw Exception('El archivo está vacío');
      }

      // Crear FormData (Dio detectará automáticamente el Content-Type)
      final formData = FormData.fromMap({
        'image': await MultipartFile.fromFile(
          file.path,
          filename: file.path.split('/').last,
        ),
        'type': type,
      });

      print('📦 [REGISTRATION-UPLOAD] FormData creado, enviando...');
      print(
        '🌐 [REGISTRATION-UPLOAD] URL: ${_dio.options.baseUrl}/api/uploads/register-image',
      );

      // Hacer la petición (sin token de autenticación)
      final response = await _dio.post(
        '/api/uploads/register-image',
        data: formData,
        options: Options(
          headers: {
            'ngrok-skip-browser-warning': 'true',
            // NO incluir Authorization header
          },
          sendTimeout: Duration(seconds: 60),
          receiveTimeout: Duration(seconds: 60),
        ),
      );

      print(
        '📨 [REGISTRATION-UPLOAD] Respuesta recibida: ${response.statusCode}',
      );
      print('📄 [REGISTRATION-UPLOAD] Data: ${response.data}');

      // Verificar respuesta exitosa
      if (response.statusCode == 200 || response.statusCode == 201) {
        if (response.data != null &&
            response.data is Map &&
            response.data['success'] == true &&
            response.data['url'] != null) {
          final url = response.data['url'] as String;
          print('✅ [REGISTRATION-UPLOAD] Upload exitoso: $url');
          return url;
        } else {
          throw Exception('Respuesta del servidor sin URL: ${response.data}');
        }
      } else {
        throw Exception(
          'Error HTTP ${response.statusCode}: ${response.statusMessage}',
        );
      }
    } on DioException catch (dioError) {
      print('❌ [REGISTRATION-UPLOAD] DioException:');
      print('   Tipo: ${dioError.type}');
      print('   Mensaje: ${dioError.message}');
      print('   Response: ${dioError.response?.data}');
      print('   Status Code: ${dioError.response?.statusCode}');

      // Manejo específico de errores
      switch (dioError.type) {
        case DioExceptionType.connectionTimeout:
          throw Exception(
            'Timeout de conexión. Verifica tu conexión a internet.',
          );
        case DioExceptionType.sendTimeout:
          throw Exception(
            'Timeout enviando archivo. El archivo podría ser muy grande.',
          );
        case DioExceptionType.receiveTimeout:
          throw Exception('Timeout recibiendo respuesta del servidor.');
        case DioExceptionType.badResponse:
          final statusCode = dioError.response?.statusCode;
          final message =
              dioError.response?.data?['message'] ?? 'Error del servidor';
          throw Exception('Error del servidor ($statusCode): $message');
        case DioExceptionType.cancel:
          throw Exception('Operación cancelada.');
        case DioExceptionType.unknown:
          throw Exception(
            'Error de conexión. Verifica que el servidor esté disponible.',
          );
        default:
          throw Exception('Error de red: ${dioError.message}');
      }
    } catch (e) {
      print('❌ [REGISTRATION-UPLOAD] Error general: $e');
      throw Exception('Error al subir archivo: $e');
    }
  }
}
