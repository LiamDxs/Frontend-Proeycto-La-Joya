import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:joya_express/core/constants/app_colors.dart';
import 'package:joya_express/core/constants/app_text_styles.dart';
import 'package:joya_express/presentation/providers/ride_provider_legacy.dart';
import 'package:joya_express/data/services/websocket_service_new.dart';
import 'package:joya_express/domain/repositories/ride_repository.dart';
import 'package:joya_express/shared/widgets/index.dart';
import 'package:awesome_dialog/awesome_dialog.dart';
import 'package:get_it/get_it.dart';
import 'package:vibration/vibration.dart';

/// Pantalla de búsqueda de conductor con efecto radar
/// Muestra una animación tipo radar sin usar Google Maps
/// Incluye timer de 3 minutos y botón de cancelar
class DriverSearchScreen extends StatefulWidget {
  final double pickupLat;
  final double pickupLng;
  final double destinationLat;
  final double destinationLng;
  final String pickupAddress;
  final String destinationAddress;
  final double estimatedPrice;

  const DriverSearchScreen({
    super.key,
    required this.pickupLat,
    required this.pickupLng,
    required this.destinationLat,
    required this.destinationLng,
    required this.pickupAddress,
    required this.destinationAddress,
    required this.estimatedPrice,
  });

  @override
  State<DriverSearchScreen> createState() => _DriverSearchScreenState();
}

