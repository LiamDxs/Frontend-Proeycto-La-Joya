import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../viewmodels/map_viewmodel.dart';
import '../../../../presentation/providers/ride_provider_legacy.dart';
import '../../../../presentation/providers/payment_method_provider.dart';
import '../screens/driver_search_screen.dart';
import 'package:joya_express/shared/widgets/notification_service.dart';

/// Panel inferior con campos de origen y destino
/// Este widget maneja la interfaz para seleccionar ubicaciones y crear solicitudes de viaje
class LocationInputPanel extends StatefulWidget {
  // Callbacks para manejar interacciones del usuario
  final VoidCallback? onDestinationTap; // Se llama al tocar el campo de destino
  final VoidCallback? onTripOfferTap; // Se llama al tocar el botón de tarifa
  final VoidCallback?
  onSearchMototaxiTap; // Se llama al tocar el botón de búsqueda

  const LocationInputPanel({
    super.key,
    this.onDestinationTap,
    this.onTripOfferTap,
    this.onSearchMototaxiTap,
  });

  @override
  State<LocationInputPanel> createState() => _LocationInputPanelState();
}

class _LocationInputPanelState extends State<LocationInputPanel> {
  String _selectedPaymentMethod = 'efectivo'; // Método de pago por defecto
  double _userPrice = 0.0; // Precio configurado por el usuario
  double _suggestedPrice = 0.0; // Precio sugerido por la app

