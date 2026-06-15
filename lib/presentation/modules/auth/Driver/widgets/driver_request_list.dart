// lib/presentation/modules/auth/Driver/widgets/driver_request_list.dart
import 'package:flutter/material.dart';
import 'package:joya_express/core/constants/app_text_styles.dart';

/// DriverRequestList
/// -----------------
/// Widget que muestra la lista de solicitudes de pasajeros.
/// Incluye estado vacío, manejo de errores y pull-to-refresh.

/**
 * DriverRequestList OPTIMIZADA
 * -----------------
 * Versión compacta que permite ver 5-6 solicitudes en pantalla
 */
class DriverRequestList extends StatelessWidget {
  final List<dynamic>? solicitudes;
  final Future<void> Function()? onRefresh;
  final Function(dynamic)? onRequestTap;

  const DriverRequestList({
    super.key,
    this.solicitudes,
    this.onRefresh,
    this.onRequestTap,
  });

  @override
  Widget build(BuildContext context) {
    // Estado vacío
    if (solicitudes == null || solicitudes!.isEmpty) {
      return _buildEmptyState();
    }

    // Lista optimizada con menos espaciado
    return RefreshIndicator(
      onRefresh: onRefresh ?? () async {},
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(
          horizontal: 8,
          vertical: 4,
        ), // ✅ Reducido
        itemCount: solicitudes!.length,
        itemBuilder: (context, index) {
          final request = solicitudes![index];
          return _CompactRequestCard(
            request: request,
            onTap: () => onRequestTap?.call(request),
          );
        },
      ),
    );
  }

  /// Estado vacío compacto
  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.location_searching,
            size: 48, // ✅ Reducido de 64
            color: Colors.grey[400],
          ),
          const SizedBox(height: 12), // ✅ Reducido
          Text(
            'Buscando solicitudes...',
            style: AppTextStyles.poppinsHeading3.copyWith(
              fontSize: 16, // ✅ Reducido
              color: Colors.grey[600],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Las solicitudes cercanas aparecerán aquí.',
            style: AppTextStyles.interBodySmall.copyWith(
              fontSize: 12, // ✅ Reducido
              color: Colors.grey[500],
            ),
          ),
        ],
      ),
    );
  }
}

class _CompactRequestCard extends StatelessWidget {
  final dynamic request;
  final VoidCallback? onTap;

  const _CompactRequestCard({required this.request, this.onTap});

