import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:joya_express/data/services/websocket_service.dart';
import 'package:joya_express/domain/repositories/ride_repository.dart';
import 'package:joya_express/core/network/dio_factory.dart';
import 'package:joya_express/shared/widgets/index.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:awesome_dialog/awesome_dialog.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';
import 'package:modal_bottom_sheet/modal_bottom_sheet.dart';
import 'package:latlong2/latlong.dart';
import 'package:vibration/vibration.dart';
import 'package:get_it/get_it.dart';

class RideTrackingScreen extends StatefulWidget {
  final Map<String, dynamic> rideData;

  const RideTrackingScreen({super.key, required this.rideData});

  @override
  State<RideTrackingScreen> createState() => _RideTrackingScreenState();
}

class _RideTrackingScreenState extends State<RideTrackingScreen> {
  late MapController _mapController;
  late WebSocketService _webSocketService;
  final PanelController _panelController = PanelController();
  Timer? _locationUpdateTimer;
  LatLng? _driverLocation;
  Position? _currentPosition;
  Map<String, dynamic>? _enhancedDriverInfo;
  late String _estado;
  bool _matchesTrip(Map<String, dynamic> data) {
    final eventId = (data['viajeId'] ?? data['viaje_id'] ?? data['ride_id'])
        ?.toString();
    final actualId = widget.rideData['viaje_id']?.toString();
    return eventId != null && eventId == actualId;
  }