class _DriverSearchScreenState extends State<DriverSearchScreen>
    with TickerProviderStateMixin {
  // Animaciones para el efecto radar
  late AnimationController _radarController;
  late AnimationController _pulseController;
  late AnimationController _rippleController;
  late Animation<double> _radarAnimation;
  late Animation<double> _pulseAnimation;
  late Animation<double> _rippleAnimation;

  // Timer para cancelación automática (debe coincidir con TIMEOUT_SECONDS del backend)
  Timer? _searchTimer;
  int _remainingSeconds = 300; // 5 minutos = 300s (igual que el backend)

  // Estado de la búsqueda
  bool _isSearching = true;
  String _searchMessage = 'Buscando conductor...';

  // Estado de contraoferta
  bool _hasCounterOffer = false;
  Map<String, dynamic>? _counterOfferData;

  @override
  void initState() {
    super.initState();
    _initializeAnimations();
    _startSearch();
    // Configurar WebSocket después del primer frame para evitar problemas con async
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _setupWebSocketListener();
    });
  }

  void _initializeAnimations() {
    // Animación del radar (rotación continua)
    _radarController = AnimationController(
      duration: const Duration(seconds: 3),
      vsync: this,
    );
    _radarAnimation = Tween<double>(
      begin: 0,
      end: 2 * pi,
    ).animate(CurvedAnimation(parent: _radarController, curve: Curves.linear));

    // Animación de pulso (expansión y contracción)
    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 2000),
      vsync: this,
    );
    _pulseAnimation = Tween<double>(begin: 0.3, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    // Animación de ondas (ripple effect)
    _rippleController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );
    _rippleAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _rippleController, curve: Curves.easeOut),
    );

    // Iniciar animaciones
    _radarController.repeat();
    _pulseController.repeat(reverse: true);
    _rippleController.repeat();
  }

  void _startSearch() {
    // Crear solicitud de viaje
    _createRideRequest();

    // Iniciar timer de 3 minutos
    _searchTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {
          _remainingSeconds--;

          if (_remainingSeconds <= 0) {
            _cancelSearchAutomatically();
          } else {
            // Actualizar mensaje según el tiempo restante
            if (_remainingSeconds > 240) {
              _searchMessage = 'Buscando conductor...';
            } else if (_remainingSeconds > 180) {
              _searchMessage = 'Ampliando búsqueda...';
            } else if (_remainingSeconds > 60) {
              _searchMessage = 'Buscando en zonas más amplias...';
            } else {
              _searchMessage = 'Últimos intentos...';
            }
          }
        });
      }
    });
  }

  /// ✅ Vibra el dispositivo cuando llega una oferta del conductor
  Future<void> _vibrateOnOfferReceived() async {
    try {
      // Verificar si el dispositivo tiene vibración
      final hasVibrator = await Vibration.hasVibrator();
      if (hasVibrator == true) {
        // Patrón de vibración: 500ms vibrar, 200ms pausa, 500ms vibrar
        await Vibration.vibrate(
          pattern: [0, 500, 200, 500],
          intensities: [0, 128, 0, 255], // Intensidad media y luego alta
        );
        print('📳 Dispositivo vibrado - Oferta recibida');
      } else {
        print('⚠️ Dispositivo no tiene vibrador');
      }
    } catch (e) {
      print('❌ Error al vibrar: $e');
    }
  }

  Future<void> _createRideRequest() async {
    try {
      print('🚗 Creando solicitud de viaje...');
      print('📍 Origen: ${widget.pickupLat}, ${widget.pickupLng}');
      print('🎯 Destino: ${widget.destinationLat}, ${widget.destinationLng}');
      print('💰 Precio estimado: ${widget.estimatedPrice}');

      // La solicitud ya fue creada en el LocationInputPanel
      // Aquí solo iniciamos la búsqueda activa
      print('✅ Solicitud creada, iniciando búsqueda...');
    } catch (e) {
      print('❌ Error en búsqueda: $e');
      _showErrorAndClose('Error al iniciar la búsqueda de conductor');
    }
  }

  void _cancelSearch() {
    _showCancelDialog();
  }

  void _cancelSearchAutomatically() {
    _searchTimer?.cancel();
    _isSearching = false;

    // Cancelar solicitud en el backend
    _cancelRideRequest();

    _showTimeoutDialog();
  }

  Future<void> _cancelRideRequest() async {
    try {
      print('❌ Cancelando y eliminando solicitud de viaje...');

      // Usar el provider para cancelar la búsqueda
      final rideProvider = Provider.of<RideProviderLegacy>(
        context,
        listen: false,
      );
      await rideProvider.cancelActiveSearch();

      print('✅ Solicitud eliminada del backend');
    } catch (e) {
      print('❌ Error cancelando solicitud: $e');
    }
  }

  void _showCancelDialog() {
    AwesomeDialog(
      context: context,
      dialogType: DialogType.question,
      animType: AnimType.scale,
      title: 'Cancelar búsqueda',
      desc: '¿Estás seguro de que quieres cancelar la búsqueda de conductor?',
      btnCancelText: 'Continuar buscando',
      btnOkText: 'Sí, cancelar',
      btnCancelOnPress: () {
        // Solo cerrar el diálogo
      },
      btnOkOnPress: () {
        _confirmCancel();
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
      btnOkColor: Colors.red,
    ).show();
  }

  void _confirmCancel() {
    _searchTimer?.cancel();
    _isSearching = false;
    _cancelRideRequest();
    Navigator.of(context).pop();
  }

  void _showTimeoutDialog() {
    AwesomeDialog(
      context: context,
      dialogType: DialogType.warning,
      animType: AnimType.bottomSlide,
      title: 'Tiempo agotado',
      desc:
          'No se encontraron conductores disponibles en este momento. Puedes intentar nuevamente.',
      btnOkText: 'Entendido',
      btnOkOnPress: () {
        Navigator.of(context).pop();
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
      btnOkColor: Colors.orange,
    ).show();
  }

  void _showErrorAndClose(String message) {
    AwesomeDialog(
      context: context,
      dialogType: DialogType.error,
      animType: AnimType.scale,
      title: 'Error',
      desc: message,
      btnOkText: 'Cerrar',
      btnOkOnPress: () {
        Navigator.of(context).pop();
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
      btnOkColor: Colors.red,
    ).show();
  }

  String _formatTime(int seconds) {
    final minutes = seconds ~/ 60;
    final remainingSeconds = seconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${remainingSeconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        // Cuando el usuario intenta salir, cancelar automáticamente la solicitud
        await _cancelRideRequest();
        return true; // Permitir salir después de cancelar
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF1A1A2E),
        body: Stack(
          children: [
            // Fondo con gradiente
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xFF1A1A2E),
                    Color(0xFF16213E),
                    Color(0xFF0F3460),
                  ],
                ),
              ),
            ),

            // Efecto radar en el centro
            Center(
              child: AnimatedBuilder(
                animation: Listenable.merge([
                  _radarAnimation,
                  _pulseAnimation,
                  _rippleAnimation,
                ]),
                builder: (context, child) {
                  return CustomPaint(
                    size: const Size(300, 300),
                    painter: RadarPainter(
                      radarAngle: _radarAnimation.value,
                      pulseRadius: _pulseAnimation.value,
                      rippleRadius: _rippleAnimation.value,
                    ),
                  );
                },
              ),
            ),

            // Panel superior con información
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                child: Container(
                  margin: const EdgeInsets.all(16),
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.1),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      // Indicador de búsqueda
                      Row(
                        children: [
                          SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                AppColors.primary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              _searchMessage,
                              style: AppTextStyles.poppinsHeading3.copyWith(
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              _formatTime(_remainingSeconds),
                              style: AppTextStyles.interBody.copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 16),

                      // Información del viaje
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 8,
                                      height: 8,
                                      decoration: const BoxDecoration(
                                        color: Colors.green,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        widget.pickupAddress,
                                        style: AppTextStyles.interCaption
                                            .copyWith(
                                              color: AppColors.textSecondary,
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
                                    Container(
                                      width: 8,
                                      height: 8,
                                      decoration: const BoxDecoration(
                                        color: Colors.red,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        widget.destinationAddress,
                                        style: AppTextStyles.interCaption
                                            .copyWith(
                                              color: AppColors.textSecondary,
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
                          const SizedBox(width: 16),
                          Text(
                            'S/ ${widget.estimatedPrice.toStringAsFixed(2)}',
                            style: AppTextStyles.poppinsHeading3.copyWith(
                              color: AppColors.primary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Panel de contraoferta (mostrar solo cuando hay contraoferta)
            if (_hasCounterOffer && _counterOfferData != null)
              Positioned(
                bottom: 100, // Encima del botón de cancelar
                left: 16,
                right: 16,
                child: SafeArea(
                  child: _buildCounterOfferPanel(_counterOfferData!),
                ),
              ),

            // Botón de cancelar
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                child: Container(
                  margin: const EdgeInsets.all(16),
                  child: ElevatedButton(
                    onPressed: _isSearching ? _cancelSearch : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 4,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.close, size: 20),
                        const SizedBox(width: 8),
                        Text(
                          'Cancelar búsqueda',
                          style: AppTextStyles.interBody.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Configura el listener del WebSocket para cuando se acepta la oferta
  void _setupWebSocketListener() async {
    final webSocketService = WebSocketService();

    // ✅ VERIFICAR Y CONECTAR WEBSOCKET SI ES NECESARIO
    if (!webSocketService.isConnected) {
      print('⚠️ WebSocket no conectado, intentando conectar...');

      try {
        // Obtener credenciales del usuario
        final prefs = await SharedPreferences.getInstance();

        // ✅ INTENTAR MÚLTIPLES CLAVES PARA COMPATIBILIDAD
        String? token =
            prefs.getString('access_token') ??
            prefs.getString('token') ??
            prefs.getString('jwt_token');

        String? userId =
            prefs.getString('user_id') ??
            prefs.getString('userId') ??
            prefs.getString('id');

        // ✅ SI NO ENCONTRAMOS USER_ID DIRECTO, INTENTAR EXTRAER DE current_user
        if (userId == null) {
          final currentUserJson = prefs.getString('current_user');
          if (currentUserJson != null) {
            try {
              final currentUser = json.decode(currentUserJson);
              userId =
                  currentUser['id'] ??
                  currentUser['userId'] ??
                  currentUser['user_id'];
              print('🔄 UserID extraído de current_user: $userId');
            } catch (e) {
              print('❌ Error parseando current_user: $e');
            }
          }
        }

        // ✅ DEBUG: Mostrar todas las claves disponibles
        final allKeys = prefs.getKeys();
        print('🔍 Claves disponibles en SharedPreferences:');
        for (String key in allKeys) {
          final value = prefs.get(key);
          if (key.contains('token') ||
              key.contains('id') ||
              key.contains('user')) {
            print(
              '   - $key: ${value.toString().length > 20 ? value.toString().substring(0, 20) + '...' : value}',
            );
          }
        }

        if (token != null && userId != null) {
          print(
            '✅ Credenciales encontradas - Token: ${token.substring(0, 20)}..., UserID: $userId',
          );
          await webSocketService.connectUser(userId, token);
          print('✅ WebSocket conectado exitosamente');
        } else {
          print('❌ No se encontraron credenciales para conectar WebSocket');
          print('   - Token encontrado: ${token != null ? 'SÍ' : 'NO'}');
          print('   - UserID encontrado: ${userId != null ? 'SÍ' : 'NO'}');
          return;
        }
      } catch (e) {
        print('❌ Error conectando WebSocket: $e');
        return;
      }
    }

    // ✅ ESCUCHAR EVENTO: Precio original aceptado inmediatamente
    webSocketService.onEvent('ride:price_accepted_immediately', (data) {
      print('🎉 [Pasajero] Precio original aceptado inmediatamente: $data');
      print('🔍 DEBUG Estado: mounted=$mounted, _isSearching=$_isSearching');

      if (mounted) {
        // Detener la búsqueda si está activa
        if (_isSearching) {
          _stopSearch();
        }

        // NAVEGAR INMEDIATAMENTE sin verificar _isSearching
        print('🚀 NAVEGANDO A /ride-tracking...');
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            print('🏁 EJECUTANDO NAVEGACIÓN...');
            Navigator.of(
              context,
            ).pushReplacementNamed('/ride-tracking', arguments: data);
          } else {
            print('❌ Widget no está mounted en el callback');
          }
        });
      } else {
        print('❌ Widget no está mounted cuando llega el evento');
      }
    });

    // ✅ ESCUCHAR EVENTO: Oferta aceptada por conductor
    webSocketService.onEvent('ride:offer_accepted', (data) {
      print('🎉 [Pasajero] Oferta aceptada por conductor: $data');
      print('🔍 DEBUG Estado: mounted=$mounted, _isSearching=$_isSearching');

      if (mounted) {
        // Detener la búsqueda si está activa
        if (_isSearching) {
          _stopSearch();
        }

        // NAVEGAR INMEDIATAMENTE sin verificar _isSearching
        print('🚀 NAVEGANDO A /ride-tracking...');
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            print('🏁 EJECUTANDO NAVEGACIÓN...');
            Navigator.of(
              context,
            ).pushReplacementNamed('/ride-tracking', arguments: data);
          } else {
            print('❌ Widget no está mounted en el callback');
          }
        });
      } else {
        print('❌ Widget no está mounted cuando llega el evento');
      }
    });

    // ✅ ESCUCHAR EVENTO: Oferta recibida del conductor (primera oferta)
    webSocketService.onEvent('ride:offer_received', (data) {
      print('🎯 [Pasajero] Oferta recibida de conductor: $data');

      // ✅ VIBRAR cuando llega la oferta
      _vibrateOnOfferReceived();

      if (mounted && _isSearching) {
        setState(() {
          _hasCounterOffer = true;
          _counterOfferData = {
            'oferta_id': data['oferta_id'],
            'viaje_id': data['viaje_id'],
            'driverName': data['conductor']?['nombre'] ?? 'Conductor',
            'driverPhone': data['conductor']?['telefono'] ?? '',
            'newPrice': data['tarifa_propuesta'],
            'originalPrice': widget.estimatedPrice,
            'message': data['mensaje'] ?? 'Oferta del conductor',
            'expiresIn': data['expira_en'] ?? 300,
            'vehicle': data['conductor']?['Vehiculo'],
          };
          _searchMessage = '¡Oferta recibida!';
        });
      }
    });

    // ✅ ESCUCHAR EVENTO: Contraoferta recibida del conductor
    webSocketService.onEvent('ride:new_counter_offer', (data) {
      print('💰 [Pasajero] Contraoferta recibida: $data');

      if (mounted && _isSearching) {
        setState(() {
          _hasCounterOffer = true;
          // mapeo de los campos del backend a los esperados por el panel
          _counterOfferData = {
            'oferta_id': data['oferta_id'],
            'viaje_id': data['viaje_id'],
            'driverName': data['conductor']?['nombre'] ?? 'Conductor',
            'driverPhone': data['conductor']?['telefono'] ?? '',
            'newPrice': data['precio_contraoferta'],
            'originalPrice': data['precio_original'] ?? widget.estimatedPrice,
            'message': data['mensaje'] ?? 'Contraoferta del conductor',
            'expiresIn': 30,
            'vehicle': data['conductor']?['Vehiculo'],
            'conductor': data['conductor'],
          };
          _searchMessage = '¡Contraoferta recibida!';
        });
      }
    });

    // ✅ ESCUCHAR EVENTO: Contraoferta aceptada exitosamente
    webSocketService.onEvent('ride:counter_offer_accepted', (data) {
      print('🎉 [Pasajero] Contraoferta aceptada - navegando: $data');
      print('🔍 DEBUG Estado: mounted=$mounted, _isSearching=$_isSearching');

      if (mounted) {
        // Detener la búsqueda si está activa
        if (_isSearching) {
          _stopSearch();
        }

        // NAVEGAR INMEDIATAMENTE
        print('🚀 NAVEGANDO A /ride-tracking...');
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            print('🏁 EJECUTANDO NAVEGACIÓN...');
            Navigator.of(
              context,
            ).pushReplacementNamed('/ride-tracking', arguments: data);
          } else {
            print('❌ Widget no está mounted en el callback');
          }
        });
      } else {
        print('❌ Widget no está mounted cuando llega el evento');
      }
    });

    // ✅ ESCUCHAR EVENTO: Viaje expirado por timeout del servidor
    webSocketService.onEvent('ride:request_expired', (data) {
      print('⏰ [Pasajero] Solicitud expirada por el servidor: $data');

      if (mounted && _isSearching) {
        _searchTimer?.cancel();
        setState(() {
          _isSearching = false;
        });
        _showTimeoutDialog();
      }
    });

    // ✅ ESCUCHAR EVENTO: Servidor informa que sigue buscando (no hay conductores aún)
    webSocketService.onEvent('ride:searching', (data) {
      print('📡 [Pasajero] Servidor buscando conductores: $data');
      // No hacer nada especial, el radar ya está activo
    });

    // ✅ ESCUCHAR EVENTO: Errores del servidor
    webSocketService.onEvent('error', (data) {
      print('❌ [Pasajero] Error del servidor: $data');

      if (mounted) {
        NotificationService.showError(
          data['message'] ?? 'Ocurrió un error. Intenta nuevamente',
        );
      }
    });

    print('✅ Listeners de WebSocket configurados para pasajero');
  }

  /// Construye el panel de notificación de contraoferta
  Widget _buildCounterOfferPanel(Map<String, dynamic> counterOfferData) {
    final driverName = counterOfferData['driverName'] ?? 'Conductor';

    // ✅ CORRECCIÓN: Parsear string a double de forma segura
    final newPriceRaw = counterOfferData['newPrice'];
    final newPrice =
        newPriceRaw is String
            ? double.tryParse(newPriceRaw) ?? 0.0
            : (newPriceRaw?.toDouble() ?? 0.0);

    final originalPriceRaw = counterOfferData['originalPrice'];
    final originalPrice =
        originalPriceRaw is String
            ? double.tryParse(originalPriceRaw) ?? widget.estimatedPrice
            : (originalPriceRaw?.toDouble() ?? widget.estimatedPrice);

    final difference = newPrice - originalPrice;
    final isHigher = difference > 0;
    final isFirstOffer = counterOfferData.containsKey(
      'oferta_id',
    ); // Primera oferta vs contraoferta

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Icono y título
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color:
                      isFirstOffer
                          ? Colors.blue[100]
                          : (isHigher ? Colors.orange[100] : Colors.green[100]),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  isFirstOffer
                      ? Icons.local_taxi
                      : (isHigher ? Icons.trending_up : Icons.trending_down),
                  color:
                      isFirstOffer
                          ? Colors.blue[600]
                          : (isHigher ? Colors.orange[600] : Colors.green[600]),
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isFirstOffer
                          ? 'Oferta recibida'
                          : 'Contraoferta recibida',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey[800],
                      ),
                    ),
                    Text(
                      isFirstOffer
                          ? '$driverName quiere realizar tu viaje'
                          : '$driverName propone un nuevo precio',
                      style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Comparación de precios
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.grey[50],
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Precio solicitado',
                      style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                    ),
                    Text(
                      'S/${originalPrice.toStringAsFixed(2)}',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        decoration:
                            isFirstOffer && newPrice != originalPrice
                                ? TextDecoration.lineThrough
                                : null,
                        color:
                            isFirstOffer && newPrice != originalPrice
                                ? Colors.grey[500]
                                : Colors.grey[800],
                      ),
                    ),
                  ],
                ),
                if (newPrice != originalPrice) ...[
                  Icon(Icons.arrow_forward, color: Colors.grey[400], size: 20),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'Precio propuesto',
                        style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                      ),
                      Text(
                        'S/${newPrice.toStringAsFixed(2)}',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color:
                              isHigher ? Colors.orange[600] : Colors.green[600],
                        ),
                      ),
                    ],
                  ),
                ] else ...[
                  Icon(Icons.check_circle, color: Colors.green[400], size: 20),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '¡Precio exacto!',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.green[600],
                        ),
                      ),
                      Text(
                        'Acepta tu precio',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Colors.green[600],
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Botones de acción
          Row(
            children: [
              // Botón Rechazar
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _rejectOffer(counterOfferData),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red[600],
                    side: BorderSide(color: Colors.red[300]!),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: const Text(
                    'Rechazar',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                ),
              ),

              const SizedBox(width: 12),

              // Botón Aceptar
              Expanded(
                child: ElevatedButton(
                  onPressed: () => _acceptOffer(counterOfferData),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF27ae60),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    elevation: 2,
                  ),
                  child: const Text(
                    'Aceptar',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Acepta la oferta o contraoferta del conductor
  Future<void> _acceptOffer(Map<String, dynamic> offerData) async {
    try {
      print('🎯 Aceptando oferta: $offerData');

      final isFirstOffer = offerData.containsKey('oferta_id');
      final offerId = offerData['oferta_id'] ?? offerData['counter_offer_id'];
      final rideId = offerData['viaje_id'];

      if (rideId == null) {
        throw Exception('ID del viaje no encontrado en la oferta');
      }

      setState(() {
        _hasCounterOffer = false;
        _counterOfferData = null;
        _searchMessage =
            isFirstOffer ? 'Aceptando oferta...' : 'Aceptando contraoferta...';
      });

      // Llamar al backend para aceptar la oferta
      final repository = GetIt.instance<RideRepository>();
      await repository.acceptDriverOffer(offerId: offerId, rideId: rideId);

      setState(() {
        _searchMessage =
            isFirstOffer
                ? 'Oferta aceptada! Preparando viaje...'
                : 'Contraoferta aceptada! Preparando viaje...';
      });

      print('✅ Oferta aceptada exitosamente');

      // Construir los datos completos del viaje para la navegación
      final rideTrackingData = _buildRideTrackingData(offerData);
      print('🔍 [RideTracking] Datos recibidos: $rideTrackingData');

      // Simular navegación al viaje activo
      await Future.delayed(const Duration(seconds: 1));

      if (mounted) {
        Navigator.of(
          context,
        ).pushReplacementNamed('/ride-tracking', arguments: rideTrackingData);
      }
    } catch (e) {
      print('❌ Error aceptando oferta: $e');
      setState(() {
        _searchMessage = 'Buscando conductores...';
      });
      NotificationService.showError('No se pudo aceptar la oferta. Intenta nuevamente');
    }
  }

  /// Construye los datos del viaje para la pantalla de tracking
  Map<String, dynamic> _buildRideTrackingData(Map<String, dynamic> offerData) {
    // Obtener información del conductor desde la oferta
    final conductor = offerData['conductor'];
    String conductorNombre = 'Conductor';
    String conductorTelefono = '';
    String? conductorFotoPerfil;
    Map<String, dynamic>? vehiculo;

    if (conductor is Map<String, dynamic>) {
      conductorNombre = conductor['nombre'] ?? 'Conductor';
      conductorTelefono = conductor['telefono'] ?? '';
      conductorFotoPerfil = conductor['foto_perfil'];
      vehiculo = conductor['Vehiculo'] ?? conductor['vehiculo'];
    }

    // Construir los datos completos combinando información original del viaje con la oferta
    return {
      'viaje_id': offerData['viaje_id'],
      'oferta_id': offerData['oferta_id'] ?? offerData['counter_offer_id'],

      // Información del conductor
      'conductor': {
        'id': conductor?['id'],
        'nombre': conductorNombre,
        'telefono': conductorTelefono,
        'foto_perfil': conductorFotoPerfil,
        'vehiculo': vehiculo,
        'Vehiculo': vehiculo, // Mantener ambas versiones por compatibilidad
      },
      'conductor_nombre': conductorNombre,
      'conductor_telefono': conductorTelefono,

      // Información del origen (usando datos originales del widget)
      'origen': {
        'lat': widget.pickupLat,
        'lng': widget.pickupLng,
        'direccion': widget.pickupAddress,
      },
      'origen_lat': widget.pickupLat,
      'origen_lng': widget.pickupLng,
      'origen_direccion': widget.pickupAddress,

      // Información del destino (usando datos originales del widget)
      'destino': {
        'lat': widget.destinationLat,
        'lng': widget.destinationLng,
        'direccion': widget.destinationAddress,
      },
      'destino_lat': widget.destinationLat,
      'destino_lng': widget.destinationLng,
      'destino_direccion': widget.destinationAddress,

      // Tarifa acordada (la nueva propuesta del conductor o la original)
      'tarifa_acordada':
          offerData['tarifa_propuesta'] ??
          offerData['newPrice'] ??
          widget.estimatedPrice,
      'tarifa_propuesta':
          offerData['tarifa_propuesta'] ??
          offerData['newPrice'] ??
          widget.estimatedPrice,

      // Información adicional de la oferta
      'tiempo_llegada': offerData['tiempo_llegada'],
      'mensaje': offerData['mensaje'],
      'timestamp': offerData['timestamp'],

      // Estado del viaje
      'estado': 'confirmado',
      'tipo_aceptacion':
          offerData.containsKey('oferta_id')
              ? 'oferta_original'
              : 'contraoferta',
    };
  }

  /// Rechaza la oferta o contraoferta del conductor
  Future<void> _rejectOffer(Map<String, dynamic> offerData) async {
    try {
      print('❌ Rechazando oferta: $offerData');

      final isFirstOffer = offerData.containsKey('oferta_id');
      final offerId = offerData['oferta_id'] ?? offerData['counter_offer_id'];
      final rideId = offerData['viaje_id'];

      if (rideId == null) {
        throw Exception('ID del viaje no encontrado en la oferta');
      }

      if (offerId == null) {
        throw Exception('ID de la oferta no encontrado');
      }

      print('🔍 DEBUG: offerId=$offerId, rideId=$rideId');

      setState(() {
        _hasCounterOffer = false;
        _counterOfferData = null;
        _searchMessage =
            isFirstOffer
                ? 'Rechazando oferta...'
                : 'Rechazando contraoferta...';
      });

      // Llamar al backend para rechazar la oferta
      final repository = GetIt.instance<RideRepository>();
      await repository.rejectDriverOffer(
        offerId: offerId.toString(),
        rideId: rideId.toString(),
      );

      setState(() {
        _searchMessage =
            isFirstOffer
                ? 'Oferta rechazada. Continuando búsqueda...'
                : 'Contraoferta rechazada. Continuando búsqueda...';
      });

      // Mostrar mensaje de confirmación
      NotificationService.showWarning(
        isFirstOffer ? 'Oferta rechazada' : 'Contraoferta rechazada',
      );

      print('✅ Oferta rechazada exitosamente');
    } catch (e) {
      print('❌ Error rechazando oferta: $e');
      setState(() {
        _searchMessage = 'Buscando conductores...';
      });
      NotificationService.showError('No se pudo rechazar la oferta. Intenta nuevamente');
    }
  }

  /// Acepta la contraoferta del conductor (método legacy - mantener por compatibilidad)
  Future<void> _acceptCounterOffer(
    Map<String, dynamic> counterOfferData,
  ) async {
    return _acceptOffer(counterOfferData);
  }

  /// Rechaza la contraoferta del conductor (método legacy - mantener por compatibilidad)
  Future<void> _rejectCounterOffer(
    Map<String, dynamic> counterOfferData,
  ) async {
    return _rejectOffer(counterOfferData);
  }

  /// Detiene la búsqueda actual
  void _stopSearch() {
    setState(() {
      _isSearching = false;
      _searchMessage = '¡Conductor encontrado!';
    });

    _searchTimer?.cancel();
    _radarController.stop();
    _pulseController.stop();
    _rippleController.stop();
  }

  @override
  void dispose() {
    _searchTimer?.cancel();
    _radarController.dispose();
    _pulseController.dispose();
    _rippleController.dispose();
    super.dispose();
  }
}

/// Painter personalizado para el efecto radar sin Google Maps
class RadarPainter extends CustomPainter {
  final double radarAngle;
  final double pulseRadius;
  final double rippleRadius;

  RadarPainter({
    required this.radarAngle,
    required this.pulseRadius,
    required this.rippleRadius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = size.width / 2;

    // Dibujar círculos de fondo (grid del radar)
    final gridPaint =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = Colors.white.withOpacity(0.1);

    for (int i = 1; i <= 4; i++) {
      final radius = (maxRadius / 4) * i;
      canvas.drawCircle(center, radius, gridPaint);
    }

    // Dibujar líneas de grid
    for (int i = 0; i < 8; i++) {
      final angle = (i * pi / 4);
      final endX = center.dx + cos(angle) * maxRadius;
      final endY = center.dy + sin(angle) * maxRadius;
      canvas.drawLine(center, Offset(endX, endY), gridPaint);
    }

    // Dibujar ondas de pulso (ripple effect)
    for (int i = 0; i < 3; i++) {
      final rippleOffset = (i * 0.3);
      final currentRipple = (rippleRadius + rippleOffset) % 1.0;
      final rippleRadiusValue = currentRipple * maxRadius * 0.8;
      final rippleOpacity = (1.0 - currentRipple).clamp(0.0, 1.0);

      final ripplePaint =
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = AppColors.primary.withOpacity(rippleOpacity * 0.6);

      canvas.drawCircle(center, rippleRadiusValue, ripplePaint);
    }

    // Dibujar círculo de pulso principal
    final pulsePaint =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = AppColors.primary.withOpacity(0.8);

    final pulseRadiusValue = pulseRadius * maxRadius * 0.6;
    canvas.drawCircle(center, pulseRadiusValue, pulsePaint);

    // Dibujar línea del radar con gradiente
    final radarLength = maxRadius * 0.9;
    final endX = center.dx + cos(radarAngle) * radarLength;
    final endY = center.dy + sin(radarAngle) * radarLength;

    // Crear gradiente para la línea del radar
    final radarGradient =
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.center,
            end: Alignment.centerRight,
            colors: [
              AppColors.primary.withOpacity(0.1),
              AppColors.primary.withOpacity(0.8),
              AppColors.primary,
            ],
          ).createShader(Rect.fromPoints(center, Offset(endX, endY)))
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round;

    canvas.drawLine(center, Offset(endX, endY), radarGradient);

    // Dibujar sector del radar (área barrida)
    final sectorPaint =
        Paint()
          ..style = PaintingStyle.fill
          ..color = AppColors.primary.withOpacity(0.1);

    final sectorPath = Path();
    sectorPath.moveTo(center.dx, center.dy);
    sectorPath.arcTo(
      Rect.fromCircle(center: center, radius: radarLength),
      radarAngle - 0.3,
      0.6,
      false,
    );
    sectorPath.close();
    canvas.drawPath(sectorPath, sectorPaint);

    // Dibujar punto central
    final centerPaint =
        Paint()
          ..color = AppColors.primary
          ..style = PaintingStyle.fill;

    canvas.drawCircle(center, 8, centerPaint);

    // Dibujar anillo central
    final centerRingPaint =
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2;

    canvas.drawCircle(center, 12, centerRingPaint);

    // Dibujar puntos simulando conductores
    _drawDriverDots(canvas, center, maxRadius);
  }

  void _drawDriverDots(Canvas canvas, Offset center, double maxRadius) {
    final driverPaint =
        Paint()
          ..color = Colors.yellow
          ..style = PaintingStyle.fill;

    // Simular algunos puntos de conductores
    final drivers = [
      {'angle': 0.5, 'distance': 0.3, 'opacity': 0.8},
      {'angle': 1.2, 'distance': 0.6, 'opacity': 0.6},
      {'angle': 2.8, 'distance': 0.4, 'opacity': 0.9},
      {'angle': 4.1, 'distance': 0.7, 'opacity': 0.5},
      {'angle': 5.5, 'distance': 0.2, 'opacity': 1.0},
    ];

    for (final driver in drivers) {
      final angle = driver['angle'] as double;
      final distance = driver['distance'] as double;
      final opacity = driver['opacity'] as double;

      final x = center.dx + cos(angle) * (maxRadius * distance);
      final y = center.dy + sin(angle) * (maxRadius * distance);

      driverPaint.color = Colors.yellow.withOpacity(opacity);
      canvas.drawCircle(Offset(x, y), 4, driverPaint);

      // Dibujar anillo alrededor del punto
      final ringPaint =
          Paint()
            ..color = Colors.yellow.withOpacity(opacity * 0.3)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1;

      canvas.drawCircle(Offset(x, y), 8, ringPaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
