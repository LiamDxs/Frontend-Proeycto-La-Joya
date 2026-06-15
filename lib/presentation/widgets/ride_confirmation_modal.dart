import 'dart:async';
import 'package:flutter/material.dart';
import 'package:joya_express/presentation/modules/home/screens/ride_tracking_screen.dart';

/// Modal que se muestra al pasajero cuando el conductor acepta su oferta
class RideConfirmationModal extends StatefulWidget {
  final String rideId;
  final String driverName;
  final String? driverPhone;
  final double pickupLat;
  final double pickupLng;
  final double destinationLat;
  final double destinationLng;
  final double fare;
  final String pickupAddress;
  final String destinationAddress;

  const RideConfirmationModal({
    super.key,
    required this.rideId,
    required this.driverName,
    this.driverPhone,
    required this.pickupLat,
    required this.pickupLng,
    required this.destinationLat,
    required this.destinationLng,
    required this.fare,
    this.pickupAddress = 'Punto de recogida',
    this.destinationAddress = 'Destino',
  });

  @override
  State<RideConfirmationModal> createState() => _RideConfirmationModalState();
}

class _RideConfirmationModalState extends State<RideConfirmationModal>
    with TickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _scaleAnimation;
  late Animation<double> _fadeAnimation;

  Timer? _autoCloseTimer;
  int _countdown = 5;

  @override
  void initState() {
    super.initState();

    _animationController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );

    _scaleAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.elasticOut),
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeIn),
    );

    _animationController.forward();

    // Iniciar countdown
    _startCountdown();
  }

  @override
  void dispose() {
    _animationController.dispose();
    _autoCloseTimer?.cancel();
    super.dispose();
  }

  void _startCountdown() {
    _autoCloseTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() {
        _countdown--;
      });

      if (_countdown <= 0) {
        timer.cancel();
        _navigateToTracking();
      }
    });
  }

  void _navigateToTracking() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder:
            (context) => RideTrackingScreen(
              rideData: {
                'viaje_id': widget.rideId,
                'conductor_nombre': widget.driverName,
                'conductor_telefono': widget.driverPhone ?? '',
                'origen': widget.pickupAddress,
                'destino': widget.destinationAddress,
                'tarifa_propuesta': widget.fare,
                'origen_lat': widget.pickupLat,
                'origen_lng': widget.pickupLng,
                'destino_lat': widget.destinationLat,
                'destino_lng': widget.destinationLng,
              },
            ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.7),
      child: Center(
        child: AnimatedBuilder(
          animation: _animationController,
          builder: (context, child) {
            return Transform.scale(
              scale: _scaleAnimation.value,
              child: Opacity(
                opacity: _fadeAnimation.value,
                child: Container(
                  margin: const EdgeInsets.all(24),
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.2),
                        blurRadius: 15,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Icono de éxito
                      Container(
                        width: 80,
                        height: 80,
                        decoration: BoxDecoration(
                          color: Colors.green.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.check_circle,
                          color: Colors.green,
                          size: 50,
                        ),
                      ),

                      const SizedBox(height: 20),

                      // Título
                      const Text(
                        '¡Oferta Aceptada!',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Colors.green,
                        ),
                        textAlign: TextAlign.center,
                      ),

                      const SizedBox(height: 12),

                      // Descripción
                      const Text(
                        'Tu conductor está en camino.\nDirígete al punto de encuentro.',
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.grey,
                          height: 1.4,
                        ),
                        textAlign: TextAlign.center,
                      ),

                      const SizedBox(height: 24),

                      // Información del conductor
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.grey.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 25,
                              backgroundColor: Colors.blue.withValues(
                                alpha: 0.1,
                              ),
                              child: const Icon(
                                Icons.person,
                                color: Colors.blue,
                                size: 30,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    widget.driverName,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    widget.driverPhone ?? 'Sin teléfono',
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: Colors.grey[600],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (widget.driverPhone != null)
                              IconButton(
                                onPressed: () {
                                  // TODO: Implementar llamada
                                },
                                icon: const Icon(
                                  Icons.phone,
                                  color: Colors.blue,
                                ),
                              ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 24),

                      // Precio
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.blue.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.attach_money,
                              color: Colors.blue,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Precio: S/ ${widget.fare.toStringAsFixed(2)}',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.blue,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 24),

                      // Countdown y botón
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.orange.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.access_time,
                                  color: Colors.orange,
                                  size: 18,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Redirigiendo en $_countdown segundos',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: Colors.orange,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                onPressed: _navigateToTracking,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.blue[800],
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 16,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                child: const Text(
                                  'Ir al Seguimiento',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Función global para mostrar el modal de confirmación de viaje
void showRideConfirmationModal({
  required BuildContext context,
  required String rideId,
  required String driverName,
  String? driverPhone,
  required String pickupAddress,
  required String destinationAddress,
  required double pickupLat,
  required double pickupLng,
  required double destinationLat,
  required double destinationLng,
  required double fare,
  int estimatedArrivalMinutes = 5,
}) {
  showDialog(
    context: context,
    barrierDismissible: false,
    builder:
        (context) => RideConfirmationModal(
          rideId: rideId,
          driverName: driverName,
          driverPhone: driverPhone,
          pickupLat: pickupLat,
          pickupLng: pickupLng,
          destinationLat: destinationLat,
          destinationLng: destinationLng,
          fare: fare,
          pickupAddress: pickupAddress,
          destinationAddress: destinationAddress,
        ),
  );
}
