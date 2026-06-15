import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get_it/get_it.dart';
import 'package:joya_express/data/models/ride_request_model.dart';
import 'package:joya_express/data/services/websocket_service.dart';
import 'package:joya_express/shared/widgets/notification_service.dart';
import 'package:joya_express/domain/repositories/ride_repository.dart';
import 'package:joya_express/domain/usecases/accept_original_price_usecase.dart';
import 'package:joya_express/presentation/modules/auth/Driver/utils/ride_status.dart';
import 'package:joya_express/presentation/modules/auth/Driver/widgets/passenger_info_card.dart';
import 'package:joya_express/presentation/modules/auth/Driver/widgets/waiting_passenger_response_modal.dart';
import 'package:latlong2/latlong.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';
import 'package:modal_bottom_sheet/modal_bottom_sheet.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:joya_express/core/constants/app_text_styles.dart';
import 'package:joya_express/presentation/modules/auth/Driver/screens/driver_home_screen.dart';

/// Pantalla de detalles de solicitud de viaje para conductores
/// Muestra el mapa con rutas, información del viaje y opciones para enviar ofertas
class RequestDetailScreen extends StatefulWidget {
  final dynamic request;

  const RequestDetailScreen({super.key, required this.request});

  @override
  State<RequestDetailScreen> createState() => _RequestDetailScreenState();
}

class _RequestDetailScreenState extends State<RequestDetailScreen> {
  final TextEditingController _priceController = TextEditingController();
  final MapController _mapController = MapController();
  final PanelController _panelController = PanelController();

  Position? _currentPosition;
  bool _isLoadingLocation = true;
  bool _isSendingOffer = false;
  bool _isWaitingForResponse = false;
  double _currentOfferPrice = 0.0;
  Timer? _locationUpdateTimer;
  RideStatus _rideStatus = RideStatus.initial;

  // Estados para la transformación a vista de seguimiento
  bool _isTrackingMode = false;
  bool _isEnRoute = false;

  // WebSocket service para escuchar respuestas de contraoferta
  late WebSocketService _webSocketService;

  // Datos del viaje
  late String _rideId;
  late double _pickupLat;
  late double _pickupLng;
  late double _destinationLat;
  late double _destinationLng;
  late String _pickupAddress;
  late String _destinationAddress;
  late double _suggestedPrice;
  late String _preferredPaymentMethod;
  double? _distanciaAlPasajero;
  int? _tiempoEstimado;

  @override
  void initState() {
    super.initState();
    _extractRequestData();
    _getCurrentLocation();
    _initializePriceController();
    _setupWebSocketService();
  }

  @override
  void dispose() {
    _priceController.dispose();
    _locationUpdateTimer?.cancel();
    super.dispose();
  }

  /// Extrae los datos del request
  void _extractRequestData() {
    print('🔍 DEBUG: Extrayendo datos del request: ${widget.request}');

    if (widget.request is RideRequestModel) {
      final request = widget.request as RideRequestModel;
      _rideId = request.id ?? '';
      _pickupLat = request.origenLat;
      _pickupLng = request.origenLng;
      _destinationLat = request.destinoLat;
      _destinationLng = request.destinoLng;
      _pickupAddress = request.origenDireccion ?? 'Dirección de recogida';
      _destinationAddress = request.destinoDireccion ?? 'Dirección de destino';
      _suggestedPrice = request.precioSugerido ?? 0.0;
      _preferredPaymentMethod = request.metodoPagoPreferido;
      _distanciaAlPasajero = request.distanciaKm;
      _tiempoEstimado = request.tiempoEstimadoMinutos;
    } else {
      // Manejo para datos dinámicos del WebSocket
      _rideId = _getProperty(['id', 'viaje_id']) ?? '';

      _pickupLat =
          _getDoubleProperty(['origen_lat', 'origenLat']) ??
          _getNestedDoubleProperty(['origen'], 'lat') ??
          0.0;
      _pickupLng =
          _getDoubleProperty(['origen_lng', 'origenLng']) ??
          _getNestedDoubleProperty(['origen'], 'lng') ??
          0.0;
      _destinationLat =
          _getDoubleProperty(['destino_lat', 'destinoLat']) ??
          _getNestedDoubleProperty(['destino'], 'lat') ??
          0.0;
      _destinationLng =
          _getDoubleProperty(['destino_lng', 'destinoLng']) ??
          _getNestedDoubleProperty(['destino'], 'lng') ??
          0.0;

      _pickupAddress =
          _getProperty(['origen_direccion', 'origenDireccion']) ??
          _getNestedProperty(['origen'], 'direccion') ??
          'Dirección de recogida';
      _destinationAddress =
          _getProperty(['destino_direccion', 'destinoDireccion']) ??
          _getNestedProperty(['destino'], 'direccion') ??
          'Dirección de destino';

      _suggestedPrice =
          _getDoubleProperty(['precioSugerido', 'precio_sugerido']) ?? 0.0;

      _preferredPaymentMethod =
          _getProperty(['metodo_pago_preferido', 'metodoPagoPreferido']) ??
          'efectivo';

      _distanciaAlPasajero = _getDoubleProperty(['distancia_km']);
      _tiempoEstimado = _getIntProperty(['tiempo_estimado']);

      print('🗺️ DEBUG: Coordenadas extraídas:');
      print('   Pickup: $_pickupLat, $_pickupLng');
      print('   Destination: $_destinationLat, $_destinationLng');
      print('   Pickup Address: $_pickupAddress');
      print('   Destination Address: $_destinationAddress');
    }
  }

