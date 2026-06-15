import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:joya_express/core/network/api_client.dart';
import 'package:joya_express/data/datasources/auth_local_datasource.dart';
import 'package:joya_express/data/datasources/auth_remote_datasource.dart';
import 'package:joya_express/data/datasources/driver_remote_datasource.dart'; // ✅ NUEVO IMPORT
import 'package:joya_express/data/datasources/driver_remote_datasource.dart';
import 'package:joya_express/data/repositories_impl/auth_repository_impl.dart';
import 'package:joya_express/data/services/auth_state_manager.dart';
import 'package:joya_express/data/services/app_initialization_service.dart';
import 'package:joya_express/data/services/app_lifecycle_service.dart';
import 'package:joya_express/data/services/session_service.dart';
import 'package:joya_express/data/services/connection_manager.dart';
import 'package:joya_express/presentation/modules/auth/Driver/viewmodels/driver_auth_viewmodel.dart';
import 'package:joya_express/presentation/modules/auth/Passenger/viewmodels/auth_viewmodel.dart';
import 'package:joya_express/presentation/modules/home/viewmodels/map_viewmodel.dart';
import 'package:joya_express/presentation/modules/profile/Passenger/viewmodels/ride_history_viewmodel.dart';
import 'package:joya_express/core/di/service_locator.dart';
import 'package:joya_express/presentation/modules/home/viewmodels/ofertas_viewmodel.dart';
import 'package:joya_express/presentation/widgets/app_lifecycle_manager.dart';
import 'package:provider/provider.dart' as legacy_provider;
import 'presentation/modules/routes/app_routes.dart';
import 'presentation/providers/ride_provider_legacy.dart';
import 'presentation/providers/payment_method_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// Importar el nuevo tema elegante
import 'core/theme/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final prefs = await SharedPreferences.getInstance();
  sl.registerSingleton<SharedPreferences>(prefs);

  FlutterError.onError = (FlutterErrorDetails details) {
    print('🔥 FLUTTER ERROR CAPTURADO:');
    print('Exception: ${details.exception}');
    print('Library: ${details.library}');
    print('Context: ${details.context}');
    print('Stack trace:');
    print(details.stack);
    print('==========================================');

    if (kDebugMode) {
      FlutterError.presentError(details);
    }
  };

  PlatformDispatcher.instance.onError = (error, stack) {
    print('🔥 ERROR ASÍNCRONO NO MANEJADO:');
    print('Error: $error');
    print('Stack trace:');
    print(stack);
    print('==========================================');
    return true;
  };

  print('🔧 Inicializando sistema de inyección de dependencias...');
  await initializeDependencies();
  diagnosticDependencies();
  print('✅ Sistema de inyección configurado');

  print('🔧 Inicializando servicios de la aplicación...');
  await AppInitializationService.initialize();

  // ✅ NUEVO: Inicializar servicio de ciclo de vida para cancelación automática
  await AppLifecycleService().initialize();

  // ✅ NUEVO: Verificar sesión existente de conductor
  await _checkExistingDriverSession();

  print('✅ Servicios de la aplicación inicializados');

  print('🚀 Iniciando Joya Express con autenticación REAL y persistencia...');

  final apiClient = ApiClient();
  final remoteDataSource = AuthRemoteDataSource(apiClient: apiClient);
  final localDataSource = AuthLocalDataSource();

  final authRepository = AuthRepositoryImpl(
    apiClient: apiClient,
    remoteDataSource: remoteDataSource,
    localDataSource: localDataSource,
  );

  final authStateManager = AuthStateManager(
    localDataSource: localDataSource,
    remoteDataSource: remoteDataSource,
  );

  print('✅ Repositorio de autenticación y AuthStateManager configurados');

  final authViewModel = AuthViewModel(authRepository: authRepository);
  authViewModel.setAuthStateManager(authStateManager);

  try {
    await authStateManager.initialize();
    print('✅ AuthStateManager inicializado');

    if (authStateManager.isAuthenticated) {
      print(
        '🔐 Sesión válida encontrada, usuario: ${authStateManager.currentUser!.fullName}',
      );
    } else {
      print('🔐 No hay sesión válida persistida');
    }
  } catch (e, stackTrace) {
    print('⚠️ Error inicializando AuthStateManager: $e');
    print('Stack trace: $stackTrace');
  }

  try {
    await authViewModel.loadCurrentUser();
    print('✅ Usuario actual cargado');
  } catch (e, stackTrace) {
    print('⚠️ Error cargando usuario actual: $e');
    print('Stack trace: $stackTrace');
  }

  try {
    await authViewModel.initializeFromPersistedState();
    print('✅ Estado de flujo de autenticación inicializado');
  } catch (e, stackTrace) {
    print('⚠️ No hay estado previo de flujo de autenticación: $e');
    print('Stack trace: $stackTrace');
  }

  runApp(
    ProviderScope(
      child: legacy_provider.MultiProvider(
        providers: [
          legacy_provider.ChangeNotifierProvider.value(value: authViewModel),
          legacy_provider.ChangeNotifierProvider(create: (_) => MapViewModel()),
          legacy_provider.ChangeNotifierProvider(
            create: (_) => RideHistoryViewModel(),
          ),
          legacy_provider.ChangeNotifierProvider<DriverAuthViewModel>.value(
            value: sl<DriverAuthViewModel>(),
          ),
          legacy_provider.ChangeNotifierProvider<RideProviderLegacy>.value(
            value: sl<RideProviderLegacy>(),
          ),
          legacy_provider.ChangeNotifierProvider(
            create: (_) => PaymentMethodProvider(),
          ),
          legacy_provider.ChangeNotifierProvider<OfertasViewModel>.value(
            value: sl<OfertasViewModel>(),
          ),
        ],
        child: const MyApp(),
      ),
    ),
  );

  print('🎉 Joya Express iniciado correctamente');
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return AppLifecycleManager(
      child: MaterialApp(
        title: 'Joya Express',
        debugShowCheckedModeBanner: false,
        // Tema elegante oscuro con rojo vino - Configurado con FlexColorScheme
        theme: AppTheme.darkTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: ThemeMode.dark, // Forzar tema oscuro siempre
        home: const AuthStateChecker(),
        routes: AppRoutes.routes,
      ),
    );
  }
}

