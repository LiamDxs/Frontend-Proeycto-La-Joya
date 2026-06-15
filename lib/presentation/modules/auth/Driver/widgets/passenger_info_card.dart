// lib/presentation/modules/auth/Driver/widgets/passenger_info_card.dart
import 'package:flutter/material.dart';
import 'package:joya_express/core/constants/app_text_styles.dart';
import 'package:flutter_animate/flutter_animate.dart';

/// Widget reutilizable que muestra la información del pasajero
/// Incluye avatar, nombre, rating, direcciones, métodos de pago y precio
class PassengerInfoCard extends StatelessWidget {
  final dynamic request;
  final VoidCallback? onTap;
  final bool showFullInfo;

  const PassengerInfoCard({
    super.key,
    required this.request,
    this.onTap,
    this.showFullInfo = true,
  });

  @override
  Widget build(BuildContext context) {
    // ✅ NUEVA ESTRUCTURA: Extraer datos del pasajero usando la nueva estructura
    final pasajeroData = _getProperty(request, ['pasajero']);
    print('🔍 DEBUG PassengerInfoCard - Pasajero data: $pasajeroData');

    // Extraer foto: puede estar como 'foto' o 'foto_perfil'
    final foto =
        pasajeroData != null
            ? (pasajeroData['foto'] ?? pasajeroData['foto_perfil'])
            : null;
    final nombre = pasajeroData != null ? pasajeroData['nombre'] : 'Pasajero';
    final rating = pasajeroData != null ? (pasajeroData['rating'] ?? 0.0) : 0.0;

    print('🧑 DEBUG PassengerInfoCard - Datos extraídos:');
    print('   Nombre: $nombre');
    print('   Foto: $foto');
    print('   Rating: $rating');

    // Datos del viaje - usando estructura anidada correcta
    final direccionOrigen =
        _getProperty(request, [
          'origen.direccion',
        ]) ?? // Para estructura anidada
        _getProperty(request, ['origenDireccion']) ?? // Para estructura plana
        _getProperty(request, ['origen_direccion']) ??
        'Dirección origen no especificada';

    final direccionDestino =
        _getProperty(request, [
          'destino.direccion',
        ]) ?? // Para estructura anidada
        _getProperty(request, ['destinoDireccion']) ?? // Para estructura plana
        _getProperty(request, ['destino_direccion']) ??
        'Dirección destino no especificada';

    print('🗺️ DEBUG PassengerInfoCard - Direcciones:');
    print('   Origen: $direccionOrigen');
    print('   Destino: $direccionDestino');

    final precio =
        _getDoubleProperty(request, [
          'precioSugerido',
          'precio_sugerido',
          'precio',
        ]) ??
        0.0;

    print('💰 DEBUG PassengerInfoCard - Precio:');
    print('   Precio extraído: $precio');
    print('   precio_sugerido raw: ${request['precio_sugerido']}');

    final distanciaKm =
        _getDoubleProperty(request, ['distanciaKm', 'distancia_km']) ?? 0.0;

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.2),
        ),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).colorScheme.shadow.withValues(alpha: 0.1),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Información del pasajero
                Row(
                  children: [
                    // Avatar
                    _buildAvatar(foto, nombre),
                    const SizedBox(width: 12),

                    // Información principal
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Fila superior: Nombre + Precio
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  nombre,
                                  style: AppTextStyles.poppinsSubtitle.copyWith(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color:
                                        Theme.of(context).colorScheme.onSurface,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              _buildPriceChip(precio),
                            ],
                          ),

                          const SizedBox(height: 8),

                          // Rating y distancia
                          Row(
                            children: [
                              _buildRating(
                                rating.toDouble(),
                                0,
                              ), // votos = 0 por defecto
                              const SizedBox(width: 12),
                              if (distanciaKm > 0)
                                _buildDistanceChip(context, distanciaKm),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                if (showFullInfo) ...[
                  const SizedBox(height: 16),

                  // Separador
                  Container(height: 1, color: const Color(0xFFecf0f1)),

                  const SizedBox(height: 16),

                  // Rating del pasajero
                  if (rating > 0)
                    Row(
                      children: [
                        Icon(Icons.star, size: 16, color: Colors.amber),
                        const SizedBox(width: 4),
                        Text(
                          '${rating.toStringAsFixed(1)}',
                          style: AppTextStyles.interBodySmall.copyWith(
                            fontSize: 12,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurface.withValues(alpha: 0.7),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Construye el avatar del pasajero
  Widget _buildAvatar(String? foto, String nombre) {
    return Container(
      width: 50,
      height: 50,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.grey[300],
      ),
      child:
          (foto != null && foto.isNotEmpty)
              ? ClipOval(
                child: Image.network(
                  foto,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => _buildAvatarFallback(nombre),
                ),
              )
              : _buildAvatarFallback(nombre),
    );
  }

  /// Fallback del avatar con inicial del nombre
  Widget _buildAvatarFallback(String nombre) {
    final inicial = nombre.isNotEmpty ? nombre[0].toUpperCase() : 'P';
    return Center(
      child: Text(
        inicial,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  /// Chip del precio
  Widget _buildPriceChip(double precio) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.green, Colors.green.withValues(alpha: 0.8)],
        ),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.green.withValues(alpha: 0.3),
            blurRadius: 4,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Text(
        'S/ ${precio.toStringAsFixed(1)}',
        style: AppTextStyles.poppinsButton.copyWith(
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  /// Rating del pasajero
  Widget _buildRating(double rating, int votos) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.star, size: 16, color: Colors.amber),
        const SizedBox(width: 4),
        Text(
          '${rating.toStringAsFixed(1)} (${votos})',
          style: AppTextStyles.interBodySmall.copyWith(
            fontSize: 12,
            color: Colors.grey[600],
          ),
        ),
      ],
    );
  }

  /// Distancia del viaje
  Widget _buildDistanceChip(BuildContext context, double distanciaKm) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        '${distanciaKm.toStringAsFixed(1)} km',
        style: AppTextStyles.interBodySmall.copyWith(
          fontSize: 12,
          color: Theme.of(context).colorScheme.onSecondaryContainer,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  /// Método auxiliar para obtener propiedades de forma segura
  dynamic _getProperty(dynamic obj, List<String> keys) {
    if (obj == null) return null;

    for (String key in keys) {
      try {
        if (obj is Map<String, dynamic>) {
          // Manejar propiedades anidadas como "origen.direccion"
          final parts = key.split('.');
          dynamic current = obj;

          for (String part in parts) {
            if (current is Map<String, dynamic> && current.containsKey(part)) {
              current = current[part];
            } else {
              current = null;
              break;
            }
          }

          if (current != null && current.toString().trim().isNotEmpty) {
            return current;
          }
        } else if (obj.runtimeType.toString().contains('RideRequestModel')) {
          switch (key) {
            case 'foto':
            case 'usuarioFoto':
              return obj.usuarioFoto;
            case 'nombre':
            case 'usuarioNombre':
              return obj.usuarioNombre;
            case 'direccion':
            case 'origenDireccion':
              return obj.origenDireccion;
            case 'destinoDireccion':
              return obj.destinoDireccion;
            case 'metodos':
            case 'metodosPago':
              return obj.metodosPago;
            case 'rating':
            case 'usuarioRating':
              return obj.usuarioRating;
            case 'votos':
            case 'usuarioVotos':
              return obj.usuarioVotos;
            case 'precio':
            case 'tarifaMaxima':
            case 'precioSugerido':
              return obj.precioSugerido ?? obj.tarifaMaxima;
            case 'pasajero':
              if (obj.pasajero != null) {
                return {
                  'nombre': obj.pasajero!.nombre,
                  'foto_perfil': obj.pasajero!.fotoPerfil,
                  'rating': obj.pasajero!.rating,
                };
              }
              break;
            case 'pasajero.nombre':
              return obj.pasajero?.nombre;
            case 'pasajero.foto':
            case 'pasajero.foto_perfil':
              return obj.pasajero?.fotoPerfil;
            case 'pasajero.rating':
              return obj.pasajero?.rating;
          }
        }
      } catch (e) {
        continue;
      }
    }
    return null;
  }

  /// Método auxiliar para obtener doubles de forma segura
  double? _getDoubleProperty(dynamic obj, List<String> keys) {
    final value = _getProperty(obj, keys);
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
}
