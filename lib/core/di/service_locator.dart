// lib/core/di/service_locator.dart
import 'package:get_it/get_it.dart';
import 'package:dio/dio.dart';
import 'package:joya_express/core/config/app_config.dart';
import 'package:joya_express/core/network/api_client.dart';
import 'package:joya_express/core/network/api_endpoints.dart';
import 'package:joya_express/core/network/auth_interceptor.dart';
import 'package:joya_express/data/datasources/driver_local_datasource.dart';
import 'package:joya_express/data/datasources/driver_remote_datasource.dart';
import 'package:joya_express/data/datasources/oferta_viaje_remote_datasource.dart';
import 'package:joya_express/data/repositories_impl/driver_repository_impl.dart';
import 'package:joya_express/data/services/file_upload_service.dart';
import 'package:joya_express/data/services/simple_image_upload_service.dart';
import 'package:joya_express/data/services/websocket_service.dart';
import 'package:joya_express/data/services/persistent_websocket_service.dart';
import 'package:joya_express/data/services/auth_refresh_service.dart'; // ✅ NUEVO IMPORT
import 'package:joya_express/domain/repositories/driver_repository.dart';
import 'package:joya_express/presentation/modules/auth/Driver/viewmodels/driver_auth_viewmodel.dart';
import 'package:joya_express/data/datasources/ride_remote_datasource.dart';
import 'package:joya_express/data/repositories_impl/ride_repository_impl.dart';
import 'package:joya_express/domain/repositories/ride_repository.dart';
import 'package:joya_express/domain/usecases/create_ride_request_usecase.dart';
import 'package:joya_express/domain/usecases/cancel_and_delete_active_search_usecase.dart';
import 'package:joya_express/domain/usecases/cancel_ride_request_usecase.dart';
import 'package:joya_express/domain/usecases/accept_original_price_usecase.dart';
// TODO: Temporal - Comentado mientras se resuelve el problema del import
// import 'package:joya_express/domain/usecases/create_driver_offer_usecase.dart';
import 'package:joya_express/presentation/providers/ride_provider_legacy.dart';
import 'package:joya_express/data/repositories/oferta_viaje_repository_impl.dart';
import 'package:joya_express/domain/repositories/oferta_viaje_repository.dart';
import 'package:joya_express/domain/usecases/obtener_ofertas_usecase.dart';
import 'package:joya_express/presentation/modules/home/viewmodels/ofertas_viewmodel.dart';
import 'package:shared_preferences/shared_preferences.dart';

/**
 * Inyectar dependencias usando GetIt()
 */
final GetIt sl = GetIt.instance;

Future<void> initializeDependencies() async {
  print('=== INICIALIZANDO DEPENDENCIAS ===');

  // 1. Configurar Dio
  _setupDio();

  // 2. Configurar servicios
  _setupServices();

  // 3. Configurar repositorios
  _setupRepositories();

  // 4. Configurar ViewModels
  _setupViewModels();

  print('=== DEPENDENCIAS INICIALIZADAS ===');
}

void _setupDio() {
  print('Configurando Dio...');

  // Usar la configuración desde AppConfig
  final baseUrl = AppConfig.baseUrl;
  print('Base URL desde AppConfig: "$baseUrl"');

  // Crear instancia de Dio con configuración completa
  final dio = Dio(
    BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: AppConfig.connectTimeout,
      receiveTimeout: AppConfig.receiveTimeout,
      sendTimeout: AppConfig.sendTimeout,
      headers: ApiEndpoints.baseHeaders,
    ),
  );

  // Agregar interceptor de autenticación (debe ir antes del LogInterceptor)
  dio.interceptors.add(AuthInterceptor(dio));

  // Agregar interceptor para debugging
  dio.interceptors.add(
    LogInterceptor(
      requestBody: true,
      responseBody: true,
      requestHeader: true,
      responseHeader: true,
      error: true,
      logPrint: (object) => print('DIO: $object'),
    ),
  );

  print('Dio configurado con URL: "${dio.options.baseUrl}"');

  // Registrar como singleton
  sl.registerSingleton<Dio>(dio);
}

