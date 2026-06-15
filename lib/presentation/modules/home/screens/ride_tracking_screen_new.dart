import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:joya_express/shared/widgets/notification_service.dart';

class RideTrackingScreen extends StatefulWidget {
  final Map<String, dynamic> rideData;

  const RideTrackingScreen({super.key, required this.rideData});

  @override
  State<RideTrackingScreen> createState() => _RideTrackingScreenState();
}

class _RideTrackingScreenState extends State<RideTrackingScreen> {
  late MapController _mapController;

  @override
  void initState() {
    super.initState();
    _mapController = MapController();

    // Debug: Imprimir los datos que recibimos
    print('🔍 [RideTracking] Datos recibidos: ${widget.rideData}');

    // Ajustar el mapa después de que se construya
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fitMapToBounds(_getOrigenCoords(), _getDestinoCoords());
    });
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

    return Scaffold(
      body: Stack(
        children: [
          // Mapa de fondo
          _buildMap(origenCoords, destinoCoords),

          // Header transparente
          _buildHeader(),

          // Bottom sheet con información del conductor y estado
          _buildBottomSheet(conductorInfo),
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
          // Marcadores
          MarkerLayer(markers: _buildMarkers(origen, destino)),
        ],
      ),
    );
  }

  /// Construye los marcadores del mapa
  List<Marker> _buildMarkers(LatLng origen, LatLng destino) {
    return [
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
                color: Colors.black.withOpacity(0.3),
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
                color: Colors.black.withOpacity(0.3),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: const Icon(Icons.location_on, color: Colors.white, size: 20),
        ),
      ),
    ];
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
          color: Colors.white.withOpacity(0.95),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.08),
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
                  icon: const Icon(Icons.arrow_back),
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.grey[100],
                    shape: const CircleBorder(),
                  ),
                ),
                const SizedBox(width: 12),
                const Text(
                  'Seguimiento del Viaje',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF2c3e50),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Construye el bottom sheet con información
  Widget _buildBottomSheet(Map<String, dynamic> conductorInfo) {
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
              // Estado del viaje
              _buildRideStatus(),

              const SizedBox(height: 20),

              // Información del conductor
              _buildDriverInfo(conductorInfo),

              const SizedBox(height: 20),

              // Información del viaje
              _buildTripInfo(),

              const SizedBox(height: 16),

              // Botón de cancelar viaje
              _buildCancelButton(),
            ],
          ),
        ),
      ),
    );
  }

  /// Construye la sección de estado del viaje
  Widget _buildRideStatus() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.green[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.green[200]!),
      ),
      child: Column(
        children: [
          Icon(Icons.check_circle, color: Colors.green[600], size: 32),
          const SizedBox(height: 8),
          Text(
            '¡Viaje confirmado!',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Colors.green[700],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'El conductor está en camino a recogerte',
            style: TextStyle(fontSize: 14, color: Colors.green[600]),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  /// Construye la información del conductor
  Widget _buildDriverInfo(Map<String, dynamic> conductorInfo) {
    final vehiculo = conductorInfo['vehiculo'] ?? conductorInfo['Vehiculo'];
    final placa = vehiculo is Map ? vehiculo['placa'] ?? 'N/A' : 'N/A';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tu conductor',
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey[600],
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              CircleAvatar(
                backgroundColor: Colors.blue[100],
                child: Icon(Icons.person, color: Colors.blue[600]),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      conductorInfo['nombre'] ?? 'Conductor',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Placa: $placa',
                      style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => _callDriver(conductorInfo['telefono']),
                icon: Icon(Icons.phone, color: Colors.green[600]),
                style: IconButton.styleFrom(
                  backgroundColor: Colors.green[50],
                  shape: const CircleBorder(),
                ),
              ),
            ],
          ),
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

    return Column(
      children: [
        // Tarifa
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Tarifa acordada:',
              style: TextStyle(fontSize: 14, color: Colors.grey[600]),
            ),
            Text(
              'S/${tarifaAcordada.toStringAsFixed(2)}',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF27ae60),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Ruta
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.blue[50],
            borderRadius: BorderRadius.circular(8),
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
                      origenDireccion,
                      style: const TextStyle(fontSize: 14),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.location_on, color: Colors.red[600], size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      destinoDireccion,
                      style: const TextStyle(fontSize: 14),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Construye el botón de cancelar
  Widget _buildCancelButton() {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton(
        onPressed: _cancelRide,
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.red[600],
          side: BorderSide(color: Colors.red[300]!),
          padding: const EdgeInsets.symmetric(vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        child: const Text(
          'Cancelar viaje',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
        ),
      ),
    );
  }

  /// Llama al conductor
  void _callDriver(String? telefono) {
    if (telefono != null && telefono.isNotEmpty) {
      // Aquí implementarías la lógica para llamar
      NotificationService.showInfo('Llamando a $telefono...');
    }
  }

  /// Cancela el viaje
  void _cancelRide() {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('¿Cancelar viaje?'),
            content: const Text(
              '¿Estás seguro de que quieres cancelar este viaje?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('No'),
              ),
              TextButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  // Aquí implementarías la lógica de cancelación
                  Navigator.of(context).pop();
                },
                child: const Text('Sí, cancelar'),
              ),
            ],
          ),
    );
  }
}
