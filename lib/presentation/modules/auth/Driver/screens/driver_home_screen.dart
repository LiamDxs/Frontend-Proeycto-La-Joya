// Actualizar estado
import 'package:flutter/material.dart';
import 'package:joya_express/shared/widgets/notification_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:joya_express/core/constants/app_text_styles.dart';
import 'package:joya_express/core/network/api_client.dart';
import 'package:joya_express/core/network/api_endpoints.dart';
import 'package:joya_express/data/models/ride_request_model.dart';
import 'package:joya_express/data/datasources/driver_local_datasource.dart';
import 'package:joya_express/presentation/modules/auth/Driver/viewmodels/driver_home_viewmodel.dart';
import 'package:joya_express/presentation/modules/auth/Driver/widgets/driver_drawer.dart';
import 'package:joya_express/presentation/modules/auth/Driver/widgets/driver_request_list.dart';
import 'package:joya_express/presentation/modules/auth/Driver/widgets/driver_status_toggle.dart';
import 'package:joya_express/presentation/providers/socket_provider.dart';
import 'package:joya_express/shared/widgets/index.dart';
import '../screens/request_detail_screen.dart';

/// DriverHomeScreen
/// ----------------
/// Pantalla principal del conductor que muestra:
/// - Toggle de disponibilidad
/// - Lista de solicitudes de pasajeros cercanos en tiempo real
/// - Drawer con opciones del conductor
///
/// Refactorizada para usar Riverpod y WebSocket en tiempo real.
class DriverHomeScreen extends ConsumerStatefulWidget {
  const DriverHomeScreen({super.key});

  @override
  ConsumerState<DriverHomeScreen> createState() => _DriverHomeScreenState();
}

