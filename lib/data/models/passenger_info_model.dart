import '../../domain/entities/passenger_info_entity.dart';

/// Modelo de datos para la información del pasajero
/// Extiende PassengerInfo para añadir funcionalidades de serialización JSON
class PassengerInfoModel extends PassengerInfo {
  const PassengerInfoModel({
    required super.nombre,
    super.fotoPerfil,
    super.rating,
  });

  /// Factory constructor para crear desde JSON
  factory PassengerInfoModel.fromJson(Map<String, dynamic> json) {
    return PassengerInfoModel(
      nombre: json['nombre'] ?? 'Pasajero',
      // Intentar ambas claves: 'foto' (del WebSocket) y 'foto_perfil' (estructura anterior)
      fotoPerfil: json['foto'] ?? json['foto_perfil'],
      rating: _parseDouble(json['rating']) ?? 0.0,
    );
  }

  /// Convertir a JSON
  Map<String, dynamic> toJson() {
    return {'nombre': nombre, 'foto_perfil': fotoPerfil, 'rating': rating};
  }

  /// Método auxiliar para parsear double de manera segura
  static double? _parseDouble(dynamic value) {
    if (value == null) return null;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) {
      try {
        return double.parse(value);
      } catch (e) {
        return null;
      }
    }
    return null;
  }

  /// Crear una copia con algunos valores modificados
  PassengerInfoModel copyWith({
    String? nombre,
    String? fotoPerfil,
    double? rating,
  }) {
    return PassengerInfoModel(
      nombre: nombre ?? this.nombre,
      fotoPerfil: fotoPerfil ?? this.fotoPerfil,
      rating: rating ?? this.rating,
    );
  }
}