  /// Inicia el envío periódico de la ubicación del conductor
  void _startLocationUpdates() {
    print('🔍 [Driver] Iniciando envío de ubicación para viaje: $_rideId');
    _locationUpdateTimer?.cancel(); // Cancela cualquier timer anterior
    _locationUpdateTimer = Timer.periodic(const Duration(seconds: 5), (
      timer,
    ) async {
      try {
        final position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high,
        );
        if (mounted) {
          setState(() {
            _currentPosition = position;
          });
        }

        print(
          '📍 [Driver] Enviando ubicación del conductor: ${position.latitude}, ${position.longitude} para viaje: $_rideId',
        );
        _webSocketService.sendLocationUpdate(
          viajeId: _rideId,
          lat: position.latitude,
          lng: position.longitude,
        );
      } catch (e) {
        print('Error al obtener y enviar ubicación: $e');
      }
    });
  }

  /// Inicializa el controlador de precio con el precio sugerido
  void _initializePriceController() {
    _currentOfferPrice = _suggestedPrice;
    _priceController.text = _suggestedPrice.toStringAsFixed(2);
  }

  void _subscribeToTripRoom() {
    if (_rideId.isNotEmpty) {
      _webSocketService.socket?.emit('trip:subscribe', {'viajeId': _rideId});
      print('🛰️ [RequestDetail] Suscrito a la Room del viaje: $_rideId');
    }
  }

  void _setupWebSocketService() {
    _webSocketService = GetIt.instance<WebSocketService>();
    _subscribeToTripRoom();

    // Escuchar eventos de contraoferta aceptada
    _webSocketService.rideOfferAcceptedStream.listen((data) {
      print('🎉 Contraoferta aceptada: $data');

      final dataRideId = data['viaje_id'] ?? data['ride_id'] ?? data['id'];
      if (mounted && dataRideId == _rideId) {
        setState(() {
          _isWaitingForResponse = false;
          _isSendingOffer = false;
          _isTrackingMode = true;
          _isEnRoute = true;
        });
        _subscribeToTripRoom();
        _startLocationUpdates();

        _showMessage('¡Contraoferta aceptada! Dirígete al punto de encuentro');

        Future.delayed(const Duration(seconds: 3), () {
          if (mounted && _isTrackingMode) {
            NotificationService.showSuccess(
              '¡Oferta aceptada! Dirígete al punto de encuentro',
            );
          }
        });
      }
    });

    // Escuchar eventos de contraoferta rechazada
    _webSocketService.rideOfferRejectedStream.listen((data) {
      print('❌ Contraoferta rechazada: $data');

      final dataRideId = data['viaje_id'] ?? data['ride_id'] ?? data['id'];
      if (mounted && dataRideId == _rideId) {
        setState(() {
          _isWaitingForResponse = false;
          _isSendingOffer = false;
        });

        _showMessage('Oferta rechazada por el pasajero', isError: true);
      }
    });

    // ✅ CAPA 1: Escuchar cuando el viaje es cancelado
    _webSocketService.rideCancelledStream.listen((data) {
      print('❌ [Driver] Viaje cancelado recibido: $data');

      final dataRideId = data['viaje_id'] ?? data['ride_id'] ?? data['id'];
      if (mounted && dataRideId == _rideId) {
        print('⚠️ [Driver] Este viaje ha sido cancelado, mostrando diálogo');
        _handleRideCancellation();
      }
    });

    // Escuchar cuando el pasajero llega al punto de encuentro
    _webSocketService.passengerArrivedStream.listen((data) {
      print('🔍 [Driver] Evento passenger_arrived_pickup recibido: $data');
      final dataRideId =
          data['viaje'] ?? data['viaje_id'] ?? data['ride_id'] ?? data['id'];
      print(
        '🔍 [Driver] Comparando rideIds: evento=$dataRideId, actual=$_rideId',
      );
      if (mounted && dataRideId == _rideId) {
        print('✅ [Driver] Mostrando notificación: El pasajero ha llegado');
        _showMessage('El pasajero ha llegado al punto de encuentro');
      }
    });
  }

  /// Obtiene la ubicación actual del conductor
  Future<void> _getCurrentLocation() async {
    try {
      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      setState(() {
        _currentPosition = position;
        _isLoadingLocation = false;
      });
      _centerMapOnRoute();
    } catch (e) {
      setState(() {
        _isLoadingLocation = false;
      });
    }
  }

  /// Centra el mapa para mostrar toda la ruta
  void _centerMapOnRoute() {
    if (_currentPosition == null) return;

    List<LatLng> points = [
      LatLng(_currentPosition!.latitude, _currentPosition!.longitude),
      LatLng(_pickupLat, _pickupLng),
      LatLng(_destinationLat, _destinationLng),
    ];

    double minLat = points
        .map((p) => p.latitude)
        .reduce((a, b) => a < b ? a : b);
    double maxLat = points
        .map((p) => p.latitude)
        .reduce((a, b) => a > b ? a : b);
    double minLng = points
        .map((p) => p.longitude)
        .reduce((a, b) => a < b ? a : b);
    double maxLng = points
        .map((p) => p.longitude)
        .reduce((a, b) => a > b ? a : b);

    double latPadding = (maxLat - minLat) * 0.2;
    double lngPadding = (maxLng - minLng) * 0.2;

    LatLngBounds bounds = LatLngBounds(
      LatLng(minLat - latPadding, minLng - lngPadding),
      LatLng(maxLat + latPadding, maxLng + lngPadding),
    );

    _mapController.fitCamera(
      CameraFit.bounds(
        bounds: bounds,
        padding: const EdgeInsets.fromLTRB(50, 150, 50, 350),
      ),
    );
  }

  /// Calcula la distancia entre conductor y punto de recogida
  double _calculateDistanceToPickup() {
    return _distanciaAlPasajero ?? 0.0;
  }

  /// Calcula el tiempo estimado de llegada al punto de recogida
  int _calculateEstimatedTimeToPickup() {
    return _tiempoEstimado ?? 0;
  }

  /// Ajusta el precio de la oferta
  void _adjustPrice(double amount) {
    final newPrice = (_currentOfferPrice + amount).clamp(0.0, 999.99);
    setState(() {
      _currentOfferPrice = newPrice;
      _priceController.text = newPrice.toStringAsFixed(2);
    });
  }

  /// Envía la oferta al backend
  Future<void> _sendOffer() async {
    if (_rideId.isEmpty) {
      _showMessage('Error: ID de viaje no válido', isError: true);
      return;
    }

    setState(() {
      _isSendingOffer = true;
    });

    try {
      final repository = GetIt.instance<RideRepository>();
      await repository.makeDriverOffer(
        rideId: _rideId,
        tarifaPropuesta: _currentOfferPrice,
        mensaje: 'Oferta del conductor',
      );

      if (mounted) {
        setState(() {
          _isSendingOffer = false;
        });

        _showMessage('¡Oferta enviada exitosamente!');
        _showWaitingModal();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSendingOffer = false;
        });

        // ✅ CAPA 2: Detectar si el error es por viaje cancelado
        if (_isRideCancelledError(e)) {
          _handleRideNotAvailableError(e.toString());
        } else {
          _showMessage('No se pudo enviar la oferta. Intenta nuevamente', isError: true);
        }
      }
    }
  }

  /// Envía contraoferta con el precio actual o acepta precio original
  Future<void> _sendCounterOffer() async {
    try {
      if (_currentOfferPrice == _suggestedPrice) {
        await _acceptOriginalPrice();
      } else {
        await _sendOffer();
      }
    } catch (e) {
      _showMessage('No se pudo enviar la oferta. Intenta nuevamente', isError: true);
    }
  }

  /// Acepta el precio original sugerido por el pasajero
  Future<void> _acceptOriginalPrice() async {
    if (_rideId.isEmpty) {
      _showMessage('Error: ID de viaje no válido', isError: true);
      return;
    }

    setState(() {
      _isSendingOffer = true;
    });

    try {
      final acceptUseCase = GetIt.instance<AcceptOriginalPriceUseCase>();
      await acceptUseCase.call(rideId: _rideId);
      _showMessage('¡Precio original aceptado exitosamente!');

      await Future.delayed(const Duration(milliseconds: 500));

      if (mounted) {
        setState(() {
          _isTrackingMode = true;
          _isEnRoute = true;
        });
        _startLocationUpdates();

        NotificationService.showSuccess(
          '¡Viaje confirmado! Dirígete al punto de encuentro',
        );
      }
    } catch (e) {
      // ✅ CAPA 2: Detectar si el error es por viaje cancelado
      if (_isRideCancelledError(e)) {
        _handleRideNotAvailableError(e.toString());
      } else {
        _showMessage('No se pudo aceptar el precio. Intenta nuevamente', isError: true);
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSendingOffer = false;
        });
      }
    }
  }

  /// Notifica al backend que el conductor se dirige al punto de encuentro
  void _notifyGoingToPickup() {
    setState(() {
      _isEnRoute = true;
    });
    _startLocationUpdates();
    _showMessage('Notificando al pasajero...');
  }

  /// Notifica al backend que el conductor ha llegado al punto de encuentro
  Future<void> _notifyDriverArrived() async {
    try {
      final repository = GetIt.instance<RideRepository>();
      await repository.notifyDriverArrived(_rideId);
      setState(() {
        _rideStatus = RideStatus.driverArrived;
      });
      _showMessage('Has notificado tu llegada.');
    } catch (e) {
      _showMessage('Error al notificar llegada: $e', isError: true);
    }
  }

  /// Inicia el viaje hacia el destino final
  Future<void> _startTripToDestination() async {
    try {
      final repository = GetIt.instance<RideRepository>();
      await repository.startTrip(_rideId);
      setState(() {
        _rideStatus = RideStatus.inProgress;
      });
      _showMessage('¡Viaje iniciado! Hacia el destino.');
    } catch (e) {
      _showMessage('Error al iniciar el viaje: $e', isError: true);
    }
  }

  /// Finaliza el viaje
  Future<void> _completeTrip() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Finalizar Viaje'),
            content: const Text(
              '¿Estás seguro de que quieres finalizar el viaje?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('No'),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Sí, finalizar'),
              ),
            ],
          ),
    );

    if (confirmed == true) {
      try {
        final repository = GetIt.instance<RideRepository>();
        final data = await repository.completeTrip(_rideId);
        _locationUpdateTimer?.cancel();
        setState(() {
          _rideStatus = RideStatus.completed;
        });
        showMaterialModalBottomSheet(
          context: context,
          isDismissible: false,
          enableDrag: false,
          backgroundColor: Colors.transparent,
          builder: (_) => _buildTripCompletedBottomSheet(data),
        );
      } catch (e) {
        _showMessage('Error al finalizar el viaje: $e', isError: true);
      }
    }
  }

  /// Muestra un mensaje al usuario
  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;
    if (isError) {
      NotificationService.showError(message);
    } else {
      NotificationService.showSuccess(message);
    }
  }

  /// ✅ CAPA 1: Maneja la cancelación del viaje cuando llega el evento WebSocket
  void _handleRideCancellation() {
    if (!mounted) return;

    // Detener envío de ubicación
    _locationUpdateTimer?.cancel();
    _locationUpdateTimer = null;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder:
          (dialogContext) => AlertDialog(
            title: const Text('Viaje Cancelado'),
            content: const Text('El pasajero ha cancelado el viaje.'),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.of(dialogContext).pop(); // Cerrar el diálogo
                  // Navegar al home limpiando toda la pila
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(builder: (_) => const DriverHomeScreen()),
                    (route) => false,
                  );
                },
                child: const Text('OK'),
              ),
            ],
          ),
    );
  }

  /// ✅ CAPA 2: Maneja el error cuando el viaje ya no está disponible
  void _handleRideNotAvailableError(String errorMessage) {
    if (!mounted) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder:
          (dialogContext) => AlertDialog(
            title: const Text('Viaje Cancelado'),
            content: const Text(
              'Este viaje ya no está disponible. El pasajero canceló su solicitud.',
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.of(dialogContext).pop();
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(builder: (_) => const DriverHomeScreen()),
                    (route) => false,
                  );
                },
                child: const Text('OK'),
              ),
            ],
          ),
    );
  }

  /// Verifica si un error indica que el viaje fue cancelado o no está disponible
  bool _isRideCancelledError(dynamic error) {
    final errorString = error.toString().toLowerCase();
    return errorString.contains('cancelado') ||
        errorString.contains('no disponible') ||
        errorString.contains('no existe') ||
        errorString.contains('estado cancelado') ||
        errorString.contains('status: 500') ||
        errorString.contains('status: 404') ||
        errorString.contains('status: 410');
  }

  /// Obtiene propiedades de forma segura
  dynamic _getProperty(List<String> keys) {
    if (widget.request == null) return null;
    for (String key in keys) {
      try {
        if (widget.request is Map<String, dynamic> &&
            widget.request.containsKey(key)) {
          final value = widget.request[key];
          if (value != null && value.toString().trim().isNotEmpty) {
            return value;
          }
        }
      } catch (e) {
        continue;
      }
    }
    return null;
  }

  /// Obtiene una propiedad de tipo double de forma segura
  double? _getDoubleProperty(List<String> keys) {
    for (var key in keys) {
      final value = _getProperty([key]);
      if (value != null) {
        return double.tryParse(value.toString());
      }
    }
    return null;
  }

  int? _getIntProperty(List<String> keys) {
    for (var key in keys) {
      final value = _getProperty([key]);
      if (value != null) {
        return int.tryParse(value.toString());
      }
    }
    return null;
  }

  /// Obtiene una propiedad anidada de forma segura
  dynamic _getNestedProperty(List<String> parentKeys, String childKey) {
    if (widget.request == null) return null;

    for (String parentKey in parentKeys) {
      try {
        if (widget.request is Map<String, dynamic> &&
            widget.request.containsKey(parentKey)) {
          final parentValue = widget.request[parentKey];
          if (parentValue is Map<String, dynamic> &&
              parentValue.containsKey(childKey)) {
            final value = parentValue[childKey];
            if (value != null && value.toString().trim().isNotEmpty) {
              return value;
            }
          }
        }
      } catch (e) {
        continue;
      }
    }
    return null;
  }

  /// Obtiene doubles anidados de forma segura (ej: origen.lat)
  double? _getNestedDoubleProperty(List<String> parentKeys, String childKey) {
    final value = _getNestedProperty(parentKeys, childKey);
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

  /// Muestra el modal de espera de respuesta del pasajero
  void _showWaitingModal() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder:
          (context) => WaitingPassengerResponseModal(
            rideId: _rideId,
            offerPrice: _currentOfferPrice,
            onCancel: () {
              Navigator.of(context).pop();
              setState(() {
                _isWaitingForResponse = false;
              });
            },
            onSuccess: () {
              Navigator.of(context).pop();
              setState(() {
                _isWaitingForResponse = false;
                _isTrackingMode = true;
                _isEnRoute = true;
              });
              _startLocationUpdates();

              NotificationService.showSuccess(
                '¡Oferta aceptada! Dirígete al punto de encuentro',
              );
            },
            onRejected: () {
              Navigator.of(context).pop();
              setState(() {
                _isWaitingForResponse = false;
              });

              NotificationService.showWarning('Oferta rechazada por el pasajero');
            },
            onOfferLost: () {
              Navigator.of(context).pop();
              setState(() {
                _isWaitingForResponse = false;
              });

              NotificationService.showError('Otro conductor tomó este viaje');
            },
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isTrackingMode,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _isTrackingMode) {
          _showExitConfirmation();
        }
      },
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: SlidingUpPanel(
          controller: _panelController,
          minHeight: 120,
          maxHeight: MediaQuery.of(context).size.height * 0.7,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          color: Theme.of(context).colorScheme.surface,
          boxShadow: [
            BoxShadow(
              color: Theme.of(
                context,
              ).colorScheme.shadow.withValues(alpha: 0.2),
              blurRadius: 20,
              offset: const Offset(0, -5),
            ),
          ],
          body: Stack(
            children: [_buildMap(), _buildHeader(), _buildMapLegend()],
          ),
          panelBuilder:
              (scrollController) => _buildSlidingPanel(scrollController),
        ),
      ),
    );
  }

  /// Diálogo de confirmación para salir del viaje activo
  void _showExitConfirmation() {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Viaje en curso'),
            content: const Text(
              'Tienes un viaje activo. No puedes salir de esta pantalla hasta que el viaje finalice.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Entendido'),
              ),
            ],
          ),
    );
  }

  /// Construye el panel deslizante con la información del viaje
  Widget _buildSlidingPanel(ScrollController scrollController) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          // Handle del panel
          _buildPanelHandle(),

          // Contenido del panel
          Expanded(
            child: SingleChildScrollView(
              controller: scrollController,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Información del pasajero
                  _buildPassengerSection(),

                  const SizedBox(height: 20),

                  // Información del viaje
                  _buildTripSection(),

                  const SizedBox(height: 20),

                  // Sección de acciones (ofertas/tracking)
                  _isTrackingMode
                      ? _buildTrackingSection()
                      : _buildCounterOfferSection(),

                  const SizedBox(height: 16),

                  // Botón de cerrar
                  if (_rideStatus != RideStatus.completed) _buildCloseButton(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Handle visual del panel
  Widget _buildPanelHandle() {
    return Container(
      margin: const EdgeInsets.only(top: 12, bottom: 8),
      width: 40,
      height: 4,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(2),
      ),
    ).animate().fadeIn(duration: 300.ms);
  }

  /// Sección de información del pasajero
  Widget _buildPassengerSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.2),
        ),
      ),
      child: PassengerInfoCard(request: widget.request, showFullInfo: true),
    ).animate().slideY(begin: 0.3, duration: 400.ms).fadeIn();
  }

  /// Sección de información del viaje
  Widget _buildTripSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.route,
                color: Theme.of(context).primaryColor,
                size: 24,
              ),
              const SizedBox(width: 8),
              Text(
                'Detalles del Viaje',
                style: AppTextStyles.poppinsHeading3.copyWith(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildTripDetailRow(
            icon: Icons.location_on,
            title: 'Punto de recogida',
            subtitle: _pickupAddress,
            color: Colors.green,
          ),
          const SizedBox(height: 12),
          _buildTripDetailRow(
            icon: Icons.flag,
            title: 'Destino',
            subtitle: _destinationAddress,
            color: Colors.red,
          ),
          if (_distanciaAlPasajero != null) ...[
            const SizedBox(height: 12),
            _buildTripDetailRow(
              icon: Icons.straighten,
              title: 'Distancia',
              subtitle: '${_distanciaAlPasajero!.toStringAsFixed(1)} km',
              color: Colors.blue,
            ),
          ],
          if (_tiempoEstimado != null) ...[
            const SizedBox(height: 12),
            _buildTripDetailRow(
              icon: Icons.access_time,
              title: 'Tiempo estimado',
              subtitle: '$_tiempoEstimado min',
              color: Colors.orange,
            ),
          ],
        ],
      ),
    ).animate().slideY(begin: 0.3, duration: 500.ms).fadeIn();
  }

  /// Fila de detalle del viaje
  Widget _buildTripDetailRow({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: AppTextStyles.interBodySmall.copyWith(
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: 0.7),
                  fontWeight: FontWeight.w500,
                ),
              ),
              Text(
                subtitle,
                style: AppTextStyles.interBody.copyWith(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Botón de cerrar
  Widget _buildCloseButton() {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton(
        onPressed: () => Navigator.pop(context),
        style: OutlinedButton.styleFrom(
          foregroundColor: Theme.of(context).colorScheme.onSurface,
          side: BorderSide(color: Theme.of(context).colorScheme.outline),
          padding: const EdgeInsets.symmetric(vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Text(
          _isTrackingMode ? 'Cerrar seguimiento' : 'Cerrar solicitud',
          style: AppTextStyles.poppinsButton.copyWith(
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ),
    ).animate().slideY(begin: 0.2, duration: 600.ms).fadeIn();
  }

  Widget _buildMap() {
    return Positioned.fill(
      child:
          _isLoadingLocation
              ? Container(
                color: Colors.grey[200],
                child: const Center(child: CircularProgressIndicator()),
              )
              : FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter:
                      _currentPosition != null
                          ? LatLng(
                            _currentPosition!.latitude,
                            _currentPosition!.longitude,
                          )
                          : LatLng(_pickupLat, _pickupLng),
                  initialZoom: 14.0,
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.all,
                  ),
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.joyaexpress.app',
                  ),
                  MarkerLayer(markers: _buildMarkers()),
                ],
              ),
    );
  }

  List<Marker> _buildMarkers() {
    List<Marker> markers = [];

    if (_currentPosition != null) {
      markers.add(
        Marker(
          point: LatLng(
            _currentPosition!.latitude,
            _currentPosition!.longitude,
          ),
          width: 40,
          height: 40,
          child: Container(
            decoration: BoxDecoration(
              color: Colors.blue,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.3),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: const Icon(
              Icons.directions_car,
              color: Colors.white,
              size: 20,
            ),
          ),
        ),
      );
    }

    if (_rideStatus != RideStatus.inProgress) {
      markers.add(
        Marker(
          point: LatLng(_pickupLat, _pickupLng),
          width: 40,
          height: 40,
          child: Container(
            decoration: BoxDecoration(
              color: Colors.green,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.3),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: const Icon(Icons.person, color: Colors.white, size: 20),
          ),
        ),
      );
    }

    markers.add(
      Marker(
        point: LatLng(_destinationLat, _destinationLng),
        width: 40,
        height: 40,
        child: Container(
          decoration: BoxDecoration(
            color: Colors.red,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.3),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: const Icon(Icons.location_on, color: Colors.white, size: 20),
        ),
      ),
    );

    return markers;
  }

  Widget _buildHeader() {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.95),
          boxShadow: [
            BoxShadow(
              color: Theme.of(
                context,
              ).colorScheme.shadow.withValues(alpha: 0.1),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: Icon(
                    Icons.arrow_back,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                  style: IconButton.styleFrom(
                    backgroundColor:
                        Theme.of(context).colorScheme.surfaceContainerHighest,
                    shape: const CircleBorder(),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  _isTrackingMode
                      ? 'Seguimiento de Viaje'
                      : 'Solicitud de Viaje',
                  style: AppTextStyles.poppinsHeading2.copyWith(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMapLegend() {
    final distanceToPickup = _calculateDistanceToPickup();
    final estimatedTime = _calculateEstimatedTimeToPickup();

    return Positioned(
      top: 100,
      right: 16,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.95),
          borderRadius: BorderRadius.circular(8),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildLegendItem(Colors.blue, 'Tu ubicación'),
            const SizedBox(height: 4),
            _buildLegendItem(Colors.green, 'Punto recogida'),
            const SizedBox(height: 4),
            _buildLegendItem(Colors.red, 'Punto destino'),
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 8),
            Text(
              'Distancia al pasajero:',
              style: TextStyle(
                fontSize: 10,
                color: Colors.grey[600],
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${distanceToPickup.toStringAsFixed(1)} km',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Color(0xFF495057),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Tiempo estimado:',
              style: TextStyle(
                fontSize: 10,
                color: Colors.grey[600],
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '$estimatedTime min',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Color(0xFF495057),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLegendItem(Color color, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          text,
          style: const TextStyle(fontSize: 11, color: Color(0xFF495057)),
        ),
      ],
    );
  }

  Widget _buildBottomSheet() {
    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black12,
              blurRadius: 12,
              offset: Offset(0, -4),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              PassengerInfoCard(request: widget.request, showFullInfo: true),
              const SizedBox(height: 20),
              _isTrackingMode
                  ? _buildTrackingSection()
                  : _buildCounterOfferSection(),
              const SizedBox(height: 16),
              if (_rideStatus != RideStatus.completed)
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      foregroundColor:
                          _isTrackingMode ? Colors.blue[600] : Colors.grey[600],
                      side: BorderSide(
                        color:
                            _isTrackingMode
                                ? Colors.blue[300]!
                                : Colors.grey[300]!,
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(
                      _isTrackingMode ? 'Volver al Dashboard' : 'Cerrar',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCounterOfferSection() {
    final canDecrease = _currentOfferPrice > _suggestedPrice - 2.0;
    final canIncrease = _currentOfferPrice < _suggestedPrice + 15.0;
    final isDisabled = _isSendingOffer || _isWaitingForResponse;

    return Column(
      children: [
        Text(
          _isWaitingForResponse
              ? 'Esperando respuesta del pasajero...'
              : 'Ofrecer tarifa',
          style: TextStyle(
            fontSize: 12,
            color:
                _isWaitingForResponse
                    ? const Color(0xFF3498db)
                    : const Color(0xFF7f8c8d),
          ),
        ),
        const SizedBox(height: 12),
        if (_isWaitingForResponse) ...[
          const CircularProgressIndicator(
            strokeWidth: 2,
            valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF3498db)),
          ),
          const SizedBox(height: 12),
        ],
        Row(
          children: [
            Expanded(
              child: ElevatedButton(
                onPressed:
                    (isDisabled || !canDecrease)
                        ? null
                        : () => _adjustPrice(-0.5),
                style: ElevatedButton.styleFrom(
                  backgroundColor:
                      canDecrease && !isDisabled
                          ? const Color(0xFFe74c3c)
                          : Colors.grey[300],
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  elevation: canDecrease && !isDisabled ? 2 : 0,
                ),
                child: const Text(
                  '-S/0.50',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 2,
              child: ElevatedButton(
                onPressed: isDisabled ? null : _sendCounterOffer,
                style: ElevatedButton.styleFrom(
                  backgroundColor:
                      !isDisabled ? const Color(0xFF27ae60) : Colors.grey[400],
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  elevation: !isDisabled ? 2 : 0,
                ),
                child:
                    _isSendingOffer
                        ? Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: const [
                            SizedBox(
                              height: 16,
                              width: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Colors.white,
                                ),
                              ),
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Enviando...',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        )
                        : _isWaitingForResponse
                        ? const Text(
                          'Esperando...',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                          textAlign: TextAlign.center,
                        )
                        : Text(
                          _currentOfferPrice == _suggestedPrice
                              ? 'Aceptar por S/${_currentOfferPrice.toStringAsFixed(2)}'
                              : 'Ofertar S/${_currentOfferPrice.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                          textAlign: TextAlign.center,
                        ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ElevatedButton(
                onPressed:
                    (isDisabled || !canIncrease)
                        ? null
                        : () => _adjustPrice(0.5),
                style: ElevatedButton.styleFrom(
                  backgroundColor:
                      canIncrease && !isDisabled
                          ? const Color(0xFF27ae60)
                          : Colors.grey[300],
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  elevation: canIncrease && !isDisabled ? 2 : 0,
                ),
                child: const Text(
                  '+S/0.50',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildTrackingSection() {
    return Column(
      children: [
        _buildTripStatusCard(),
        const SizedBox(height: 20),
        _buildActionButtons(),
      ],
    );
  }

  Widget _buildTripStatusCard() {
    String title;
    String subtitle;
    IconData icon;
    Color color;

    switch (_rideStatus) {
      case RideStatus.initial:
        title = 'Viaje Confirmado';
        subtitle =
            _isEnRoute
                ? 'En camino al punto de encuentro'
                : 'Presiona "Dirigirse" para notificar al pasajero';
        icon = Icons.navigation;
        color = Colors.blue;
        break;
      case RideStatus.driverArrived:
        title = '¡Has llegado!';
        subtitle = 'Esperando al pasajero para iniciar el viaje.';
        icon = Icons.location_on;
        color = Colors.orange;
        break;
      case RideStatus.inProgress:
        title = 'Viaje en Curso';
        subtitle = 'Dirigiéndose al destino final.';
        icon = Icons.directions_car;
        color = Colors.green;
        break;
      case RideStatus.completed:
        title = 'Viaje Completado';
        subtitle = 'Gracias por tu servicio.';
        icon = Icons.check_circle;
        color = Colors.grey;
        break;
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.5)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 32),
          const SizedBox(height: 8),
          Text(
            title,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: color,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(fontSize: 14, color: color.withOpacity(0.8)),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildTripCompletedBottomSheet(Map<String, dynamic> data) {
    final precioFinal = data['precio_final']?.toString() ?? '0.00';

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const Text(
              '¡Viaje Completado!',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Precio Final:'),
                Text(
                  'S/$precioFinal',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Método de Pago:'),
                Text(_preferredPaymentMethod),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(5, (index) {
                return IconButton(
                  onPressed: () {},
                  icon: Icon(Icons.star, color: Colors.amber[600]),
                );
              }),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  Navigator.of(context).pushReplacementNamed('/driver-home');
                },
                child: const Text('Volver al Inicio'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButtons() {
    switch (_rideStatus) {
      case RideStatus.initial:
        return Column(
          children: [
            if (!_isEnRoute)
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _notifyGoingToPickup,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: const Text('Dirigirse al Punto de Encuentro'),
                ),
              ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _notifyDriverArrived,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 2,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: const [
                    Icon(Icons.location_on, size: 20),
                    SizedBox(width: 8),
                    Text(
                      'Ya Llegué al Punto de Encuentro',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ).animate(delay: 700.ms).fadeIn(duration: 500.ms).slideY(begin: 0.3),
            ),
          ],
        );
      case RideStatus.driverArrived:
        return SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _startTripToDestination,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            child: const Text('Iniciar Viaje a Destino'),
          ),
        );
      case RideStatus.inProgress:
        return SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _completeTrip,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            child: const Text('Finalizar Viaje'),
          ),
        );
      case RideStatus.completed:
        return const SizedBox.shrink();
    }
  }
}