class _DriverHomeScreenState extends ConsumerState<DriverHomeScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    // 🔄 Registrar observer para detectar cambios en el ciclo de vida de la app
    WidgetsBinding.instance.addObserver(this);

    // Inicializar una sola vez después del primer build
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initializeDriver();
      _setupCancellationListener();
    });
  }

  @override
  void dispose() {
    // 🧹 Remover observer al destruir el widget
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// 🔄 Detectar cambios en el estado de la aplicación
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);

    print('📱 Estado de la app cambió a: $state');

    switch (state) {
      case AppLifecycleState.detached:
        // 🔌 APP CERRADA COMPLETAMENTE - Desconectar WebSocket
        print('🔌 App cerrada completamente - Desconectando WebSocket...');
        _disconnectWebSocketOnAppClose();
        break;
      case AppLifecycleState.paused:
        // App en segundo plano (minimizada)
        print('⏸️ App pausada (segundo plano)');
        break;
      case AppLifecycleState.resumed:
        // App volvió al primer plano
        print('▶️ App resumida (primer plano)');
        break;
      case AppLifecycleState.inactive:
        // App inactiva (transición)
        print('⏹️ App inactiva (transición)');
        break;
      case AppLifecycleState.hidden:
        // App oculta
        print('👁️ App oculta');
        break;
    }
  }

  /// 🔌 Desconectar WebSocket cuando la app se cierra completamente
  void _disconnectWebSocketOnAppClose() async {
    try {
      // 1. Desconectar WebSocket
      final socketService = ref.read(socketServiceProvider);
      if (socketService.isConnected) {
        socketService.disconnect();
        print('✅ WebSocket desconectado por cierre de app');
      }

      // 2. Actualizar estado a ocupado en BD (sin tocar WebSocket)
      try {
        final viewModel = ref.read(driverHomeViewModelProvider.notifier);
        await viewModel.setOcupadoSilently();
      } catch (e) {
        print('❌ Error actualizando estado en BD al cerrar app: $e');
        // No es crítico
      }
    } catch (e) {
      print('❌ Error desconectando WebSocket al cerrar app: $e');
    }
  }

  /// Configurar listener para viajes cancelados
  void _setupCancellationListener() {
    // Escuchar stream de viajes cancelados
    ref.read(socketServiceProvider).rideCancelledStream.listen((data) {
      if (mounted) {
        _showCancellationNotification(data);
      }
    });
  }

  /// Mostrar notificación cuando un viaje se cancela
  void _showCancellationNotification(Map<String, dynamic> data) {
    final rideId = data['viaje_id'];

    // No exponer mensaje de error al usuario
    if (data.containsKey('deleted') && data['deleted'] == true) {
      NotificationService.showError('Solicitud eliminada del sistema');
    } else {
      NotificationService.showWarning(
        data['message'] ?? 'El pasajero ha cancelado su solicitud de viaje',
      );
    }

    print('📢 Notificación de cancelación mostrada para viaje: $rideId');
  }

  /// Inicializar conductor con datos de autenticación
  Future<void> _initializeDriver() async {
    try {
      // Obtener token y ID del conductor
      final token = await _getStoredToken();
      final conductorId = await _getStoredDriverId();

      if (conductorId == null || token == null) {
        throw Exception(
          'No se encontraron datos de autenticación. Por favor, inicia sesión nuevamente.',
        );
      }

      print('🚀 Inicializando conductor: $conductorId');
      await ref
          .read(driverHomeViewModelProvider.notifier)
          .init(conductorId, token);
      print('✅ Conductor inicializado exitosamente');

      // Verificar si tiene un viaje activo para redirigir
      await _checkDriverActiveRide(token);
    } catch (e) {
      print('❌ Error inicializando conductor: $e');
      // Mostrar error al usuario
      if (mounted) {
        NotificationService.showError('Error de inicialización: $e');

        // Si no hay datos de autenticación, redirigir al login
        if (e.toString().contains('autenticación')) {
          _redirectToLogin();
        }
      }
    }
  }

  /// Verifica si el conductor tiene un viaje activo y redirige a la pantalla de seguimiento
  Future<void> _checkDriverActiveRide(String token) async {
    try {
      final apiClient = ApiClient();
      final response = await apiClient.get(
        ApiEndpoints.getDriverActiveRide,
        isDriver: true,
      );

      final data = response['data'];
      if (data == null || response['success'] != true) return;
      if (!mounted) return;

      print(
        '🔄 [Conductor] Viaje activo detectado (${data['estado']}), redirigiendo...',
      );

      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => RequestDetailScreen(request: data)),
      );
    } catch (e) {
      print('⚠️ [Conductor] Error verificando viaje activo: $e');
    }
  }

  /// Obtener token guardado del login
  Future<String?> _getStoredToken() async {
    try {
      print('🔑 [Conductor] Obteniendo token almacenado...');

      // MÉTODO 1: Obtener token específico del conductor
      final prefs = await SharedPreferences.getInstance();
      final driverToken = prefs.getString('driver_access_token');

      if (driverToken != null) {
        print(
          '✅ [Conductor] Token específico encontrado: ${driverToken.substring(0, 30)}...',
        );
        return driverToken;
      }

      // MÉTODO 2: Obtener token de cookies específicas del conductor
      final driverCookies = prefs.getString('driver_session_cookies');
      if (driverCookies != null && driverCookies.isNotEmpty) {
        print(
          '🍪 [Conductor] Cookies específicas encontradas, extrayendo accessToken...',
        );
        final cookieParts = driverCookies.split(';');
        for (final part in cookieParts) {
          final trimmed = part.trim();
          if (trimmed.startsWith('accessToken=')) {
            final token = trimmed.substring('accessToken='.length);
            print(
              '✅ [Conductor] Token extraído de cookies específicas: ${token.substring(0, 30)}...',
            );
            return token;
          }
        }
      }

      // MÉTODO 3: Fallback a ApiClient (ADVERTENCIA: puede estar contaminado por token de pasajero)
      final apiClient = ApiClient();
      final token = await apiClient.loadAccessToken();

      if (token != null) {
        print(
          '⚠️ [Conductor] ADVERTENCIA: Usando token de ApiClient (podría ser de pasajero): ${token.substring(0, 30)}...',
        );
        return token;
      } else {
        print('❌ [Conductor] No se encontró token en ningún método');
        return null;
      }
    } catch (e) {
      print('❌ [Conductor] Error obteniendo token: $e');
      return null;
    }
  }

  /// Obtener ID del conductor guardado del login
  Future<String?> _getStoredDriverId() async {
    try {
      // MÉTODO 1: Obtener el conductor desde DriverLocalDataSource
      final localDataSource = DriverLocalDataSource();
      final driver = await localDataSource.getDriver();

      if (driver != null && driver.id.isNotEmpty) {
        print('✅ ID de conductor encontrado en LocalDataSource: ${driver.id}');
        return driver.id;
      } else {
        print(
          '⚠️ No se encontró conductor en LocalDataSource, intentando método alternativo...',
        );

        // MÉTODO 2: Intentar obtener desde DriverAuthViewModel (si está disponible)
        try {
          // Si tienes un provider de DriverAuthViewModel configurado, descomenta:
          // final driverAuth = ref.read(driverAuthViewModelProvider);
          // final currentDriver = driverAuth.currentDriver;
          // if (currentDriver != null && currentDriver.id.isNotEmpty) {
          //   print('✅ ID de conductor encontrado en ViewModel: ${currentDriver.id}');
          //   return currentDriver.id;
          // }
        } catch (e) {
          print('⚠️ Error con método alternativo: $e');
        }

        return null;
      }
    } catch (e) {
      print('❌ Error obteniendo ID de conductor: $e');
      return null;
    }
  }

  /// Redirigir al login si no hay autenticación
  void _redirectToLogin() {
    Navigator.pushNamedAndRemoveUntil(
      context,
      '/driver-login', // O la ruta que uses para el login del conductor
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    // Observar el estado del ViewModel
    final viewModel = ref.watch(driverHomeViewModelProvider);

    // Observar las solicitudes de viaje en tiempo real desde WebSocket
    final ridesAsyncValue = ref.watch(nearbyRidesProvider);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        elevation: 0,
        title: Text(
          'Solicitudes',
          style: AppTextStyles.poppinsHeading2.copyWith(
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        actions: [
          // Indicador de estado de conexión WebSocket
          Container(
            margin: const EdgeInsets.only(right: 16),
            child: Center(
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: viewModel.disponible ? Colors.green : Colors.grey,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
        ],
      ),
      drawer: const DriverDrawer(),
      body: Column(
        children: [
          // Toggle de disponibilidad
          DriverStatusToggle(
            isAvailable: viewModel.disponible,
            onStatusChanged: (isAvailable) async {
              // Mostrar indicador de carga
              NotificationService.showInfo(
                isAvailable
                    ? 'Activando disponibilidad...'
                    : 'Desactivando disponibilidad...',
                duration: 1,
              );

              try {
                // Actualizar estado (ya incluye la llamada al backend)
                await viewModel.setDisponible(isAvailable, context: context);

                // Mostrar éxito
                NotificationService.showSuccess(
                  isAvailable
                      ? 'Ahora estás disponible para recibir solicitudes'
                      : 'Ya no recibirás nuevas solicitudes',
                  duration: 2,
                );
              } catch (e) {
                // Mostrar error (incluye 409 de viaje activo)
                final msg = e.toString().replaceFirst('Exception: ', '');
                NotificationService.showError(msg);
              }
            },
          ),

          // Lista de solicitudes en tiempo real
          Expanded(
            child: ridesAsyncValue.when(
              loading:
                  () => const Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CircularProgressIndicator(),
                        SizedBox(height: 16),
                        Text('Cargando solicitudes...'),
                      ],
                    ),
                  ),
              error:
                  (error, stack) => Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.error_outline, size: 48, color: Colors.red),
                        SizedBox(height: 16),
                        Text('Error: $error'),
                        SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: () {
                            // Reintentar conexión
                            ref.invalidate(nearbyRidesProvider);
                          },
                          child: Text('Reintentar'),
                        ),
                      ],
                    ),
                  ),
              data: (rides) {
                if (rides.isEmpty) {
                  return const Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.search_off, size: 48, color: Colors.grey),
                        SizedBox(height: 16),
                        Text('No hay solicitudes cercanas'),
                        SizedBox(height: 8),
                        Text(
                          'Las nuevas solicitudes aparecerán aquí automáticamente',
                          style: TextStyle(color: Colors.grey),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  );
                }

                // Ordenar las solicitudes de mayor a menor precio
                final sortedRides = List<RideRequestModel>.from(rides)..sort(
                  (a, b) =>
                      (b.precioSugerido ?? 0).compareTo(a.precioSugerido ?? 0),
                );

                // Mostrar lista de solicitudes
                return DriverRequestList(
                  solicitudes:
                      sortedRides.map((ride) => ride.toJson()).toList(),
                  onRefresh: () async {
                    // Refrescar manualmente (aunque normalmente se actualiza automáticamente)
                    ref.invalidate(nearbyRidesProvider);
                  },
                  onRequestTap: (request) {
                    _showRequestDetails(context, request);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  /// Muestra los detalles de una solicitud
  void _showRequestDetails(BuildContext context, dynamic request) {
    // Navegar a la pantalla de detalle con los datos reales
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => RequestDetailScreen(request: request),
      ),
    );
  }
}