  @override
  void initState() {
    super.initState();
    _mapController = MapController();
    _webSocketService = GetIt.instance<WebSocketService>();
    _estado = (widget.rideData['estado'] as String?) ?? 'aceptado';

    _subscribeToTripRoom();
    _setupWebSocketListeners();
    _startSendingLocation();
    _getCurrentLocation();
    _loadEnhancedDriverInfo();

    // Debug: Imprimir los datos que recibimos
    print('🔍 [RideTracking] Datos recibidos: ${widget.rideData}');
    print('🔍 [RideTracking] Conductor info: ${widget.rideData['conductor']}');
    print(
      '🔍 [RideTracking] Estado WebSocket: ${_webSocketService.isConnected}',
    );

    // Ajustar el mapa después de que se construya
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fitMapToBounds(_getOrigenCoords(), _getDestinoCoords());
    });
  }

  @override
  void dispose() {
    _locationUpdateTimer?.cancel();
    super.dispose();
  }

  void _subscribeToTripRoom() {
    final viajeId = widget.rideData['viaje_id']?.toString();
    if (viajeId != null) {
      _webSocketService.socket?.emit('trip:subscribe', {'viajeId': viajeId});
      print('🛰️ [RideTracking] Suscrito a la Room del viaje: $viajeId');
    }
  }

  void _setupWebSocketListeners() {
    print('🔍 [RideTracking] Configurando listeners de WebSocket...');

    // Verificar estado de conexión cada 10 segundos
    Timer.periodic(const Duration(seconds: 10), (timer) {
      if (mounted) {
        print(
          '🔍 [RideTracking] Estado WebSocket: ${_webSocketService.isConnected}',
        );
        if (!_webSocketService.isConnected) {
          print(
            '⚠️ [RideTracking] WebSocket desconectado! Intentando reconectar...',
          );
        } else {
          _subscribeToTripRoom();
        }
      } else {
        timer.cancel();
      }
    });

    // Escuchar la ubicación del conductor
    _webSocketService.driverLocationStream.listen((data) {
      final rideId = data['viajeId'] ?? data['ride_id'];
      if (mounted && rideId == widget.rideData['viaje_id']) {
        setState(() {
          _driverLocation = LatLng(data['lat'], data['lng']);
        });
      }
    });

    // Escuchar cuando el conductor llega
    _webSocketService.driverArrivedStream.listen((data) {
      print('🔍 [Passenger] Evento driver_arrived_pickup recibido: $data');
      final rideId = data['viajeId'] ?? data['viaje_id'] ?? data['ride_id'];
      print(
        '🔍 [Passenger] Comparando rideIds: evento=$rideId, actual=${widget.rideData['viaje_id']}',
      );
      if (mounted && rideId == widget.rideData['viaje_id']) {
        print('✅ [Passenger] Mostrando notificación: Tu conductor ha llegado');
        _vibrateOnDriverArrived();
        NotificationService.showSuccess('¡Tu conductor ha llegado!');
      }
    });

    // Escuchar cuando el viaje es cancelado (ride:cancelled)
    _webSocketService.rideCancelledStream.listen((data) {
      final rideId = data['viaje_id'] ?? data['ride_id'] ?? data['id'];
      if (mounted && rideId == widget.rideData['viaje_id']) {
        print('❌ [Passenger] Viaje cancelado, redirigiendo al home...');
        _locationUpdateTimer?.cancel();
        showDialog(
          context: context,
          barrierDismissible: false,
          builder:
              (dialogContext) => AlertDialog(
                title: const Text('Viaje Cancelado'),
                content: Text(data['mensaje'] ?? 'El viaje ha sido cancelado.'),
                actions: [
                  TextButton(
                    onPressed: () {
                      Navigator.of(dialogContext).pop();
                      Navigator.of(
                        context,
                      ).pushNamedAndRemoveUntil('/home', (route) => false);
                    },
                    child: const Text('OK'),
                  ),
                ],
              ),
        );
      }
    });

    // Escuchar cuando el viaje inicia
    _webSocketService.tripStartedStream.listen((data) {
      print('🔍 [Passenger] Evento trip_started recibido: $data');
      if (mounted && _matchesTrip(data)) {
        print('✅ [Passenger] El viaje ha comenzado');
        NotificationService.showInfo('¡El viaje ha comenzado!');
        setState(() {
          _estado = (data['estado'] as String?) ?? 'en_curso';
        });
      }
    });

    // Escuchar cuando el viaje termina
    _webSocketService.tripCompletedStream.listen((data) {
      print('🔍 [Passenger] Evento trip_completed recibido: $data');
      if (mounted && _matchesTrip(data)) {
        print('✅ [Passenger] Mostrando modal: Viaje completado');
        setState(() {
          _estado = (data['estado'] as String?) ?? 'completado';
        });
        _locationUpdateTimer?.cancel();
        showMaterialModalBottomSheet(
          context: context,
          isDismissible: false, // No se puede cerrar deslizando
          enableDrag: false, // No se puede arrastrar para cerrar
          backgroundColor: Colors.transparent,
          builder: (context) => _buildTripCompletedBottomSheet(data),
        );
      }
    });
  }

  void _startSendingLocation() {
    print(
      '🔍 [RideTracking] Iniciando envío de ubicación para viaje: ${widget.rideData['viaje_id']}',
    );
    _locationUpdateTimer = Timer.periodic(const Duration(seconds: 5), (
      timer,
    ) async {
      try {
        final position = await Geolocator.getCurrentPosition();
        print(
          '📍 [RideTracking] Enviando ubicación del pasajero: ${position.latitude}, ${position.longitude} para viaje: ${widget.rideData['viaje_id']}',
        );
        _webSocketService.sendLocationUpdate(
          viajeId: widget.rideData['viaje_id'],
          lat: position.latitude,
          lng: position.longitude,
        );
        if (mounted) {
          setState(() {
            _currentPosition = position;
          });
        }
      } catch (e) {
        print('Error enviando ubicación del pasajero: $e');
      }
    });
  }

  Future<void> _getCurrentLocation() async {
    try {
      _currentPosition = await Geolocator.getCurrentPosition();
      setState(() {});
    } catch (e) {
      print('Error obteniendo ubicación inicial del pasajero: $e');
    }
  }

  /// Cargar información adicional del conductor desde la base de datos
  Future<void> _loadEnhancedDriverInfo() async {
    try {
      final conductorId =
          widget.rideData['conductor_id'] ??
          widget.rideData['conductor']?['id'];

      if (conductorId == null) {
        print('🔍 [RideTracking] No se encontró conductor_id');
        return;
      }

      print(
        '🔍 [RideTracking] Cargando info adicional del conductor: $conductorId',
      );

      final dio = DioFactory.createDio();
      final response = await dio.get(
        '/api/conductor-auth/profile/$conductorId',
      );

      if (response.statusCode == 200 && response.data['success']) {
        setState(() {
          _enhancedDriverInfo = response.data['data'];
        });
        print('✅ [RideTracking] Info adicional del conductor cargada');
      }
    } catch (e) {
      print('⚠️ [RideTracking] Error cargando info del conductor: $e');
      // No es crítico, continuamos con los datos que tenemos
    }
  }

  // Helper para obtener datos de manera segura
  String _getSafeString(dynamic value, String defaultValue) {
    if (value == null) return defaultValue;
    if (value is String) return value;
    if (value is Map && value.containsKey('direccion')) {
      return value['direccion']?.toString() ?? defaultValue;
    }
    return value.toString();
  }

  double _getSafeDouble(dynamic value, double defaultValue) {
    if (value == null) return defaultValue;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? defaultValue;
    return defaultValue;
  }

  // Obtener información del conductor
  Map<String, dynamic> _getConductorInfo() {
    final conductor = widget.rideData['conductor'];
    if (conductor is Map<String, dynamic>) {
      // Si el vehiculo no viene dentro de conductor, buscarlo en el nivel raíz
      if (conductor['vehiculo'] == null &&
          widget.rideData['vehiculo'] != null) {
        return {
          ...conductor,
          'vehiculo': widget.rideData['vehiculo'],
        };
      }
      return conductor;
    }
    return {
      'nombre': widget.rideData['conductor_nombre'] ?? 'Conductor',
      'telefono': widget.rideData['conductor_telefono'] ?? '',
    };
  }

  // Obtener coordenadas de origen
  LatLng _getOrigenCoords() {
    final origen = widget.rideData['origen'];
    if (origen is Map<String, dynamic>) {
      final lat = _getSafeDouble(origen['lat'], -16.4250);
      final lng = _getSafeDouble(origen['lng'], -71.5229);
      return LatLng(lat, lng);
    }
    // Fallback con coordenadas del log
    final lat = _getSafeDouble(widget.rideData['origen_lat'], -16.4250);
    final lng = _getSafeDouble(widget.rideData['origen_lng'], -71.5229);
    return LatLng(lat, lng);
  }

  // Obtener coordenadas de destino
  LatLng _getDestinoCoords() {
    final destino = widget.rideData['destino'];
    if (destino is Map<String, dynamic>) {
      final lat = _getSafeDouble(destino['lat'], -16.4277);
      final lng = _getSafeDouble(destino['lng'], -71.5206);
      return LatLng(lat, lng);
    }
    // Fallback con coordenadas del log
    final lat = _getSafeDouble(widget.rideData['destino_lat'], -16.4277);
    final lng = _getSafeDouble(widget.rideData['destino_lng'], -71.5206);
    return LatLng(lat, lng);
  }

  @override
  Widget build(BuildContext context) {
    final origenCoords = _getOrigenCoords();
    final destinoCoords = _getDestinoCoords();
    final conductorInfo = _getConductorInfo();

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _showExitConfirmation();
        }
      },
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: SlidingUpPanel(
          controller: _panelController,
          minHeight: 120,
          maxHeight: MediaQuery.of(context).size.height * 0.6,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(24),
            topRight: Radius.circular(24),
          ),
          color: Theme.of(context).colorScheme.surface,
          backdropEnabled: true,
          backdropColor: Colors.black,
          backdropOpacity: 0.3,
          parallaxEnabled: true,
          parallaxOffset: 0.5,
          panelBuilder:
              (scrollController) =>
                  _buildPanelContent(conductorInfo, scrollController),
          body: Stack(
            children: [
              // Mapa de fondo
              _buildMap(origenCoords, destinoCoords),

              // Header transparente
              _buildHeader(),
            ],
          ),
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
              'Tienes un viaje en curso. No puedes salir de esta pantalla hasta que el viaje finalice.',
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

  /// Construye el mapa con las ubicaciones
  Widget _buildMap(LatLng origen, LatLng destino) {
    return Positioned.fill(
      child: FlutterMap(
        mapController: _mapController,
        options: MapOptions(initialCenter: origen, initialZoom: 14.0),
        children: [
          // Capa de tiles
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.joyaexpress.app',
          ),
          PolylineLayer(
            polylines: [
              Polyline(
                points: [origen, destino],
                strokeWidth: 4.0,
                color: Colors.blue,
              ),
            ],
          ),
          // Marcadores
          MarkerLayer(markers: _buildMarkers(origen, destino)),
        ],
      ),
    );
  }

  /// Construye los marcadores del mapa
  List<Marker> _buildMarkers(LatLng origen, LatLng destino) {
    List<Marker> markers = [
      // Marcador de origen (punto de recogida)
      Marker(
        point: origen,
        width: 40,
        height: 40,
        child: Container(
          decoration: BoxDecoration(
            color: Colors.green,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.3),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: const Icon(Icons.person, color: Colors.white, size: 20),
        ),
      ),
      // Marcador de destino
      Marker(
        point: destino,
        width: 40,
        height: 40,
        child: Container(
          decoration: BoxDecoration(
            color: Colors.red,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.3),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: const Icon(Icons.location_on, color: Colors.white, size: 20),
        ),
      ),
    ];

    if (_driverLocation != null) {
      markers.add(
        Marker(
          point: _driverLocation!,
          width: 40,
          height: 40,
          child: const Icon(Icons.two_wheeler, color: Colors.black, size: 30),
        ),
      );
    }

    if (_currentPosition != null) {
      markers.add(
        Marker(
          point: LatLng(
            _currentPosition!.latitude,
            _currentPosition!.longitude,
          ),
          width: 40,
          height: 40,
          child: const Icon(
            Icons.person_pin_circle,
            color: Colors.blue,
            size: 30,
          ),
        ),
      );
    }

    return markers;
  }

  /// Ajusta el mapa para mostrar ambos puntos
  void _fitMapToBounds(LatLng origen, LatLng destino) {
    try {
      final bounds = LatLngBounds.fromPoints([origen, destino]);
      final paddedBounds = LatLngBounds(
        LatLng(
          bounds.south - (bounds.north - bounds.south) * 0.2,
          bounds.west - (bounds.east - bounds.west) * 0.2,
        ),
        LatLng(
          bounds.north + (bounds.north - bounds.south) * 0.2,
          bounds.east + (bounds.east - bounds.west) * 0.2,
        ),
      );

      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: paddedBounds,
          padding: const EdgeInsets.fromLTRB(50, 150, 50, 350),
        ),
      );
    } catch (e) {
      print('Error ajustando mapa: $e');
    }
  }

  /// Construye el header transparente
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
              color: Theme.of(context).shadowColor.withValues(alpha: 0.1),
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
                    backgroundColor: Theme.of(
                      context,
                    ).colorScheme.surface.withValues(alpha: 0.9),
                    shape: const CircleBorder(),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  'Seguimiento del Viaje',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ).animate().fadeIn(duration: 600.ms).slideX(begin: 0.3),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Construye el contenido del panel deslizante
  Widget _buildPanelContent(
    Map<String, dynamic> conductorInfo,
    ScrollController scrollController,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).shadowColor.withValues(alpha: 0.15),
            blurRadius: 20,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: Column(
        children: [
          // Handle del panel
          _buildPanelHandle(),

          // Contenido scrolleable
          Expanded(
            child: SingleChildScrollView(
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(
                children: [
                  // Estado del viaje (siempre visible)
                  _buildRideStatus(),

                  const SizedBox(height: 20),

                  // Información del conductor
                  _buildDriverInfo(conductorInfo),

                  const SizedBox(height: 20),

                  // Información del viaje
                  _buildTripInfo(),

                  const SizedBox(height: 20),

                  // Botón de cancelar viaje
                  _buildCancelButton(),

                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Construye el handle del panel deslizante
  Widget _buildPanelHandle() {
    return Container(
      margin: const EdgeInsets.only(top: 12, bottom: 16),
      width: 40,
      height: 4,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }

  /// Construye la sección de estado del viaje 
  Widget _buildRideStatus() {
    IconData icon;
    MaterialColor color;
    String title;
    String subtitle;

    switch (_estado) {
      case 'conductor_en_recogida':
        icon = Icons.directions_car;
        color = Colors.orange;
        title = '¡Tu conductor llegó!';
        subtitle = 'El conductor te está esperando en el punto de recogida';
        break;
      case 'en_curso':
      case 'viaje_iniciado':
        icon = Icons.navigation;
        color = Colors.blue;
        title = 'Viaje en curso';
        subtitle = 'Vas en camino a tu destino';
        break;
      case 'completado':
        icon = Icons.check_circle;
        color = Colors.green;
        title = '¡Viaje completado!';
        subtitle = 'Has llegado a tu destino';
        break;
      default:
        icon = Icons.check_circle;
        color = Colors.green;
        title = '¡Viaje confirmado!';
        subtitle = 'El conductor está en camino a recogerte';
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color[600], size: 32),
          const SizedBox(height: 8),
          Text(
            title,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: color[700],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(fontSize: 14, color: color[600]),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    ).animate().fadeIn(duration: 600.ms).scale(begin: const Offset(0.9, 0.9));
  }

  /// Construye la información del conductor
  Widget _buildDriverInfo(Map<String, dynamic> conductorInfo) {
    // Usar información mejorada si está disponible, sino usar la original
    final infoToUse = _enhancedDriverInfo ?? conductorInfo;

    // Obtener información del conductor
    final nombreConductor =
        infoToUse['nombre_completo'] ??
        infoToUse['nombre'] ??
        conductorInfo['nombre_completo'] ??
        conductorInfo['nombre'] ??
        'Conductor';
    final telefonoConductor =
        infoToUse['telefono'] ?? conductorInfo['telefono'] ?? '';
    final fotoPerfilConductor =
        infoToUse['foto_perfil'] ?? conductorInfo['foto_perfil'];

    // Información adicional del conductor
    final calificacionConductor =
        infoToUse['calificacion_promedio'] ?? infoToUse['calificacion'];
    final totalViajes = infoToUse['total_viajes'];

    // Obtener información del vehículo (priorizar info mejorada)
    final vehiculo =
        infoToUse['vehiculos']?.first ??
        infoToUse['vehiculo'] ??
        infoToUse['Vehiculo'] ??
        conductorInfo['vehiculo'] ??
        conductorInfo['Vehiculo'] ??
        conductorInfo['vehiculos']?.first; // Si viene como array
    final placa = vehiculo is Map ? vehiculo['placa'] ?? 'N/A' : 'N/A';
    final fotoVehiculo = vehiculo is Map ? vehiculo['foto_lateral'] : null;

    // Verificación de disponibilidad de datos del conductor
    final datosConductorListos =
        nombreConductor != 'Conductor' ||
        telefonoConductor.toString().trim().isNotEmpty ||
        vehiculo != null;
    if (!datosConductorListos) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.3),
          ),
        ),
        child: Row(
          children: [
            const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                'Cargando datos del conductor...',
                style: TextStyle(
                  fontSize: 14,
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: 0.7),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tu conductor',
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(
                context,
              ).colorScheme.onSurface.withValues(alpha: 0.7),
              fontWeight: FontWeight.w500,
            ),
          ).animate(delay: 200.ms).fadeIn(duration: 500.ms).slideX(begin: 0.3),
          const SizedBox(height: 12),

          // Información del conductor
          Row(
            children: [
              // Foto de perfil del conductor
              CircleAvatar(
                radius: 25,
                backgroundColor: Colors.blue[100],
                backgroundImage:
                    fotoPerfilConductor != null &&
                            fotoPerfilConductor.isNotEmpty
                        ? NetworkImage(fotoPerfilConductor)
                        : null,
                child:
                    fotoPerfilConductor == null || fotoPerfilConductor.isEmpty
                        ? Icon(Icons.person, color: Colors.blue[600], size: 24)
                        : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      nombreConductor,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Placa: $placa',
                      style: TextStyle(
                        fontSize: 14,
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: 0.7),
                      ),
                    ),
                    // Mostrar calificación y viajes si están disponibles
                    if (calificacionConductor != null ||
                        totalViajes != null) ...[
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          if (calificacionConductor != null) ...[
                            Icon(
                              Icons.star,
                              color: Colors.amber[600],
                              size: 14,
                            ),
                            const SizedBox(width: 2),
                            Text(
                              calificacionConductor.toStringAsFixed(1),
                              style: TextStyle(
                                fontSize: 12,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurface.withValues(alpha: 0.7),
                              ),
                            ),
                          ],
                          if (calificacionConductor != null &&
                              totalViajes != null)
                            Text(
                              ' • ',
                              style: TextStyle(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurface.withValues(alpha: 0.7),
                              ),
                            ),
                          if (totalViajes != null)
                            Text(
                              '$totalViajes viajes',
                              style: TextStyle(
                                fontSize: 12,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurface.withValues(alpha: 0.7),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              // Recuadro pequeño con teléfono visible (solo durante el viaje activo)
              if (telefonoConductor.isNotEmpty)
                GestureDetector(
                  onTap: () => _callDriver(telefonoConductor),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.green[50],
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.green[300]!, width: 1),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.phone, color: Colors.green[700], size: 16),
                        const SizedBox(width: 6),
                        Text(
                          telefonoConductor,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Colors.green[700],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),

          // Información del vehículo (si existe foto)
          if (fotoVehiculo != null && fotoVehiculo.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 12),
            Row(
              children: [
                Text(
                  'Vehículo:',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[600],
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    height: 60,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.grey[300]!),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.network(
                        fotoVehiculo,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return Container(
                            color: Colors.grey[200],
                            child: Icon(
                              Icons.two_wheeler,
                              color: Colors.grey[600],
                              size: 30,
                            ),
                          );
                        },
                        loadingBuilder: (context, child, loadingProgress) {
                          if (loadingProgress == null) return child;
                          return Container(
                            color: Colors.grey[200],
                            child: Center(
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.grey[400],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// Construye la información del viaje
  Widget _buildTripInfo() {
    final tarifaAcordada = _getSafeDouble(
      widget.rideData['tarifa_acordada'],
      0.0,
    );
    final origenDireccion = _getSafeString(
      widget.rideData['origen']?['direccion'] ??
          widget.rideData['origen_direccion'],
      'Punto de recogida',
    );
    final destinoDireccion = _getSafeString(
      widget.rideData['destino']?['direccion'] ??
          widget.rideData['destino_direccion'],
      'Destino',
    );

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
          // Título de la sección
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
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ],
          ).animate(delay: 300.ms).fadeIn(duration: 500.ms).slideX(begin: 0.3),

          const SizedBox(height: 16),

          // Punto de recogida
          _buildTripDetailRow(
            icon: Icons.location_on,
            title: 'Punto de recogida',
            subtitle: origenDireccion,
            color: Colors.green,
          ).animate(delay: 400.ms).fadeIn(duration: 500.ms).slideX(begin: 0.3),

          const SizedBox(height: 12),

          // Destino
          _buildTripDetailRow(
            icon: Icons.flag,
            title: 'Destino',
            subtitle: destinoDireccion,
            color: Colors.red,
          ).animate(delay: 500.ms).fadeIn(duration: 500.ms).slideX(begin: 0.3),

          const SizedBox(height: 16),

          // Tarifa acordada
          _buildTripDetailRow(
            icon: Icons.attach_money,
            title: 'Tarifa acordada',
            subtitle: 'S/ ${tarifaAcordada.toStringAsFixed(2)}',
            color: Colors.blue,
          ).animate(delay: 600.ms).fadeIn(duration: 500.ms).slideX(begin: 0.3),
        ],
      ),
    ).animate().fadeIn(duration: 600.ms).slideY(begin: 0.3);
  }

  /// Fila de detalle del viaje (igual que en el conductor)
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
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: 0.7),
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Construye los botones de acción (mejorados como el conductor)
  Widget _buildCancelButton() {
    // El pasajero solo puede cancelar antes de que el viaje arranque.
    final bool cancelable =
        _estado == 'aceptado' ||
        _estado == 'conductor_asignado' ||
        _estado == 'en_camino_recogida' ||
        _estado == 'conductor_en_recogida';

    return Column(
      children: [
        // Botón de cancelar viaje (solo si el viaje aún es cancelable)
        if (cancelable)
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: _showCancelDialog,
              style: OutlinedButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error,
                side: BorderSide(
                  color: Theme.of(
                    context,
                  ).colorScheme.error.withValues(alpha: 0.5),
                ),
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.cancel_outlined,
                    size: 20,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Cancelar viaje',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
              ),
            ),
          ).animate(delay: 800.ms).fadeIn(duration: 500.ms).slideY(begin: 0.3),
      ],
    );
  }

  /// Muestra el diálogo de confirmación para cancelar el viaje
  void _showCancelDialog() {
    AwesomeDialog(
      context: context,
      dialogType: DialogType.warning,
      animType: AnimType.scale,
      title: '¿Cancelar viaje?',
      desc:
          '¿Estás seguro de que deseas cancelar este viaje? Esta acción no se puede deshacer.',
      btnCancelText: 'No, continuar',
      btnOkText: 'Sí, cancelar',
      btnCancelOnPress: () {
        // Solo cerrar el diálogo
      },
      btnOkOnPress: () {
        _cancelRide();
      },
      dialogBackgroundColor: Theme.of(context).colorScheme.surface,
      titleTextStyle: TextStyle(
        color: Theme.of(context).colorScheme.onSurface,
        fontSize: 18,
        fontWeight: FontWeight.bold,
      ),
      descTextStyle: TextStyle(
        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.8),
        fontSize: 14,
      ),
      btnCancelColor: Theme.of(context).colorScheme.outline,
      btnOkColor: Theme.of(context).colorScheme.error,
    ).show();
  }

  /// Vibracion del telefono
  Future<void> _vibrateOnDriverArrived() async {
    try {
      final hasVibrator = await Vibration.hasVibrator();
      if (hasVibrator == true) {
        await Vibration.vibrate(
          pattern: [0, 500, 200, 500],
          intensities: [0, 128, 0, 255],
        );
        print('Pasajero notificado con vibración - Conductor llegó');
      }
    } catch (e) {
      print('Error al vibrar: $e');
    }
  }

  /// Llama al conductor
  void _callDriver(String? telefono) {
    if (telefono != null && telefono.isNotEmpty) {
      // Aquí implementarías la lógica para llamar
      NotificationService.showInfo('Llamando a $telefono...');
    }
  }

  /// Cancela el viaje llamando al backend y navegando solo si tiene éxito
  Future<void> _cancelRide() async {
    if (_estado == 'en_curso' ||
        _estado == 'viaje_iniciado' ||
        _estado == 'completado') {
      NotificationService.showError(
        'El viaje ya está en curso o finalizó; no se puede cancelar.',
      );
      return;
    }

    final rideId = widget.rideData['viaje_id']?.toString();
    if (rideId == null || rideId.isEmpty) {
      NotificationService.showError('No se encontró el viaje');
      return;
    }

    // Mostrar loading mientras se procesa
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final rideRepository = GetIt.instance<RideRepository>();
      await rideRepository.cancelRideRequest(rideId);

      if (!mounted) return;

      // Cerrar loading
      Navigator.of(context).pop();

      // Cancelar timer de ubicación
      _locationUpdateTimer?.cancel();

      // Navegación limpia al home
      Navigator.of(context).pushNamedAndRemoveUntil(
        '/home',
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;

      // Cerrar loading
      Navigator.of(context).pop();

      NotificationService.showError('No se pudo cancelar el viaje. Intenta nuevamente');
    }
  }

  /// Construye el bottom sheet de viaje completado (versión mejorada)
  Widget _buildTripCompletedBottomSheet(Map<String, dynamic> data) {
    final precioFinal = data['precio_final']?.toString() ?? '0.00';
    final mensaje = data['message'] ?? 'Tu viaje ha finalizado exitosamente.';

    // Obtener información del conductor para el modal
    final conductorInfo = _getConductorInfo();
    final infoToUse = _enhancedDriverInfo ?? conductorInfo;

    print('🔍 [Modal] Información del conductor:');
    print('   conductorInfo: $conductorInfo');
    print('   _enhancedDriverInfo: $_enhancedDriverInfo');
    print('   infoToUse: $infoToUse');

    final nombreConductor =
        infoToUse['nombre_completo'] ??
        infoToUse['nombre'] ??
        conductorInfo['nombre_completo'] ??
        conductorInfo['nombre'] ??
        'Conductor';
    final fotoPerfilConductor =
        infoToUse['foto_perfil'] ?? conductorInfo['foto_perfil'];
    final vehiculo =
        infoToUse['vehiculos']?.first ??
        infoToUse['vehiculo'] ??
        conductorInfo['vehiculo'] ??
        conductorInfo['Vehiculo'];
    final placa = vehiculo is Map ? vehiculo['placa'] ?? 'N/A' : 'N/A';

    print('🔍 [Modal] Datos extraídos:');
    print('   nombreConductor: $nombreConductor');
    print('   fotoPerfilConductor: $fotoPerfilConductor');
    print(
      '   fotoPerfilConductor isEmpty: ${fotoPerfilConductor?.isEmpty ?? true}',
    );
    print('   fotoPerfilConductor isNull: ${fotoPerfilConductor == null}');
    print('   vehiculo: $vehiculo');
    print('   placa: $placa');

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle del modal
          Container(
            margin: const EdgeInsets.only(top: 12, bottom: 8),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Theme.of(
                context,
              ).colorScheme.onSurface.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          // Header con ícono y título
          Container(
            padding: const EdgeInsets.all(24),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.green.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(
                    Icons.check_circle,
                    color: Colors.green[600],
                    size: 32,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '¡Viaje Completado!',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Tu viaje ha finalizado exitosamente',
                        style: TextStyle(
                          fontSize: 14,
                          color: Theme.of(
                            context,
                          ).colorScheme.onSurface.withValues(alpha: 0.7),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ).animate().fadeIn(duration: 600.ms).slideY(begin: -0.3),
          ),

          // Contenido scrolleable
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    mensaje,
                    style: TextStyle(
                      fontSize: 16,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Información del conductor en el modal
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color:
                          Theme.of(context).colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Theme.of(
                          context,
                        ).colorScheme.outline.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Row(
                      children: [
                        // Foto del conductor
                        CircleAvatar(
                          radius: 24,
                          backgroundColor: Theme.of(
                            context,
                          ).primaryColor.withValues(alpha: 0.1),
                          backgroundImage:
                              fotoPerfilConductor != null &&
                                      fotoPerfilConductor.isNotEmpty
                                  ? NetworkImage(fotoPerfilConductor)
                                  : null,
                          onBackgroundImageError:
                              fotoPerfilConductor != null &&
                                      fotoPerfilConductor.isNotEmpty
                                  ? (exception, stackTrace) {
                                    print(
                                      '❌ [Modal] Error cargando foto del conductor: $exception',
                                    );
                                    print('   URL: $fotoPerfilConductor');
                                  }
                                  : null,
                          child:
                              fotoPerfilConductor == null ||
                                      fotoPerfilConductor.isEmpty
                                  ? Icon(
                                    Icons.person,
                                    color: Theme.of(context).primaryColor,
                                    size: 24,
                                  )
                                  : null,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Conductor: $nombreConductor',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color:
                                      Theme.of(context).colorScheme.onSurface,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Vehículo: $placa',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Theme.of(context).colorScheme.onSurface
                                      .withValues(alpha: 0.7),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.check_circle,
                          color: Colors.green[600],
                          size: 20,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Resumen del viaje
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color:
                          Theme.of(context).colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Theme.of(
                          context,
                        ).colorScheme.outline.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.radio_button_checked,
                              color: Colors.green[600],
                              size: 16,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _getSafeString(
                                  widget.rideData['origen']?['direccion'] ??
                                      widget.rideData['origen_direccion'],
                                  'Punto de recogida',
                                ),
                                style: TextStyle(
                                  fontSize: 12,
                                  color:
                                      Theme.of(context).colorScheme.onSurface,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Icon(
                              Icons.location_on,
                              color: Colors.red[600],
                              size: 16,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _getSafeString(
                                  widget.rideData['destino']?['direccion'] ??
                                      widget.rideData['destino_direccion'],
                                  'Destino',
                                ),
                                style: TextStyle(
                                  fontSize: 12,
                                  color:
                                      Theme.of(context).colorScheme.onSurface,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.green.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Colors.green.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Precio Final:',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                        Text(
                          'S/$precioFinal',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.green[700],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    '¿Cómo fue tu experiencia?',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(5, (index) {
                      return IconButton(
                        onPressed: () {
                          // Aquí implementarías la lógica de calificación
                          print('Calificación: ${index + 1} estrellas');
                        },
                        icon: Icon(
                          Icons.star,
                          color: Colors.amber[600],
                          size: 32,
                        ),
                      );
                    }),
                  ),

                  const SizedBox(height: 24),

                  // Botón de acción
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                          onPressed: () {
                            Navigator.of(context).pop();
                            Navigator.of(context).pushReplacementNamed('/home');
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Theme.of(context).primaryColor,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            elevation: 2,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.home, size: 20),
                              const SizedBox(width: 8),
                              Text(
                                '¡Perfecto! Buscar Nuevo Viaje',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 16,
                                ),
                              ),
                            ],
                          ),
                        )
                        .animate(delay: 800.ms)
                        .fadeIn(duration: 500.ms)
                        .slideY(begin: 0.3),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
