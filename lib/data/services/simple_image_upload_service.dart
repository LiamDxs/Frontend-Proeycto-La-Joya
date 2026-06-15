import 'dart:io';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/network/api_endpoints.dart';

class SimpleImageUploadService {
  final Dio _dio;

  SimpleImageUploadService(this._dio);

  /// Subir imagen - Método súper simple
  ///
  /// [file] - Archivo de imagen a subir
  /// [type] - Tipo de imagen: 'profile', 'vehicle', 'driver_profile', 'driver_vehicle'
  ///
  /// Retorna la URL de la imagen subida
  Future<String> uploadImage({
    required File file,
    required String
    type, // 'profile', 'vehicle', 'driver_profile', 'driver_vehicle'
  }) async {
    try {
      print('📤 [SIMPLE-UPLOAD] Iniciando subida...');
      print('📁 [SIMPLE-UPLOAD] Archivo: ${file.path}');
      print('🖼️ [SIMPLE-UPLOAD] Tipo: $type');

      // Verificar que el archivo existe
      if (!await file.exists()) {
        throw Exception('El archivo no existe: ${file.path}');
      }

      // Obtener token de autenticación
      final token = await _getAccessToken();
      if (token == null) {
        print('❌ [SIMPLE-UPLOAD] No hay token en SharedPreferences');
        throw Exception('No hay token de autenticación');
      }

      print('🔑 [SIMPLE-UPLOAD] Token obtenido: ${token.substring(0, 20)}...');

      // Detectar tipo MIME basado en la extensión
      String? contentType;
      final fileName = file.path.split('/').last.toLowerCase();
      if (fileName.endsWith('.jpg') || fileName.endsWith('.jpeg')) {
        contentType = 'image/jpeg';
      } else if (fileName.endsWith('.png')) {
        contentType = 'image/png';
      } else if (fileName.endsWith('.webp')) {
        contentType = 'image/webp';
      } else if (fileName.endsWith('.gif')) {
        contentType = 'image/gif';
      }

      print('🔍 [SIMPLE-UPLOAD] Tipo MIME detectado: $contentType');

      // Crear FormData (el backend ahora acepta por extensión)
      final formData = FormData.fromMap({
        'image': await MultipartFile.fromFile(
          file.path,
          filename: file.path.split('/').last,
        ),
        'type': type,
      });

      print('📦 [SIMPLE-UPLOAD] FormData creado, enviando...');
      print(
        '🌐 [SIMPLE-UPLOAD] URL: ${_dio.options.baseUrl}/api/uploads/image',
      );
      print(
        '🔑 [SIMPLE-UPLOAD] Authorization: Bearer ${token.substring(0, 20)}...',
      );

      // Enviar al backend
      final response = await _dio.post(
        '/api/uploads/image',
        data: formData,
        options: Options(
          headers: {
            'Authorization': 'Bearer $token',
            'ngrok-skip-browser-warning': 'true',
          },
          sendTimeout: const Duration(seconds: 60),
          receiveTimeout: const Duration(seconds: 60),
        ),
      );

      print('📡 [SIMPLE-UPLOAD] Response status: ${response.statusCode}');
      print('📄 [SIMPLE-UPLOAD] Response headers: ${response.headers}');

      print('✅ [SIMPLE-UPLOAD] Respuesta recibida: ${response.statusCode}');
      print('📄 [SIMPLE-UPLOAD] Data: ${response.data}');

      // Verificar respuesta
      if (response.statusCode == 200 || response.statusCode == 201) {
        if (response.data != null && response.data is Map) {
          if (response.data['success'] == true &&
              response.data['url'] != null) {
            final imageUrl = response.data['url'] as String;
            print('🎉 [SIMPLE-UPLOAD] ¡Éxito! URL: $imageUrl');
            return imageUrl;
          } else {
            throw Exception('Respuesta del servidor sin URL: ${response.data}');
          }
        } else {
          throw Exception('Respuesta inválida del servidor');
        }
      } else {
        throw Exception('Error del servidor: ${response.statusCode}');
      }
    } on DioException catch (e) {
      print('❌ [SIMPLE-UPLOAD] Error de Dio: ${e.message}');
      print('❌ [SIMPLE-UPLOAD] Response: ${e.response?.data}');

      if (e.response?.statusCode == 401) {
        throw Exception('No autorizado. Verifica tu sesión');
      } else if (e.response?.statusCode == 400) {
        throw Exception('Archivo inválido o datos incorrectos');
      } else if (e.response?.statusCode == 503) {
        throw Exception('Servicio de almacenamiento no disponible');
      } else {
        throw Exception('Error de conexión: ${e.message}');
      }
    } catch (e) {
      print('❌ [SIMPLE-UPLOAD] Error inesperado: $e');
      throw Exception('Error inesperado: $e');
    }
  }

  /// Obtener token de acceso desde SharedPreferences
  Future<String?> _getAccessToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // Debug: Ver todas las claves guardadas
      final keys = prefs.getKeys();
      print('🔍 [SIMPLE-UPLOAD] Claves en SharedPreferences: $keys');

      final token = prefs.getString('access_token');
      print(
        '🔍 [SIMPLE-UPLOAD] Token encontrado: ${token != null ? "${token.substring(0, 20)}..." : "null"}',
      );

      return token;
    } catch (e) {
      print('❌ [SIMPLE-UPLOAD] Error obteniendo token: $e');
      return null;
    }
  }
}