void _setupServices() {
  print('Configurando servicios...');

  // SharedPreferences ya debe estar registrado en main.dart
  // No necesitamos registrarlo aquí

  // Registrar ApiClient primero
  sl.registerLazySingleton<ApiClient>(() {
    print('🔧 Creando ApiClient...');
    final apiClient = ApiClient();
    print('✅ ApiClient creado correctamente');
    return apiClient;
  });

  // Luego las data sources
  sl.registerLazySingleton<DriverRemoteDataSource>(() {
    print('🔧 Creando DriverRemoteDataSource...');
    final dataSource = DriverRemoteDataSource(apiClient: sl<ApiClient>());
    print('✅ DriverRemoteDataSource creado correctamente');
    return dataSource;
  });

  sl.registerLazySingleton<DriverLocalDataSource>(
    () => DriverLocalDataSource(),
  );

  // Registrar RideRemoteDataSource
  sl.registerLazySingleton<RideRemoteDataSource>(() {
    print('🔧 Creando RideRemoteDataSource...');
    final dataSource = RideRemoteDataSource(apiClient: sl<ApiClient>());
    print('✅ RideRemoteDataSource creado correctamente');
    return dataSource;
  });

  // Registrar OfertaViajeRemoteDataSource
  sl.registerLazySingleton<OfertaViajeRemoteDataSource>(
    () => OfertaViajeRemoteDataSourceImpl(sl<ApiClient>()),
  );

  // FileUploadService
  sl.registerLazySingleton<FileUploadService>(() {
    final service = FileUploadService(sl<Dio>());
    print(
      'FileUploadService creado con Dio base URL: ${sl<Dio>().options.baseUrl}',
    );
    return service;
  });

  // SimpleImageUploadService - Nuevo servicio simple para S3
  sl.registerLazySingleton<SimpleImageUploadService>(() {
    final service = SimpleImageUploadService(sl<Dio>());
    print('SimpleImageUploadService creado para S3');
    return service;
  });

  // WebSocketService
  sl.registerLazySingleton<WebSocketService>(() {
    final service = WebSocketService();
    print('✅ WebSocketService registrado en GetIt');
    return service;
  });

  // PersistentWebSocketService
  sl.registerLazySingleton<PersistentWebSocketService>(() {
    final service = PersistentWebSocketService(sl<WebSocketService>());
    print('✅ PersistentWebSocketService registrado en GetIt');
    return service;
  });

  // ✅ NUEVO: AuthRefreshService
  sl.registerLazySingleton<AuthRefreshService>(() {
    final service = AuthRefreshService.instance;
    print('✅ AuthRefreshService registrado en GetIt');
    return service;
  });
}

void _setupRepositories() {
  print('Configurando repositorios...');

  // DriverRepository
  sl.registerLazySingleton<DriverRepository>(
    () => DriverRepositoryImpl(
      sl<Dio>(),
      remote: sl<DriverRemoteDataSource>(),
      local: sl<DriverLocalDataSource>(),
      fileUploadService: sl<FileUploadService>(),
    ),
  );

  // RideRepository
  sl.registerLazySingleton<RideRepository>(
    () => RideRepositoryImpl(remoteDataSource: sl<RideRemoteDataSource>()),
  );

  // Repositories
  sl.registerLazySingleton<OfertaViajeRepository>(
    () => OfertaViajeRepositoryImpl(
      remoteDataSource: sl<OfertaViajeRemoteDataSource>(),
      prefs: sl<SharedPreferences>(),
    ),
  );
}