class AuthStateChecker extends StatefulWidget {
  const AuthStateChecker({super.key});

  @override
  State<AuthStateChecker> createState() => _AuthStateCheckerState();
}

class _AuthStateCheckerState extends State<AuthStateChecker> {
  @override
  void initState() {
    super.initState();
    _checkAuthState();
  }

  Future<void> _checkAuthState() async {
    await Future.delayed(const Duration(milliseconds: 1000));

    if (!mounted) return;

    try {
      // Limpiar tokens expirados antes de verificar sesiones
      await SessionService.cleanExpiredTokens();

      // Verificar tipo de usuario guardado
      final userType = await SessionService.getUserType();
      print('🔍 AuthStateChecker - Tipo de usuario guardado: $userType');

      // Obtener ViewModels
      final authViewModel = legacy_provider.Provider.of<AuthViewModel>(
        context,
        listen: false,
      );

      String targetRoute = AppRoutes.welcome;

      if (userType == 'driver') {
        // Verificar sesión de conductor
        final driverSession = await SessionService.getDriverSession();

        if (driverSession != null) {
          print('🚗 AuthStateChecker - Sesión de conductor válida encontrada');

          // Conectar automáticamente al WebSocket
          final connectionManager = ConnectionManager();
          await connectionManager.switchToDriver(
            driverSession['conductorId'],
            driverSession['accessToken'],
          );

          targetRoute = AppRoutes.driverHome;
          print(
            '🔐 AuthStateChecker - Redirigiendo a: $targetRoute (conductor)',
          );
        } else {
          print('❌ AuthStateChecker - No hay sesión válida de conductor');
          await SessionService.setUserType('passenger');
          targetRoute = AppRoutes.welcome;
        }
      } else if (userType == 'passenger') {
        // Verificar sesión de pasajero
        bool hasPassengerSession = false;
        try {
          hasPassengerSession = await authViewModel.hasValidPersistedSession();
          print(
            '🚶 AuthStateChecker - Sesión de pasajero: $hasPassengerSession',
          );

          if (hasPassengerSession) {
            // Conectar automáticamente como pasajero
            final connectionManager = ConnectionManager();
            await connectionManager.switchToPassenger();

            targetRoute = AppRoutes.home;
            print(
              '🔐 AuthStateChecker - Redirigiendo a: $targetRoute (pasajero)',
            );
          } else {
            targetRoute = AppRoutes.welcome;
          }
        } catch (e) {
          print(
            '❌ AuthStateChecker - Error verificando sesión de pasajero: $e',
          );
          targetRoute = AppRoutes.welcome;
        }
      } else {
        // Sin tipo específico, verificar ambos
        print(
          '🔍 AuthStateChecker - Sin tipo específico, verificando ambos...',
        );

        // Verificar conductor primero
        final driverSession = await SessionService.getDriverSession();
        if (driverSession != null) {
          print('🚗 AuthStateChecker - Sesión de conductor encontrada');
          await SessionService.setUserType('driver');

          // Conectar automáticamente al WebSocket
          final connectionManager = ConnectionManager();
          await connectionManager.switchToDriver(
            driverSession['conductorId'],
            driverSession['accessToken'],
          );

          targetRoute = AppRoutes.driverHome;
          print(
            '🔐 AuthStateChecker - Redirigiendo a: $targetRoute (conductor detectado)',
          );
        } else {
          // Verificar pasajero
          final hasPassengerSession =
              await authViewModel.hasValidPersistedSession();
          if (hasPassengerSession || authViewModel.isAuthenticated) {
            await SessionService.setUserType('passenger');

            // Conectar automáticamente como pasajero
            final connectionManager = ConnectionManager();
            await connectionManager.switchToPassenger();

            targetRoute = AppRoutes.home;
            print(
              '🔐 AuthStateChecker - Redirigiendo a: $targetRoute (pasajero detectado)',
            );
          }
        }
      }

      if (!mounted) return;

      // Navegar a la ruta correspondiente
      Navigator.of(context).pushReplacementNamed(targetRoute);
    } catch (e) {
      print('❌ AuthStateChecker - Error general: $e');
      if (mounted) {
        Navigator.of(context).pushReplacementNamed(AppRoutes.welcome);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.red.shade50,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                color: Colors.red,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.red.withOpacity(0.3),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: const Icon(
                Icons.local_taxi,
                color: Colors.white,
                size: 60,
              ),
            ),
            const SizedBox(height: 30),
            const Text(
              'Joya Express',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: Colors.red,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Verificando sesión...',
              style: TextStyle(fontSize: 16, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 40),
            const SizedBox(
              width: 40,
              height: 40,
              child: CircularProgressIndicator(
                strokeWidth: 3,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.red),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Cargando...',
              style: TextStyle(fontSize: 14, color: Colors.grey.shade500),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> _checkExistingDriverSession() async {
  try {
    print('🔍 [Main] Verificando sesión existente de conductor...');

    final driverDataSource = sl<DriverRemoteDataSource>();
    final hasSession = await driverDataSource.checkExistingSession();

    if (hasSession) {
      print('✅ [Main] Sesión de conductor restaurada exitosamente');
      try {
        await sl<DriverAuthViewModel>().loadDriverFromLocal();
      } catch (e) {
        print('❌ [Main] Error cargando perfil local del conductor: $e');
      }
    } else {
      print('📱 [Main] No hay sesión de conductor, iniciando como pasajero');
    }
  } catch (e) {
    print('❌ [Main] Error verificando sesión de conductor: $e');
  }
}
