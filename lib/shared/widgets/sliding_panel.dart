import 'package:flutter/material.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../core/theme/app_theme.dart';

/// Panel deslizante reutilizable para información de viajes, detalles, etc.
/// Utiliza sliding_up_panel para una experiencia fluida
class CustomSlidingPanel extends StatefulWidget {
  final Widget body;
  final Widget panelBuilder;
  final double minHeight;
  final double maxHeight;
  final bool isDraggable;
  final PanelController? controller;
  final Function(double position)? onPanelSlide;
  final VoidCallback? onPanelOpened;
  final VoidCallback? onPanelClosed;
  final Color? backgroundColor;
  final BorderRadius? borderRadius;
  final bool showHandle;
  final String? title;

  const CustomSlidingPanel({
    super.key,
    required this.body,
    required this.panelBuilder,
    this.minHeight = 120,
    this.maxHeight = 500,
    this.isDraggable = true,
    this.controller,
    this.onPanelSlide,
    this.onPanelOpened,
    this.onPanelClosed,
    this.backgroundColor,
    this.borderRadius,
    this.showHandle = true,
    this.title,
  });

  @override
  State<CustomSlidingPanel> createState() => _CustomSlidingPanelState();
}

class _CustomSlidingPanelState extends State<CustomSlidingPanel> {
  double _panelPosition = 0.0;

  @override
  Widget build(BuildContext context) {
    return SlidingUpPanel(
      controller: widget.controller,
      minHeight: widget.minHeight,
      maxHeight: widget.maxHeight,
      isDraggable: widget.isDraggable,
      onPanelSlide: (position) {
        setState(() => _panelPosition = position);
        widget.onPanelSlide?.call(position);
      },
      onPanelOpened: widget.onPanelOpened,
      onPanelClosed: widget.onPanelClosed,
      borderRadius: widget.borderRadius ??
          const BorderRadius.vertical(top: Radius.circular(20)),
      color: widget.backgroundColor ?? AppTheme.darkSurface,
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.3),
          blurRadius: 20,
          offset: const Offset(0, -5),
        ),
      ],
      body: widget.body,
      panelBuilder: (scrollController) => _buildPanel(scrollController),
    );
  }

  Widget _buildPanel(ScrollController scrollController) {
    return Column(
      children: [
        // Handle del panel
        if (widget.showHandle) _buildHandle(),
        
        // Título del panel
        if (widget.title != null) _buildTitle(),
        
        // Contenido del panel
        Expanded(
          child: widget.panelBuilder,
        ),
      ],
    );
  }

  Widget _buildHandle() {
    return Container(
      margin: const EdgeInsets.only(top: 12, bottom: 8),
      width: 40,
      height: 4,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(2),
      ),
    )
        .animate(target: _panelPosition)
        .scaleX(
          begin: 1,
          end: 1.5,
          duration: const Duration(milliseconds: 200),
        );
  }

  Widget _buildTitle() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Row(
        children: [
          Text(
            widget.title!,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: AppTheme.primaryRed.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              _panelPosition > 0.5 ? Icons.expand_less : Icons.expand_more,
              color: AppTheme.primaryRed,
              size: 20,
            ),
          ),
        ],
      ),
    )
        .animate(target: _panelPosition)
        .fadeIn(duration: const Duration(milliseconds: 200));
  }
}

/// Panel específico para información de viajes
class RideInfoPanel extends StatelessWidget {
  final Map<String, dynamic> rideData;
  final VoidCallback? onCancelRide;
  final VoidCallback? onContactDriver;
  final PanelController? controller;

  const RideInfoPanel({
    super.key,
    required this.rideData,
    this.onCancelRide,
    this.onContactDriver,
    this.controller,
  });

  @override
  Widget build(BuildContext context) {
    return CustomSlidingPanel(
      controller: controller,
      title: 'Información del Viaje',
      minHeight: 140,
      maxHeight: 400,
      body: Container(), // El mapa va aquí
      panelBuilder: _buildRideInfo(context),
    );
  }

  Widget _buildRideInfo(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Estado del viaje
          _buildRideStatus(),
          const SizedBox(height: 16),
          
          // Información del conductor
          _buildDriverInfo(),
          const SizedBox(height: 16),
          
          // Detalles del viaje
          _buildTripDetails(),
          const SizedBox(height: 20),
          
          // Botones de acción
          _buildActionButtons(context),
        ],
      ),
    );
  }

  Widget _buildRideStatus() {
    final status = rideData['status'] ?? 'En progreso';
    final statusColor = _getStatusColor(status);
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: statusColor.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: statusColor, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: statusColor,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            status,
            style: TextStyle(
              color: statusColor,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    )
        .animate()
        .fadeIn(duration: const Duration(milliseconds: 300))
        .slideX(begin: -0.3, end: 0);
  }

  Widget _buildDriverInfo() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.darkBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppTheme.primaryRed.withValues(alpha: 0.3),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 25,
            backgroundColor: AppTheme.primaryRed,
            child: Text(
              (rideData['driverName'] ?? 'D')[0].toUpperCase(),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  rideData['driverName'] ?? 'Conductor',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                Text(
                  'Placa: ${rideData['vehiclePlate'] ?? 'ABC-123'}',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.7),
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppTheme.accentGold.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.star,
                  color: AppTheme.accentGold,
                  size: 16,
                ),
                const SizedBox(width: 4),
                Text(
                  '${rideData['driverRating'] ?? '4.8'}',
                  style: TextStyle(
                    color: AppTheme.accentGold,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    )
        .animate()
        .fadeIn(delay: const Duration(milliseconds: 100))
        .slideY(begin: 0.3, end: 0);
  }

  Widget _buildTripDetails() {
    return Column(
      children: [
        _buildDetailRow(Icons.location_on, 'Origen', rideData['origin'] ?? 'Ubicación actual'),
        const SizedBox(height: 8),
        _buildDetailRow(Icons.flag, 'Destino', rideData['destination'] ?? 'Destino seleccionado'),
        const SizedBox(height: 8),
        _buildDetailRow(Icons.attach_money, 'Tarifa', '\$${rideData['fare'] ?? '0'}'),
      ],
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, color: AppTheme.primaryRed, size: 20),
        const SizedBox(width: 12),
        Text(
          '$label: ',
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.7),
            fontSize: 14,
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildActionButtons(BuildContext context) {
    return Row(
      children: [
        if (onContactDriver != null)
          Expanded(
            child: OutlinedButton.icon(
              onPressed: onContactDriver,
              icon: const Icon(Icons.phone),
              label: const Text('Contactar'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.accentGold,
                side: BorderSide(color: AppTheme.accentGold),
              ),
            ),
          ),
        if (onContactDriver != null && onCancelRide != null)
          const SizedBox(width: 12),
        if (onCancelRide != null)
          Expanded(
            child: ElevatedButton.icon(
              onPressed: onCancelRide,
              icon: const Icon(Icons.cancel),
              label: const Text('Cancelar'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryRed,
                foregroundColor: Colors.white,
              ),
            ),
          ),
      ],
    );
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'en progreso':
      case 'en camino':
        return AppTheme.accentGold;
      case 'completado':
        return Colors.green;
      case 'cancelado':
        return AppTheme.primaryRed;
      default:
        return Colors.blue;
    }
  }
}
