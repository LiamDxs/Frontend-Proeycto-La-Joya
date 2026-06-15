import '../../domain/entities/ride_request_entity.dart';
import 'passenger_info_model.dart';

// RideRequestModel extiende RideRequestEntity para heredar todas sus propiedades
// Pero añade funcionalidades específicas de la capa de datos (JSON conversion)
class RideRequestModel extends RideRequest {
  // Constructor que simplemente pasa todos los parámetros al constructor padre
  RideRequestModel({
    String? id, // Pasa el id al constructor de RideRequestEntity
    required double origenLat,
    required double origenLng,
    required double destinoLat,
    required double destinoLng,
    String? origenDireccion,
    String? destinoDireccion,
    double? precioSugerido,
    String? notas,
    String metodoPagoPreferido = 'efectivo',
    String? estado,
    DateTime? fechaCreacion,
    PassengerInfoModel? pasajero, // ✅ NUEVA propiedad
    double? distanciaKm,
    int? tiempoEstimadoMinutos,
  }) : super(
         id: id,
         origenLat: origenLat,
         origenLng: origenLng,
         destinoLat: destinoLat,
         destinoLng: destinoLng,
         origenDireccion: origenDireccion,
         destinoDireccion: destinoDireccion,
         precioSugerido: precioSugerido,
         notas: notas,
         metodoPagoPreferido: metodoPagoPreferido,
         estado: estado,
         fechaCreacion: fechaCreacion,
         pasajero: pasajero, // ✅ NUEVA propiedad
         distanciaKm: distanciaKm,
         tiempoEstimadoMinutos: tiempoEstimadoMinutos,
       );
  // Factory constructor que convierte un Map<String, dynamic> a RideRequestModel
  // Se usa cuando recibimos datos del servidor en formato JSON
  factory RideRequestModel.fromJson(Map<String, dynamic> json) {
    // El servidor puede devolver la respuesta en diferentes formatos
    // Formato 1: { data: { viaje: {...} } } - respuesta completa del servidor
    // Formato 2: { viaje: {...} } - respuesta directa del viaje
    // Formato 3: {...} - datos directos del viaje

    Map<String, dynamic> viajeData;

    if (json.containsKey('data') && json['data'] != null) {
      // Caso: { data: { viaje: {...} } }
      if (json['data'].containsKey('viaje')) {
        viajeData = json['data']['viaje'];
      } else {
        // Caso: { data: {...} } - datos directos en data
        viajeData = json['data'];
      }
    } else if (json.containsKey('viaje')) {
      // Caso: { viaje: {...} }
      viajeData = json['viaje'];
    } else {
      // Caso: {...} - datos directos
      viajeData = json;
    }

    return RideRequestModel(
      // Extrae el ID del viaje
      id: viajeData['id'] ?? viajeData['viaje_id'],

      // Manejo seguro de coordenadas - pueden venir en diferentes formatos
      origenLat:
          _extractCoordinate(viajeData, 'origen', 'lat') ??
          _parseDouble(viajeData['origen_lat']) ??
          0.0,
      origenLng:
          _extractCoordinate(viajeData, 'origen', 'lng') ??
          _parseDouble(viajeData['origen_lng']) ??
          0.0,
      destinoLat:
          _extractCoordinate(viajeData, 'destino', 'lat') ??
          _parseDouble(viajeData['destino_lat']) ??
          0.0,
      destinoLng:
          _extractCoordinate(viajeData, 'destino', 'lng') ??
          _parseDouble(viajeData['destino_lng']) ??
          0.0,

      // Manejo seguro de direcciones
      origenDireccion:
          _extractAddress(viajeData, 'origen') ?? viajeData['origen_direccion'],
      destinoDireccion:
          _extractAddress(viajeData, 'destino') ??
          viajeData['destino_direccion'],

      precioSugerido: _parseDouble(viajeData['precio_sugerido']),
      estado: viajeData['estado'],
      fechaCreacion: _parseDate(
        viajeData['fecha_creacion'] ?? viajeData['fecha_solicitud'],
      ),
      metodoPagoPreferido: viajeData['metodo_pago_preferido'] ?? 'efectivo',

      // ✅ NUEVA: Información del pasajero
      pasajero: _extractPassengerInfo(viajeData),
      distanciaKm: _parseDouble(viajeData['distancia_km']),
      tiempoEstimadoMinutos: _parseInt(viajeData['tiempo_estimado']),
    );
  }