void _setupViewModels() {
  print('Configurando ViewModels...');

  // DriverAuthViewModel
  sl.registerLazySingleton<DriverAuthViewModel>(
    () => DriverAuthViewModel(sl<DriverRepository>(), sl<FileUploadService>()),
  );

  // Registrar el caso de uso de Ride
  sl.registerLazySingleton<CreateRideRequestUseCase>(
    () => CreateRideRequestUseCase(sl<RideRepository>()),
  );

  // Registrar el caso de uso para cancelar búsqueda activa
  sl.registerLazySingleton<CancelAndDeleteActiveSearchUseCase>(
    () => CancelAndDeleteActiveSearchUseCase(sl<RideRepository>()),
  );

  sl.registerLazySingleton<CancelRideRequestUseCase>(
    () => CancelRideRequestUseCase(sl<RideRepository>()),
  );

  // Registrar el caso de uso para aceptar precio original
  sl.registerLazySingleton<AcceptOriginalPriceUseCase>(
    () => AcceptOriginalPriceUseCase(sl<RideRepository>()),
  );

  // TODO: Temporal - Comentado mientras se resuelve el problema del import
  // // Registrar el caso de uso para crear oferta del conductor
  // sl.registerLazySingleton<CreateDriverOfferUseCase>(
  //   () => CreateDriverOfferUseCase(sl<RideRepository>()),
  // );

  // Registrar provider (depende de use cases)
  sl.registerFactory<RideProviderLegacy>(
    () => RideProviderLegacy(
      sl<CreateRideRequestUseCase>(),
      sl<CancelAndDeleteActiveSearchUseCase>(),
      sl<CancelRideRequestUseCase>(),
    ),
  );

  print('✅ Use cases y provider registrados');

  // UseCases
  sl.registerLazySingleton<ObtenerOfertasUseCase>(
    () => ObtenerOfertasUseCase(repository: sl<OfertaViajeRepository>()),
  );
  // ViewModels
  sl.registerFactory<OfertasViewModel>(
    () => OfertasViewModel(obtenerOfertasUseCase: sl<ObtenerOfertasUseCase>()),
  );
}

// Función para hacer diagnóstico completo
void diagnosticDependencies() {
  print('\n=== DIAGNÓSTICO DE DEPENDENCIAS ===');

  try {
    final dio = sl<Dio>();
    print('✅ Dio registrado correctamente');
    print('   Base URL: "${dio.options.baseUrl}"');
    print('   Headers: ${dio.options.headers}');

    final fileService = sl<FileUploadService>();
    print('✅ FileUploadService registrado correctamente');

    final webSocketService = sl<WebSocketService>();
    print('✅ WebSocketService registrado correctamente');

    final driverRepository = sl<DriverRepository>();
    print('✅ DriverRepository registrado correctamente');

    final driverViewModel = sl<DriverAuthViewModel>();
    print('✅ DriverAuthViewModel registrado correctamente');

    // Diagnóstico del módulo de viajes
    final rideDataSource = sl<RideRemoteDataSource>();
    print('✅ RideRemoteDataSource registrado correctamente');

    final rideRepository = sl<RideRepository>();
    print('✅ RideRepository registrado correctamente');

    final rideUseCase = sl<CreateRideRequestUseCase>();
    print('✅ CreateRideRequestUseCase registrado correctamente');

    final rideProvider = sl<RideProviderLegacy>();
    print('✅ RideProviderLegacy registrado correctamente');

    // Ofertas de Viaje
    final ofertaViajeDataSource = sl<OfertaViajeRemoteDataSource>();
    print('✅ OfertaViajeRemoteDataSource registrado correctamente');

    final ofertaViajeRepository = sl<OfertaViajeRepository>();
    print('✅ OfertaViajeRepository registrado correctamente');

    final obtenerOfertasUseCase = sl<ObtenerOfertasUseCase>();
    print('✅ ObtenerOfertasUseCase registrado correctamente');

    final ofertasViewModel = sl<OfertasViewModel>();
    print('✅ OfertasViewModel registrado correctamente');
  } catch (e) {
    print('❌ Error en diagnóstico: $e');
  }

  print('=== FIN DIAGNÓSTICO ===\n');
}