  @override
  Widget build(BuildContext context) {
    // Usamos Consumer2 para escuchar cambios en MapViewModel y RideProviderLegacy
    return Consumer3<MapViewModel, RideProviderLegacy, PaymentMethodProvider>(
      builder: (context, mapViewModel, rideProvider, paymentProvider, child) {
        _selectedPaymentMethod = paymentProvider.method;
        // Actualizar precios cuando hay ruta
        if (mapViewModel.hasRoute) {
          final newSuggestedPrice = _calculateSuggestedPrice(
            mapViewModel.routeDistance,
          );

          // ✅ Solo actualizar si el precio sugerido cambió (nueva ruta)
          if (_suggestedPrice != newSuggestedPrice) {
            _suggestedPrice = newSuggestedPrice;
            // ✅ Resetear precio del usuario al nuevo precio sugerido cuando cambia la ruta
            _userPrice = _suggestedPrice;
          }
        }

        return Container(
          width: double.infinity,
          decoration: const BoxDecoration(
            color: Color(0xFF2D2D2D), // Fondo oscuro del panel
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(20),
              topRight: Radius.circular(20),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Campo compacto de recogida + botón método de pago
                  _buildPickupFieldWithPayment(mapViewModel),

                  const SizedBox(height: 12),

                  // Campo para mostrar/seleccionar destino
                  _buildDestinationField(mapViewModel),

                  const SizedBox(height: 16),

                  // Controles inline de precio (reemplaza el modal)
                  if (mapViewModel.hasRoute)
                    _buildInlinePriceControls(mapViewModel),

                  if (mapViewModel.hasRoute) const SizedBox(height: 12),

                  // Botón principal para buscar mototaxi
                  _buildSearchButton(context, mapViewModel, rideProvider),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// Construye el campo de punto de recogida compacto + botón método de pago
  Widget _buildPickupFieldWithPayment(MapViewModel mapViewModel) {
    return Row(
      children: [
        // Campo de recogida (75% del ancho)
        Expanded(
          flex: 3,
          child: Container(
            padding: const EdgeInsets.all(12), // Padding reducido
            decoration: BoxDecoration(
              color: const Color(0xFF2D2D2D),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                // Pin blanco indicador de origen
                Container(
                  width: 10,
                  height: 10,
                  decoration: const BoxDecoration(
                    color: AppColors.white,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    mapViewModel.hasPickupLocation
                        ? (mapViewModel.pickupLocation!.address ??
                            'Ubicación seleccionada')
                        : 'Punto de recogida',
                    style: AppTextStyles.interBody.copyWith(
                      color: AppColors.white,
                      fontWeight: FontWeight.w500,
                      fontSize: 14, // Tamaño reducido
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(width: 8),

        // Botón método de pago (25% del ancho)
        Expanded(
          flex: 1,
          child: GestureDetector(
            onTap: _showPaymentMethodAlert,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF505050),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _getPaymentMethodIcon(_selectedPaymentMethod),
                    color: AppColors.primary,
                    size: 16,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _getPaymentMethodName(_selectedPaymentMethod),
                    style: AppTextStyles.interCaption.copyWith(
                      color: AppColors.white,
                      fontSize: 10,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Construye el campo de destino
  Widget _buildDestinationField(MapViewModel mapViewModel) {
    final bool hasDestination = mapViewModel.hasDestinationLocation;

    return GestureDetector(
      onTap: widget.onDestinationTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF505050), // Gris más claro que el panel
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            // Icono que cambia según si hay destino seleccionado
            Icon(
              hasDestination ? Icons.place : Icons.search,
              color: AppColors.primary,
              size: 20,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                hasDestination
                    ? (mapViewModel.destinationLocation!.address ??
                        'Destino seleccionado')
                    : 'Destino',
                style: AppTextStyles.interBody.copyWith(
                  color: AppColors.white,
                  fontSize: 16,
                  fontWeight:
                      hasDestination ? FontWeight.w500 : FontWeight.normal,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Construye los controles inline de precio (reemplaza el modal)
  Widget _buildInlinePriceControls(MapViewModel mapViewModel) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF505050),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          // Mensaje sutil del precio sugerido
          Text(
            'Precio sugerido por la app S/${_suggestedPrice.toStringAsFixed(1)}',
            style: AppTextStyles.interCaption.copyWith(
              color: AppColors.white.withOpacity(0.7),
              fontSize: 12,
            ),
          ),

          const SizedBox(height: 12),

          // Controles de precio
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Botón -0.50
              GestureDetector(
                onTap: _canDecrease() ? _decreasePrice : null,
                child: Container(
                  width: 60,
                  height: 36,
                  decoration: BoxDecoration(
                    color:
                        _canDecrease()
                            ? AppColors.primary.withOpacity(0.2)
                            : AppColors.white.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color:
                          _canDecrease()
                              ? AppColors.primary
                              : AppColors.white.withOpacity(0.3),
                    ),
                  ),
                  child: Center(
                    child: Text(
                      '-0.50',
                      style: AppTextStyles.interBody.copyWith(
                        color:
                            _canDecrease()
                                ? AppColors.primary
                                : AppColors.white.withOpacity(0.5),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),

              const SizedBox(width: 16),

              // Precio actual
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'S/${_userPrice.toStringAsFixed(1)}',
                  style: AppTextStyles.interBody.copyWith(
                    color: AppColors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),

              const SizedBox(width: 16),

              // Botón +0.50
              GestureDetector(
                onTap: _increasePrice,
                child: Container(
                  width: 60,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.primary),
                  ),
                  child: Center(
                    child: Text(
                      '+0.50',
                      style: AppTextStyles.interBody.copyWith(
                        color: AppColors.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Construye el botón principal de búsqueda
  Widget _buildSearchButton(
    BuildContext context,
    MapViewModel mapViewModel,
    RideProviderLegacy rideProvider,
  ) {
    final bool canSearch =
        mapViewModel.canCalculateRoute && mapViewModel.isWithinServiceArea;
    final bool isLoading = rideProvider.isLoading;

    return SizedBox(
      width: double.infinity,
      height: 56,
      child: ElevatedButton(
        onPressed:
            canSearch && !isLoading
                ? () =>
                    _handleSearchMototaxi(context, mapViewModel, rideProvider)
                : null,
        style: ElevatedButton.styleFrom(
          backgroundColor:
              canSearch ? AppColors.primary : AppColors.buttonDisabled,
          foregroundColor: AppColors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child:
            isLoading
                ? const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    color: AppColors.white,
                    strokeWidth: 2,
                  ),
                )
                : Text(
                  'Buscar Mototaxi',
                  style: AppTextStyles.poppinsButton.copyWith(
                    color:
                        canSearch
                            ? AppColors.white
                            : AppColors.buttonTextDisabled,
                  ),
                ),
      ),
    );
  }

  /// Muestra el alert de método de pago
  void _showPaymentMethodAlert() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Consumer<PaymentMethodProvider>(
          builder: (context, paymentProvider, child) {
            return AlertDialog(
              backgroundColor: const Color(0xFF2D2D2D),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: Text(
                'Método de pago preferido',
                style: AppTextStyles.interBody.copyWith(
                  color: AppColors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildPaymentOption(
                    'efectivo',
                    'Efectivo',
                    Icons.money,
                    paymentProvider,
                  ),
                  const SizedBox(height: 8),
                  _buildPaymentOption(
                    'yape',
                    'Yape',
                    Icons.phone_android,
                    paymentProvider,
                  ),
                  /*
                  const SizedBox(height: 8),
                  _buildPaymentOption(
                    'plin',
                    'Plin',
                    Icons.account_balance_wallet,
                    paymentProvider,
                  ),
                  */
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(
                    'Cancelar',
                    style: AppTextStyles.interBody.copyWith(
                      color: AppColors.white.withOpacity(0.7),
                    ),
                  ),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: Text(
                    'Aceptar',
                    style: AppTextStyles.interBody.copyWith(
                      color: AppColors.white,
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  /// Construye una opción de método de pago para el alert
  Widget _buildPaymentOption(
    String value,
    String title,
    IconData icon,
    PaymentMethodProvider provider,
  ) {
    final isSelected = provider.method == value;

    return GestureDetector(
      onTap: () {
        provider.setMethod(value);
      },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color:
              isSelected
                  ? AppColors.primary.withOpacity(0.2)
                  : const Color(0xFF505050),
          borderRadius: BorderRadius.circular(8),
          border: isSelected ? Border.all(color: AppColors.primary) : null,
        ),
        child: Row(
          children: [
            Icon(
              icon,
              color: isSelected ? AppColors.primary : AppColors.white,
              size: 20,
            ),
            const SizedBox(width: 12),
            Text(
              title,
              style: AppTextStyles.interBody.copyWith(
                color: AppColors.white,
                fontSize: 16,
              ),
            ),
            const Spacer(),
            if (isSelected)
              const Icon(
                Icons.check_circle,
                color: AppColors.primary,
                size: 20,
              ),
          ],
        ),
      ),
    );
  }

  /// Maneja la creación de solicitud de viaje con el precio del usuario
  Future<void> _handleSearchMototaxi(
    BuildContext context,
    MapViewModel mapViewModel,
    RideProviderLegacy rideProvider,
  ) async {
    // Validar que existan todos los datos necesarios
    if (!mapViewModel.hasRoute ||
        !mapViewModel.hasPickupLocation ||
        !mapViewModel.hasDestinationLocation) {
      NotificationService.showError('No se puede crear la solicitud de viaje');
      return;
    }

    try {
      // Enviar solicitud usando el provider con el precio configurado por el usuario
      await rideProvider.createRideRequest(
        origen:
            mapViewModel.pickupLocation!.address ?? 'Origen no especificado',
        destino:
            mapViewModel.destinationLocation!.address ??
            'Destino no especificado',
        origenLat: mapViewModel.pickupLocation!.coordinates.latitude,
        origenLng: mapViewModel.pickupLocation!.coordinates.longitude,
        destinoLat: mapViewModel.destinationLocation!.coordinates.latitude,
        destinoLng: mapViewModel.destinationLocation!.coordinates.longitude,
        notas:
            'Precio configurado por usuario: S/${_userPrice.toStringAsFixed(1)} - Método: $_selectedPaymentMethod',
        precioUsuario: _userPrice,
        metodoPago: _selectedPaymentMethod,
      );

      if (context.mounted) {
        if (rideProvider.error == null) {
          // Navegar a la pantalla de búsqueda
          Navigator.of(context).push(
            MaterialPageRoute(
              builder:
                  (context) => DriverSearchScreen(
                    pickupLat:
                        mapViewModel.pickupLocation!.coordinates.latitude,
                    pickupLng:
                        mapViewModel.pickupLocation!.coordinates.longitude,
                    destinationLat:
                        mapViewModel.destinationLocation!.coordinates.latitude,
                    destinationLng:
                        mapViewModel.destinationLocation!.coordinates.longitude,
                    pickupAddress:
                        mapViewModel.pickupLocation!.address ??
                        'Punto de recogida',
                    destinationAddress:
                        mapViewModel.destinationLocation!.address ?? 'Destino',
                    estimatedPrice:
                        _userPrice, // Usar el precio configurado por el usuario
                  ),
            ),
          );
        } else {
          _showErrorMessage(context, rideProvider.error!);
        }
      }
    } catch (e) {
      if (context.mounted) {
        _showErrorMessage(context, e.toString());
      }
    }
  }

  /// Muestra mensaje de error
  void _showErrorMessage(BuildContext context, String error) {
    String errorMessage = 'Error al crear la solicitud';

    if (error.contains('Error de validación')) {
      errorMessage =
          'Error en los datos de la solicitud. Por favor, verifica la información.';
    } else if (error.contains('Error de autenticación')) {
      errorMessage = 'Error de sesión. Por favor, vuelve a iniciar sesión.';
    } else if (error.contains('Error de conexión')) {
      errorMessage =
          'Error de conexión. Por favor, verifica tu conexión a internet.';
    }

    NotificationService.showError(errorMessage);
  }

  /// Calcula el precio sugerido basado en la distancia
  double _calculateSuggestedPrice(double distanceKm) {
    final price = 3.0 + (distanceKm * 1.0);
    return double.parse((price).toStringAsFixed(1)); // Redondear a 1 decimal
  }

  /// Verifica si se puede disminuir el precio (máximo 2 soles menos)
  bool _canDecrease() {
    return _userPrice > (_suggestedPrice - 2.0);
  }

  /// Disminuye el precio en 0.50
  void _decreasePrice() {
    if (_canDecrease()) {
      setState(() {
        _userPrice = double.parse((_userPrice - 0.5).toStringAsFixed(1));
      });
    }
  }

  /// Aumenta el precio en 0.50
  void _increasePrice() {
    setState(() {
      _userPrice = double.parse((_userPrice + 0.5).toStringAsFixed(1));
    });
  }

  /// Obtiene el icono del método de pago
  IconData _getPaymentMethodIcon(String method) {
    switch (method) {
      case 'yape':
        return Icons.phone_android;
      case 'plin':
        return Icons.account_balance_wallet;
      default:
        return Icons.money;
    }
  }

  /// Obtiene el nombre del método de pago
  String _getPaymentMethodName(String method) {
    switch (method) {
      case 'yape':
        return 'Yape';
      case 'plin':
        return 'Plin';
      default:
        return 'Efectivo';
    }
  }
}