  // Método auxiliar para extraer coordenadas de forma segura
  static double? _extractCoordinate(
    Map<String, dynamic> data,
    String location,
    String coord,
  ) {
    try {
      if (data[location] != null && data[location][coord] != null) {
        final rawValue = data[location][coord];
        final value = _parseDouble(rawValue);
        if (value != null) {
          print('✅ Coordenada extraída $location.$coord: $value');
          return value;
        } else {
          print('❌ No se pudo parsear $location.$coord: $rawValue');
        }
      } else {
        print('⚠️ No se encontró $location.$coord en datos anidados');
        print('   data[$location]: ${data[location]}');
      }
    } catch (e) {
      print('🚨 Error extrayendo $location.$coord: $e');
    }
    return null;
  }

  // Método auxiliar para extraer direcciones de forma segura
  static String? _extractAddress(Map<String, dynamic> data, String location) {
    try {
      if (data[location] != null && data[location]['direccion'] != null) {
        return data[location]['direccion'];
      }
    } catch (e) {
      // Si hay error, devolver null para usar el valor alternativo
    }
    return null;
  }

  // Método auxiliar para parsear fechas de forma segura
  static DateTime? _parseDate(dynamic dateValue) {
    if (dateValue == null) return null;
    try {
      if (dateValue is String) {
        return DateTime.parse(dateValue);
      }
      return dateValue as DateTime?;
    } catch (e) {
      return null;
    }
  }

  // Método auxiliar para parsear doubles de forma segura
  static double? _parseDouble(dynamic value) {
    print('🔢 Parseando double: $value (tipo: ${value.runtimeType})');
    if (value == null) {
      print('   ❌ Valor null');
      return null;
    }
    try {
      if (value is double) {
        print('   ✅ Es double: $value');
        return value;
      }
      if (value is int) {
        print('   ✅ Es int, convirtiendo: ${value.toDouble()}');
        return value.toDouble();
      }
      if (value is String) {
        final parsed = double.tryParse(value);
        print('   ✅ Es string, parseado: $parsed');
        return parsed;
      }
      print('   ⚠️ Tipo no soportado: ${value.runtimeType}');
    } catch (e) {
      print('   🚨 Error en conversión: $e');
    }
    return null;
  }

  static int? _parseInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is double) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }

  // Método que convierte el objeto RideRequestModel a Map<String, dynamic>
  // Se usa cuando enviamos datos al servidor
  Map<String, dynamic> toJson() {
    return {
      // ✅ AGREGAR EL ID DEL VIAJE (MUY IMPORTANTE)
      if (id != null) 'viaje_id': id,
      if (id != null) 'id': id, // También incluir como 'id' para compatibilidad
      // Campos obligatorios que siempre se envían
      'origen_lat': origenLat,
      'origen_lng': origenLng,
      'destino_lat': destinoLat,
      'destino_lng': destinoLng,
      'metodo_pago_preferido': metodoPagoPreferido,

      // Campos opcionales: solo se incluyen si no son null
      if (origenDireccion != null) 'origen_direccion': origenDireccion,
      if (destinoDireccion != null) 'destino_direccion': destinoDireccion,
      if (precioSugerido != null) 'precio_sugerido': precioSugerido,
      if (notas != null) 'notas': notas,
      if (pasajero != null)
        'pasajero': (pasajero as PassengerInfoModel).toJson(),
      if (distanciaKm != null) 'distancia_km': distanciaKm,
      if (tiempoEstimadoMinutos != null)
        'tiempo_estimado': tiempoEstimadoMinutos,
    };
  }

  // ✅ Método auxiliar para extraer información del pasajero
  // Soporta tanto la llave 'pasajero' como 'usuario' (compatibilidad con payloads legacy)
  static PassengerInfoModel? _extractPassengerInfo(Map<String, dynamic> data) {
    try {
      final pasajeroJson = data['pasajero'] ?? data['usuario'];
      if (pasajeroJson != null && pasajeroJson is Map<String, dynamic>) {
        return PassengerInfoModel.fromJson(pasajeroJson);
      }
      return null;
    } catch (e) {
      print('⚠️ Error extrayendo información del pasajero: $e');
      return null;
    }
  }
}
