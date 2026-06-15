import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:joya_express/core/constants/app_text_styles.dart';

/// Pantalla que muestra el historial de viajes del conductor.
/// Los datos son simulados ya que no existe un backend disponible.
class DriverTripHistoryScreen extends StatelessWidget {
  const DriverTripHistoryScreen({super.key});

  /// Lista simulada de viajes realizados
  List<_TripHistoryItem> _generateMockTrips() {
    return [
      _TripHistoryItem(
        id: 'JX-1001',
        pickup: 'Av. Siempre Viva 123',
        destination: 'Plaza Central',
        date: DateTime.now().subtract(const Duration(days: 1, hours: 2)),
        price: 15.5,
      ),
      _TripHistoryItem(
        id: 'JX-0999',
        pickup: 'Calle Falsa 742',
        destination: 'Terminal Terrestre',
        date: DateTime.now().subtract(const Duration(days: 3, hours: 5)),
        price: 22.0,
      ),
      _TripHistoryItem(
        id: 'JX-0992',
        pickup: 'Parque Principal',
        destination: 'Universidad Nacional',
        date: DateTime.now().subtract(const Duration(days: 7, hours: 1)),
        price: 8.75,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final trips = _generateMockTrips();

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back,
            color: Theme.of(context).colorScheme.onSurface,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Historial de viajes',
          style: AppTextStyles.poppinsHeading2.copyWith(
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ),
      body: ListView.builder(
        itemCount: trips.length,
        padding: const EdgeInsets.all(16),
        itemBuilder: (context, index) {
          final trip = trips[index];
          return _TripCard(item: trip)
              .animate(delay: (index * 100).ms)
              .fadeIn(duration: 600.ms)
              .slideX(begin: 0.3, end: 0);
        },
      ),
    );
  }
}

/// Modelo simple para un elemento de historial
class _TripHistoryItem {
  final String id;
  final String pickup;
  final String destination;
  final DateTime date;
  final double price;

  _TripHistoryItem({
    required this.id,
    required this.pickup,
    required this.destination,
    required this.date,
    required this.price,
  });
}

/// Tarjeta que muestra la información resumida de un viaje
class _TripCard extends StatelessWidget {
  final _TripHistoryItem item;

  const _TripCard({required this.item});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.2),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).colorScheme.shadow.withValues(alpha: 0.08),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ListTile(
        title: Text(
          item.destination,
          style: AppTextStyles.poppinsSubtitle.copyWith(
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(
                  Icons.location_on_outlined,
                  size: 16,
                  color: Theme.of(context).colorScheme.primary,
                ),
                SizedBox(width: 4),
                Expanded(
                  child: Text(
                    'Desde: ${item.pickup}',
                    style: AppTextStyles.interBodySmall.copyWith(
                      color: Theme.of(
                        context,
                      ).colorScheme.onSurface.withValues(alpha: 0.8),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(
                  Icons.access_time,
                  size: 16,
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: 0.6),
                ),
                SizedBox(width: 4),
                Text(
                  _formatDate(item.date),
                  style: AppTextStyles.interCaption.copyWith(
                    color: Theme.of(
                      context,
                    ).colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
          ],
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
            'S/ ${item.price.toStringAsFixed(2)}',
            style: AppTextStyles.poppinsButton.copyWith(
              fontSize: 12,
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }
}
