/// Entidad que representa la información del pasajero
/// que se muestra a los conductores en las solicitudes de viaje
class PassengerInfo {
  final String nombre;
  final String? fotoPerfil;
  final double rating;

  const PassengerInfo({
    required this.nombre,
    this.fotoPerfil,
    this.rating = 0.0,
  });

  @override
  String toString() {
    return 'PassengerInfo(nombre: $nombre, rating: $rating)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PassengerInfo &&
        other.nombre == nombre &&
        other.fotoPerfil == fotoPerfil &&
        other.rating == rating;
  }

  @override
  int get hashCode {
    return nombre.hashCode ^ fotoPerfil.hashCode ^ rating.hashCode;
  }
}