  @override
  Widget build(BuildContext context) {
    // Manejo seguro de propiedades del request

    // ✅ DEBUG: Imprimir datos recibidos
    print('🔍 DEBUG driver_request_list.dart - Request data: $request');

    // ✅ NUEVA ESTRUCTURA: Extraer datos del pasajero usando la nueva estructura
    final pasajeroData = _getProperty(request, ['pasajero']);
    print('🔍 DEBUG driver_request_list.dart - Pasajero data: $pasajeroData');

    final foto = pasajeroData != null ? pasajeroData['foto_perfil'] : null;
    final nombre = pasajeroData != null ? pasajeroData['nombre'] : 'Pasajero';
    final rating = pasajeroData != null ? (pasajeroData['rating'] ?? 0.0) : 0.0;

    // Datos del viaje
    final origenDireccion =
        _getProperty(request, ['origen', 'direccion']) ??
        _getProperty(request, ['origenDireccion']) ??
        _getProperty(request, ['origen_direccion']) ??
        'Dirección origen no especificada';

    final destinoDireccion =
        _getProperty(request, ['destino', 'direccion']) ??
        _getProperty(request, ['destinoDireccion']) ??
        _getProperty(request, ['destino_direccion']) ??
        'Dirección destino no especificada';

    final precio =
        _getDoubleProperty(request, [
          'precioSugerido',
          'precio_sugerido',
          'precio',
        ]) ??
        0.0;

    final distanciaKm =
        _getDoubleProperty(request, ['distanciaKm', 'distancia_km']) ?? 0.0;

    final metodos = _getProperty(request, [
      'metodos',
      'metodosPago',
      'metodo_pago_preferido',
    ]);
    String metodo;
    if (metodos is List && metodos.isNotEmpty) {
      metodo = metodos.first.toString();
    } else if (metodos is String) {
      metodo = metodos;
    } else {
      metodo = 'efectivo';
    }

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 3), // ✅ Reducido de 6
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.2),
          width: 1,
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
            padding: const EdgeInsets.all(12), // ✅ Reducido de 16
            child: Row(
              children: [
                // Avatar compacto
                _buildCompactAvatar(context, foto, nombre),
                const SizedBox(width: 12),

                // Contenido principal
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min, // ✅ Importante
                    children: [
                      // Fila superior: Nombre + Precio
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              nombre,
                              style: AppTextStyles.poppinsSubtitle.copyWith(
                                fontSize: 14, // ✅ Reducido
                                fontWeight: FontWeight.w600,
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          _buildPriceChip(context, precio),
                        ],
                      ),

                      const SizedBox(height: 4), // ✅ Reducido
                      // Dirección origen (punto de recogida)
                      Text(
                        '📍 $origenDireccion',
                        style: AppTextStyles.interBodySmall.copyWith(
                          fontSize: 11,
                          color: Theme.of(
                            context,
                          ).colorScheme.onSurface.withValues(alpha: 0.8),
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),

                      const SizedBox(height: 3),

                      // Dirección destino
                      Text(
                        '🎯 $destinoDireccion',
                        style: AppTextStyles.interBodySmall.copyWith(
                          fontSize: 10,
                          color: Theme.of(
                            context,
                          ).colorScheme.onSurface.withValues(alpha: 0.6),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),

                      const SizedBox(height: 6), // ✅ Reducido
                      // Fila inferior: Rating + Distancia
                      Row(
                        children: [
                          _buildCompactRating(
                            rating.toDouble(),
                            0,
                          ), // votos = 0 por defecto
                          const SizedBox(width: 8),
                          if (distanciaKm > 0)
                            _buildDistanceChip(context, distanciaKm),
                          const SizedBox(width: 8),
                          _buildPaymentMethodChip(context, metodo),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Avatar más pequeño
  Widget _buildCompactAvatar(
    BuildContext context,
    String? foto,
    String nombre,
  ) {
    return Container(
      width: 40, // ✅ Reducido de 50
      height: 40,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Theme.of(context).primaryColor.withValues(alpha: 0.2),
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

  Widget _buildAvatarFallback(String nombre) {
    return Center(
      child: Text(
        nombre.isNotEmpty ? nombre[0].toUpperCase() : '?',
        style: AppTextStyles.poppinsButton.copyWith(
          fontSize: 16, // ✅ Reducido
          color: Colors.white,
        ),
      ),
    );
  }

  /// Precio más compacto
  Widget _buildPriceChip(BuildContext context, double precio) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 3,
      ), // ✅ Reducido
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Theme.of(context).primaryColor,
            Theme.of(context).primaryColor.withValues(alpha: 0.8),
          ],
        ),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).primaryColor.withValues(alpha: 0.3),
            blurRadius: 4,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Text(
        'S/ ${precio.toStringAsFixed(1)}',
        style: AppTextStyles.poppinsButton.copyWith(
          fontSize: 12, // ✅ Reducido
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  /// Rating muy compacto
  Widget _buildCompactRating(double rating, int votos) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.star,
          size: 12, // ✅ Muy pequeño
          color: Colors.amber,
        ),
        const SizedBox(width: 2),
        Text(
          '${rating.toStringAsFixed(1)} (${votos})',
          style: AppTextStyles.interBodySmall.copyWith(
            fontSize: 10, // ✅ Muy pequeño
            color: Colors.grey[600],
          ),
        ),
      ],
    );
  }

  /// Distancia compacta
  Widget _buildDistanceChip(BuildContext context, double distanciaKm) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        '${distanciaKm.toStringAsFixed(1)} km',
        style: AppTextStyles.interBodySmall.copyWith(
          fontSize: 10,
          color: Theme.of(context).colorScheme.onSecondaryContainer,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildPaymentMethodChip(BuildContext context, String metodo) {
    IconData icon;
    switch (metodo) {
      case 'yape':
        icon = Icons.phone_android;
        break;
      case 'plin':
        icon = Icons.account_balance_wallet;
        break;
      default:
        icon = Icons.money;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 12,
            color: Theme.of(context).colorScheme.onTertiaryContainer,
          ),
          const SizedBox(width: 4),
          Text(
            metodo,
            style: AppTextStyles.interBodySmall.copyWith(
              fontSize: 10,
              color: Theme.of(context).colorScheme.onTertiaryContainer,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  /// Método auxiliar para obtener propiedades de forma segura
  static dynamic _getProperty(dynamic obj, List<String> keys) {
    if (obj == null) return null;

    for (String key in keys) {
      try {
        if (obj is Map<String, dynamic>) {
          // Manejar propiedades anidadas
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
          // Si es un objeto modelo, intentar acceder por reflexión o propiedades conocidas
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
              return obj.tarifaMaxima;
            case 'destinoDireccion':
              return obj.destinoDireccion;
            case 'pasajero':
              return {
                'nombre': obj.usuarioNombre,
                'foto_perfil': obj.usuarioFoto,
                'rating': obj.usuarioRating ?? 0.0,
              };
            case 'pasajero.nombre':
              return obj.usuarioNombre;
            case 'pasajero.foto':
            case 'pasajero.foto_perfil':
              return obj.usuarioFoto;
            case 'pasajero.rating':
              return obj.usuarioRating;
          }
        }
      } catch (e) {
        // Continuar con la siguiente clave si hay error
        continue;
      }
    }
    return null;
  }

  /// Método auxiliar para obtener doubles de forma segura
  static double? _getDoubleProperty(dynamic obj, List<String> keys) {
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
