import 'dart:async';
import 'package:flutter/material.dart';
import 'package:joya_express/data/services/websocket_service.dart';
import 'package:get_it/get_it.dart';

/// Modal que muestra "Esperando respuesta del pasajero" con animación
/// Usado cuando el conductor envía una contraoferta
class WaitingPassengerResponseModal extends StatefulWidget {
  final String rideId;
  final double offerPrice;
  final VoidCallback? onCancel;
  final VoidCallback? onSuccess;
  final VoidCallback? onRejected;
  final VoidCallback? onOfferLost;

  const WaitingPassengerResponseModal({
    super.key,
    required this.rideId,
    required this.offerPrice,
    this.onCancel,
    this.onSuccess,
    this.onRejected,
    this.onOfferLost,
  });

  @override
  State<WaitingPassengerResponseModal> createState() =>
      _WaitingPassengerResponseModalState();

  // Métodos estáticos para controlar el modal desde fuera
  static _WaitingPassengerResponseModalState? _currentInstance;

  static void showSuccess() {
    _currentInstance?.showSuccess();
  }

  static void showRejected() {
    _currentInstance?.showRejected();
  }

  static void showOfferLost() {
    _currentInstance?.showOfferLost();
  }
}

class _WaitingPassengerResponseModalState
    extends State<WaitingPassengerResponseModal>
    with TickerProviderStateMixin {
  late AnimationController _pulseController;
  late AnimationController _rotationController;
  late Animation<double> _pulseAnimation;
  late Animation<double> _rotationAnimation;
  late StreamSubscription? _offerAcceptedSubscription;
  late StreamSubscription? _offerRejectedSubscription;
  late StreamSubscription? _rideCancelledSubscription;

  bool _isWaiting = true;
  String _resultMessage = '';
  IconData _resultIcon = Icons.hourglass_empty;
  Color _resultColor = Colors.blue;

  @override
  void initState() {
    super.initState();

    // Registrar esta instancia como la activa
    WaitingPassengerResponseModal._currentInstance = this;

    // Configurar escucha de WebSocket
    _setupWebSocketListeners();

    // Animación de pulso para el ícono de espera
    _pulseController = AnimationController(
      duration: const Duration(seconds: 1),
      vsync: this,
    );
    _pulseAnimation = Tween<double>(begin: 0.8, end: 1.2).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    // Animación de rotación para loading
    _rotationController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    );
    _rotationAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _rotationController, curve: Curves.linear),
    );

    // Iniciar animaciones
    _pulseController.repeat(reverse: true);
    _rotationController.repeat();
  }

  /// Configura los listeners de WebSocket para escuchar respuestas
  void _setupWebSocketListeners() {
    try {
      final webSocketService = GetIt.instance<WebSocketService>();

      // Escuchar ofertas aceptadas
      _offerAcceptedSubscription = webSocketService.rideOfferAcceptedStream
          .listen((data) {
            print('🎧 Modal escuchó evento aceptado: $data');
            if (!mounted || !_isWaiting) return;

            // Verificar si es para este viaje (múltiples formatos posibles)
            final dataRideId =
                data['viaje_id'] ?? data['ride_id'] ?? data['id'];
            if (dataRideId == widget.rideId) {
              print('✅ Modal: Evento aceptado corresponde a este viaje');
              showSuccess();
            }
          });

      // Escuchar ofertas rechazadas
      _offerRejectedSubscription = webSocketService.rideOfferRejectedStream
          .listen((data) {
            print('🎧 Modal escuchó evento rechazado: $data');
            if (!mounted || !_isWaiting) return;

            // Verificar si es para este viaje (múltiples formatos posibles)
            final dataRideId =
                data['viaje_id'] ?? data['ride_id'] ?? data['id'];
            if (dataRideId == widget.rideId) {
              print('❌ Modal: Evento rechazado corresponde a este viaje');
              showRejected();
            }
          });

      // Escuchar viajes cancelados (esto incluye cuando otro conductor toma el viaje)
      _rideCancelledSubscription = webSocketService.rideCancelledStream.listen((
        data,
      ) {
        print('🎧 Modal escuchó evento cancelado: $data');
        if (!mounted || !_isWaiting) return;

        // Verificar si es para este viaje (múltiples formatos posibles)
        final dataRideId = data['viaje_id'] ?? data['ride_id'] ?? data['id'];
        if (dataRideId == widget.rideId) {
          print('🗑️ Modal: Evento cancelado corresponde a este viaje');
          showOfferLost();
        }
      });
    } catch (e) {
      print('Error configurando WebSocket listeners: $e');
    }
  }

  @override
  void dispose() {
    // Limpiar la instancia actual si esta es la activa
    if (WaitingPassengerResponseModal._currentInstance == this) {
      WaitingPassengerResponseModal._currentInstance = null;
    }

    // Cancelar suscripciones WebSocket
    _offerAcceptedSubscription?.cancel();
    _offerRejectedSubscription?.cancel();
    _rideCancelledSubscription?.cancel();

    _pulseController.dispose();
    _rotationController.dispose();
    super.dispose();
  }

  /// Mostrar resultado exitoso
  void showSuccess() {
    if (!mounted) return;
    setState(() {
      _isWaiting = false;
      _resultMessage = '¡Contraoferta aceptada!';
      _resultIcon = Icons.check_circle;
      _resultColor = Colors.green;
    });
    _pulseController.stop();
    _rotationController.stop();

    // Cerrar después de mostrar éxito
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) {
        // Solo cerrar el modal, NO llamar onSuccess aquí
        // El callback onSuccess se ejecutará desde request_detail_screen.dart
        Navigator.of(context).pop('accepted');
      }
    });
  }

  /// Mostrar resultado de rechazo
  void showRejected() {
    if (!mounted) return;
    setState(() {
      _isWaiting = false;
      _resultMessage = 'Tu oferta fue rechazada';
      _resultIcon = Icons.cancel;
      _resultColor = Colors.red;
    });
    _pulseController.stop();
    _rotationController.stop();
  }

  /// Mostrar que otro conductor fue elegido
  void showOfferLost() {
    if (!mounted) return;
    setState(() {
      _isWaiting = false;
      _resultMessage = 'El viaje ya fue tomado por otro conductor';
      _resultIcon = Icons.info_outline;
      _resultColor = Colors.orange;
    });
    _pulseController.stop();
    _rotationController.stop();
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        // Solo permitir cerrar si no está esperando o si se cancela explícitamente
        if (!_isWaiting) return true;

        // Mostrar confirmación para cancelar
        final result = await showDialog<bool>(
          context: context,
          builder:
              (context) => AlertDialog(
                title: const Text('¿Cancelar oferta?'),
                content: const Text(
                  '¿Estás seguro de que quieres cancelar tu contraoferta?',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: const Text('No'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(true),
                    child: const Text('Sí, cancelar'),
                  ),
                ],
              ),
        );

        if (result == true) {
          widget.onCancel?.call();
          return true;
        }
        return false;
      },
      child: Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 20),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.3),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Ícono principal con animación
              SizedBox(
                height: 80,
                width: 80,
                child:
                    _isWaiting
                        ? Stack(
                          alignment: Alignment.center,
                          children: [
                            // Círculo de fondo rotando
                            AnimatedBuilder(
                              animation: _rotationAnimation,
                              builder: (context, child) {
                                return Transform.rotate(
                                  angle: _rotationAnimation.value * 2 * 3.14159,
                                  child: Container(
                                    width: 80,
                                    height: 80,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Colors.blue.withOpacity(0.3),
                                        width: 3,
                                      ),
                                    ),
                                    child: CustomPaint(
                                      painter: _CircleProgressPainter(),
                                    ),
                                  ),
                                );
                              },
                            ),
                            // Ícono central con pulso
                            AnimatedBuilder(
                              animation: _pulseAnimation,
                              builder: (context, child) {
                                return Transform.scale(
                                  scale: _pulseAnimation.value,
                                  child: Container(
                                    width: 50,
                                    height: 50,
                                    decoration: BoxDecoration(
                                      color: Colors.blue[50],
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      Icons.hourglass_empty,
                                      color: Colors.blue[600],
                                      size: 24,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                        )
                        : Container(
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                            color: _resultColor.withOpacity(0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            _resultIcon,
                            color: _resultColor,
                            size: 40,
                          ),
                        ),
              ),

              const SizedBox(height: 24),

              // Título principal
              Text(
                _isWaiting
                    ? 'Esperando respuesta del pasajero'
                    : _resultMessage,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: _isWaiting ? const Color(0xFF2c3e50) : _resultColor,
                ),
                textAlign: TextAlign.center,
              ),

              const SizedBox(height: 12),

              // Subtítulo con precio
              if (_isWaiting) ...[
                Text(
                  'Tu oferta: S/${widget.offerPrice.toStringAsFixed(2)}',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: Colors.blue[600],
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'El pasajero está revisando tu contraoferta...',
                  style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                  textAlign: TextAlign.center,
                ),
              ],

              const SizedBox(height: 24),

              // Botones
              if (_isWaiting) ...[
                // Solo botón cancelar mientras espera
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () async {
                      final result = await showDialog<bool>(
                        context: context,
                        builder:
                            (context) => AlertDialog(
                              title: const Text('¿Cancelar oferta?'),
                              content: const Text(
                                '¿Estás seguro de que quieres cancelar tu contraoferta?',
                              ),
                              actions: [
                                TextButton(
                                  onPressed:
                                      () => Navigator.of(context).pop(false),
                                  child: const Text('No'),
                                ),
                                TextButton(
                                  onPressed:
                                      () => Navigator.of(context).pop(true),
                                  child: const Text('Sí, cancelar'),
                                ),
                              ],
                            ),
                      );

                      if (result == true) {
                        widget.onCancel?.call();
                        Navigator.of(context).pop('cancelled');
                      }
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.grey[600],
                      side: BorderSide(color: Colors.grey[300]!),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: const Text(
                      'Cancelar oferta',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ] else ...[
                // Botones después del resultado
                if (_resultIcon == Icons.cancel ||
                    _resultIcon == Icons.info_outline) ...[
                  // Botón para volver a solicitudes cuando fue rechazado o perdido
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () {
                        if (_resultIcon == Icons.cancel) {
                          widget.onRejected?.call();
                        } else {
                          widget.onOfferLost?.call();
                        }
                        Navigator.of(context).pop('redirect_to_requests');
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF3498db),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        elevation: 2,
                      ),
                      child: Text(
                        _resultIcon == Icons.cancel
                            ? 'Tomar nuevo viaje'
                            : 'Buscar nuevas solicitudes',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Painter para el círculo de progreso animado
class _CircleProgressPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint =
        Paint()
          ..color = Colors.blue.withOpacity(0.7)
          ..strokeWidth = 3
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round;

    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 2;

    // Dibujar arco de progreso (1/4 de círculo)
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -3.14159 / 2, // Empezar desde arriba
      3.14159 / 2, // 1/4 de círculo
      false,
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
