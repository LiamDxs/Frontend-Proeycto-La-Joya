import 'package:flutter/material.dart';
import 'package:joya_express/presentation/modules/profile/Passenger/widgets/app_drawer.dart';
import 'package:provider/provider.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_endpoints.dart';
import '../viewmodels/map_viewmodel.dart';
import '../widgets/map_view_widget.dart';
import '../widgets/location_input_panel.dart';
import 'destination_search_screen.dart';
import 'ride_tracking_screen.dart';
import '../widgets/service_unavailable_dialog.dart';
import 'package:joya_express/shared/widgets/notification_service.dart';

/// Pantalla principal del mapa después del login
class MapMainScreen extends StatefulWidget {
  const MapMainScreen({super.key});

  @override
  State<MapMainScreen> createState() => _MapMainScreenState();
}

class _MapMainScreenState extends State<MapMainScreen> {
  late MapViewModel _mapViewModel;

  @override
  void initState() {
    super.initState();
    _mapViewModel = Provider.of<MapViewModel>(context, listen: false);

    // Inicializar mapa después del primer frame
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _mapViewModel.initializeMap();
      if (!_mapViewModel.isWithinServiceArea && mounted) {
        _showOutOfAreaAlert();
      }
      // Verificar si hay un viaje activo para redirigir
      _checkActiveRide();
    });
  }

  /// Verifica si el pasajero tiene un viaje activo y redirige a la pantalla de seguimiento
  Future<void> _checkActiveRide() async {
    try {
      final apiClient = ApiClient();
      final response = await apiClient.get(ApiEndpoints.getActiveRides);
      final data = response['data'];
      final List<dynamic> rides = data is List ? data : (data?['rides'] ?? []);

      if (rides.isEmpty || !mounted) return;

      // Buscar viajes con conductor asignado (aceptado o en_curso)
      final trackable = rides.firstWhere(
        (r) => r['estado'] == 'aceptado' || r['estado'] == 'en_curso',
        orElse: () => null,
      );

      if (trackable == null || !mounted) return;

      print(
        '🔄 [Pasajero] Viaje activo detectado (${trackable['estado']}), redirigiendo...',
      );
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder:
              (_) => RideTrackingScreen(
                rideData: {
                  'viaje_id': trackable['viaje_id'] ?? trackable['id'],
                  'estado': trackable['estado'],
                  'origen': trackable['origen'],
                  'destino': trackable['destino'],
                  'origen_lat': trackable['origen']?['lat'],
                  'origen_lng': trackable['origen']?['lng'],
                  'origen_direccion': trackable['origen']?['direccion'],
                  'destino_lat': trackable['destino']?['lat'],
                  'destino_lng': trackable['destino']?['lng'],
                  'destino_direccion': trackable['destino']?['direccion'],
                  'tarifa_propuesta':
                      trackable['tarifa_acordada'] ??
                      trackable['precio_sugerido'],
                  'conductor': trackable['conductor'],
                  'conductor_nombre': trackable['conductor']?['nombre'],
                  'conductor_telefono': trackable['conductor']?['telefono'],
                },
              ),
        ),
      );
    } catch (e) {
      print('⚠️ [Pasajero] Error verificando viaje activo: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      // Drawer reutilizado de tu proyecto
      drawer: const AppDrawer(),
      body: Consumer<MapViewModel>(
        builder: (context, mapViewModel, child) {
          return Stack(
            children: [
              // Mapa de fondo (ocupa toda la pantalla)
              const MapViewWidget(),

              // Header transparente con menú
              _buildTransparentHeader(context),

              // Panel inferior con controles
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: LocationInputPanel(
                  onDestinationTap: _handleDestinationTap,
                  onTripOfferTap: _handleTripOfferTap,
                  onSearchMototaxiTap: _handleSearchMototaxiTap,
                ),
              ),

              // Overlay de error
              if (mapViewModel.hasError) _buildErrorOverlay(mapViewModel),
            ],
          );
        },
      ),
    );
  }

  /// Header transparente con menú hamburguesa
  Widget _buildTransparentHeader(BuildContext context) {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              // Botón de menú
              Container(
                decoration: BoxDecoration(
                  color: AppColors.surface.withOpacity(0.9),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black12,
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: IconButton(
                  icon: const Icon(Icons.menu, color: AppColors.textPrimary),
                  onPressed: () => Scaffold.of(context).openDrawer(),
                ),
              ),
              const Spacer(),
              // Aquí podrías agregar más botones si necesitas
            ],
          ),
        ),
      ),
    );
  }

  /// Overlay de error
  Widget _buildErrorOverlay(MapViewModel mapViewModel) {
    return Positioned(
      top: 100,
      left: 20,
      right: 20,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.error,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            const Icon(Icons.error_outline, color: AppColors.white),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                mapViewModel.errorMessage ?? 'Ha ocurrido un error',
                style: AppTextStyles.interBody.copyWith(color: AppColors.white),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close, color: AppColors.white),
              onPressed: () {
                // Reintentar inicialización
                _mapViewModel.initializeMap();
              },
            ),
          ],
        ),
      ),
    );
  }

  /// Manejar toque en campo destino
  void _handleDestinationTap() {
    // Si está fuera del área de servicio, mostrar alerta y no permitir seleccionar destino
    if (!_mapViewModel.isWithinServiceArea) {
      _showOutOfAreaAlert();
      return;
    }
    // Navegar al modal de búsqueda de destino
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const DestinationSearchScreen(),
    );
  }

  /// Manejar toque en botón de tarifa
  void _handleTripOfferTap() {
    // Ya no hace nada aquí, la validación se hace en LocationInputPanel
    NotificationService.showInfo('Establece destino y espera que se calcule la ruta');
  }

  /// Manejar búsqueda de mototaxi (en desarrollo)
  void _handleSearchMototaxiTap() {}

  /// Muestra un alert si el usuario está fuera del área de servicio
  void _showOutOfAreaAlert() {
    final cityName = _mapViewModel.currentCity ?? 'tu ubicación';

    showDialog(
      context: context,
      barrierDismissible: true,
      builder:
          (_) => ServiceUnavailableDialog(
            cityName: cityName,
            onAccept: () => Navigator.of(context).pop(),
          ),
    );
  }
}
