import 'package:flutter/material.dart';
import 'package:joya_express/shared/widgets/notification_service.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:joya_express/data/models/ride_request_model.dart';
import 'package:joya_express/domain/usecases/accept_original_price_usecase.dart';
import 'package:joya_express/domain/repositories/ride_repository.dart';
import 'package:joya_express/presentation/modules/auth/Driver/widgets/passenger_info_card.dart';
import 'package:get_it/get_it.dart';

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

  Position? _currentPosition;
  bool _isLoadingLocation = true;
  bool _isSendingOffer = false;
  double _currentOfferPrice = 0.0;

  // Datos del viaje - Usar valores por defecto para evitar LateInitializationError
  String _rideId = '';
  double _pickupLat = 0.0;
  double _pickupLng = 0.0;
  double _destinationLat = 0.0;
  double _destinationLng = 0.0;
  String _pickupAddress = 'Dirección de recogida';
  String _destinationAddress = 'Dirección de destino';
  double _suggestedPrice = 0.0;
  double? _distanciaAlPasajero;
  int? _tiempoEstimado;

  @override
  void initState() {
    super.initState();
    _extractRequestData();
    _getCurrentLocation();
    _initializePriceController();
  }

  @override
  void dispose() {
    _priceController.dispose();
    super.dispose();
  }

  /// Extrae los datos del request
  void _extractRequestData() {
    print('🔍 DEBUG: ===== INICIANDO EXTRACCIÓN DE DATOS =====');
    print('🔍 DEBUG: Request completo: ${widget.request}');
    print('🔍 DEBUG: Tipo de request: ${widget.request.runtimeType}');

    // ✅ PRIMERA PRIORIDAD: Si es un RideRequestModel (datos del Provider/Stream), usar directamente
    if (widget.request is RideRequestModel) {
      final request = widget.request as RideRequestModel;
      _rideId = request.id ?? '';
      print('✅ DEBUG: Es RideRequestModel, ID extraído: "$_rideId"');

      if (_rideId.isNotEmpty) {
        _pickupLat = request.origenLat;
        _pickupLng = request.origenLng;
        _destinationLat = request.destinoLat;
        _destinationLng = request.destinoLng;
        _pickupAddress = request.origenDireccion ?? 'Dirección de recogida';
        _destinationAddress =
            request.destinoDireccion ?? 'Dirección de destino';
        _suggestedPrice = request.precioSugerido ?? 0.0;
        _distanciaAlPasajero = request.distanciaKm;
        _tiempoEstimado = request.tiempoEstimadoMinutos;

        print('🗺️ DEBUG: Datos extraídos de RideRequestModel:');
        print('   ID: $_rideId');
        print('   Pickup: $_pickupLat, $_pickupLng');
        print('   Destination: $_destinationLat, $_destinationLng');
        print('   Price: $_suggestedPrice');
        print('   Addresses: $_pickupAddress -> $_destinationAddress');

        _validateFinalData();
        print('🔍 DEBUG: ===== EXTRACCIÓN COMPLETADA - RIDEMODEL =====');
        return;
      }
    }

    // ✅ SEGUNDA PRIORIDAD: Si es un Map (datos directos del WebSocket), extraer el ID inmediatamente
    if (widget.request is Map<String, dynamic>) {
      final requestMap = widget.request as Map<String, dynamic>;
      print(
        '🔍 DEBUG: Es un Map, claves disponibles: ${requestMap.keys.toList()}',
      );

      // ✅ Debug específico para viaje_id
      print('🔍 DEBUG: Valor de viaje_id: "${requestMap['viaje_id']}"');
      print(
        '🔍 DEBUG: Tipo de viaje_id: ${requestMap['viaje_id'].runtimeType}',
      );

      // ✅ EXTRAER ID DIRECTAMENTE DEL WEBSOCKET (más confiable)
      final directId = _extractIdFromMap(requestMap);
      print('🔍 DEBUG: ID extraído por _extractIdFromMap: "$directId"');

      if (directId.isNotEmpty) {
        _rideId = directId;
        print('✅ DEBUG: ID asignado a _rideId: "$_rideId"');
        _extractDataFromMap(requestMap);
        _validateFinalData();
        print('🔍 DEBUG: ===== EXTRACCIÓN COMPLETADA - MÉTODO 1 =====');
        return;
      } else {
        print(
          '🚨 DEBUG: directId está vacío, continuando con otros métodos...',
        );
      }

      print('🔍 DEBUG: JSON completo desglosado:');
      requestMap.forEach((key, value) {
        print('   $key: $value (tipo: ${value.runtimeType})');
      });
    }

    // ✅ TERCERA PRIORIDAD: Si es un RideRequestModel, usar sus datos (fallback)
    if (widget.request is RideRequestModel) {
      final request = widget.request as RideRequestModel;
      _rideId = request.id ?? '';
      print('🔍 DEBUG: ID extraído del RideRequestModel: "$_rideId"');

      if (_rideId.isNotEmpty) {
        _pickupLat = request.origenLat;
        _pickupLng = request.origenLng;
        _destinationLat = request.destinoLat;
        _destinationLng = request.destinoLng;
        _pickupAddress = request.origenDireccion ?? 'Dirección de recogida';
        _destinationAddress =
            request.destinoDireccion ?? 'Dirección de destino';
        _suggestedPrice = request.precioSugerido ?? 0.0;
        _distanciaAlPasajero = request.distanciaKm;
        _tiempoEstimado = request.tiempoEstimadoMinutos;
        _validateFinalData();
        return;
      }
    }

    // ✅ CUARTA PRIORIDAD: Intentar convertir Map a RideRequestModel
    if (widget.request is Map<String, dynamic>) {
      print('🔍 DEBUG: Convirtiendo Map a RideRequestModel...');

      try {
        // Intentar crear un RideRequestModel desde el Map
        final rideModel = RideRequestModel.fromJson(
          widget.request as Map<String, dynamic>,
        );

        _rideId = rideModel.id ?? '';
        print(
          '🔍 DEBUG: ID extraído del RideRequestModel convertido: "$_rideId"',
        );

        if (_rideId.isNotEmpty) {
          // Si el modelo se creó correctamente, usar sus datos
          _pickupLat = rideModel.origenLat;
          _pickupLng = rideModel.origenLng;
          _destinationLat = rideModel.destinoLat;
          _destinationLng = rideModel.destinoLng;
          _pickupAddress = rideModel.origenDireccion ?? 'Dirección de recogida';
          _destinationAddress =
              rideModel.destinoDireccion ?? 'Dirección de destino';
          _suggestedPrice = rideModel.precioSugerido ?? 0.0;
          _distanciaAlPasajero = rideModel.distanciaKm;
          _tiempoEstimado = rideModel.tiempoEstimadoMinutos;
          _validateFinalData();
          return;
        }
      } catch (e) {
        print('🚨 ERROR: No se pudo convertir Map a RideRequestModel: $e');
      }
    }

    // ✅ CUARTA PRIORIDAD: Extraer manualmente del Map si todo lo anterior falla
    if (widget.request is Map<String, dynamic>) {
      final requestMap = widget.request as Map<String, dynamic>;

      // ✅ Intentar extraer ID de múltiples campos posibles
      final possibleIds = [
        requestMap['viaje_id'],
        requestMap['id'],
        requestMap['rideId'],
        requestMap['ride_id'],
        requestMap['_id'],
      ];

      print('🔍 DEBUG: IDs encontrados en fallback:');
      possibleIds.asMap().forEach((index, id) {
        final keys = ['viaje_id', 'id', 'rideId', 'ride_id', '_id'];
        print('   ${keys[index]}: $id');
      });

      // Usar el primer ID válido encontrado
      _rideId =
          possibleIds
              .firstWhere(
                (id) => id != null && id.toString().trim().isNotEmpty,
                orElse: () => '',
              )
              ?.toString() ??
          '';

      print(
        '🔍 DEBUG: ID final extraído en fallback: "$_rideId" (length: ${_rideId.length})',
      );

      if (_rideId.isEmpty) {
        print('🚨 ERROR: No se pudo extraer un ID válido del request');
        print('🚨 DEBUG: Request completo para análisis:');
        requestMap.forEach((key, value) {
          print('   $key: $value');
        });

        // ✅ AÚN EXTRAER LOS OTROS DATOS PARA MOSTRAR LA INFO, pero deshabilitar acciones
        _extractDataWithoutId();

        // Mostrar error inmediatamente al usuario
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _showMessage(
            'Error: No se pudo obtener el ID del viaje. No se podrán realizar ofertas.',
            isError: true,
          );
        });
        return;
      }

      // ✅ CORRECCIÓN: El WebSocket envía estructura plana, no anidada
      // Priorizar estructura plana que es lo que realmente llega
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

      // Direcciones también en estructura plana
      _pickupAddress =
          _getProperty(['origen_direccion', 'origenDireccion']) ??
          _getNestedProperty(['origen'], 'direccion') ??
          'Dirección de recogida';
      _destinationAddress =
          _getProperty(['destino_direccion', 'destinoDireccion']) ??
          _getNestedProperty(['destino'], 'direccion') ??
          'Dirección de destino';

      _suggestedPrice = _getDoubleProperty(['precio_sugerido']) ?? 0.0;
      _distanciaAlPasajero = _getDoubleProperty(['distancia_km']);
      _tiempoEstimado = _getIntProperty(['tiempo_estimado']);

      print('🗺️ DEBUG: Datos extraídos en fallback:');
      print('   ID: $_rideId');
      print('   Pickup: $_pickupLat, $_pickupLng');
      print('   Destination: $_destinationLat, $_destinationLng');
      print('   Price: $_suggestedPrice');
      print('   Addresses: $_pickupAddress -> $_destinationAddress');
    }

    _validateFinalData();
  }

  /// Extrae datos cuando no hay ID válido
  void _extractDataWithoutId() {
    print('⚠️ DEBUG: Extrayendo datos sin ID válido...');

    if (widget.request is Map<String, dynamic>) {
      final data = widget.request as Map<String, dynamic>;

      _pickupLat = _parseDouble(data['origen_lat']) ?? 0.0;
      _pickupLng = _parseDouble(data['origen_lng']) ?? 0.0;
      _destinationLat = _parseDouble(data['destino_lat']) ?? 0.0;
      _destinationLng = _parseDouble(data['destino_lng']) ?? 0.0;
      _pickupAddress = data['origen_direccion'] ?? 'Dirección de recogida';
      _destinationAddress = data['destino_direccion'] ?? 'Dirección de destino';
      _suggestedPrice = _parseDouble(data['precio_sugerido']) ?? 0.0;
      _distanciaAlPasajero = _parseDouble(data['distancia_km']);
      _tiempoEstimado = _parseInt(data['tiempo_estimado']);

      // Inicializar el precio sugerido en el controlador
      _currentOfferPrice = _suggestedPrice;
      _priceController.text = _suggestedPrice.toStringAsFixed(0);
    }
  }

  /// Obtiene la ubicación actual del conductor
  Future<void> _getCurrentLocation() async {
    try {
      _currentPosition = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      setState(() {
        _isLoadingLocation = false;
      });
    } catch (e) {
      setState(() {
        _isLoadingLocation = false;
      });

      // Si no se puede obtener la ubicación, usar una por defecto
      _currentPosition = Position(
        latitude: -12.0464,
        longitude: -77.0428,
        timestamp: DateTime.now(),
        accuracy: 0,
        altitude: 0,
        altitudeAccuracy: 0,
        heading: 0,
        headingAccuracy: 0,
        speed: 0,
        speedAccuracy: 0,
      );
    }

    // Calcular distancia al pasajero si tenemos coordenadas
    if (_currentPosition != null && _pickupLat != 0.0 && _pickupLng != 0.0) {
      final distance = Geolocator.distanceBetween(
        _currentPosition!.latitude,
        _currentPosition!.longitude,
        _pickupLat,
        _pickupLng,
      );

      if (_distanciaAlPasajero == null) {
        _distanciaAlPasajero = distance / 1000; // Convertir a km
      }

      // Calcular tiempo estimado aproximado (promedio 30 km/h)
      if (_tiempoEstimado == null) {
        _tiempoEstimado = ((distance / 1000) / 30 * 60).round(); // minutos
      }
    }

    // Centrar el mapa en el área que incluye todas las ubicaciones
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _centerMap();
    });
  }

  /// Centra el mapa para mostrar todas las ubicaciones
  void _centerMap() {
    if (_pickupLat == 0.0 || _pickupLng == 0.0) return;

    List<LatLng> points = [LatLng(_pickupLat, _pickupLng)];

    if (_destinationLat != 0.0 && _destinationLng != 0.0) {
      points.add(LatLng(_destinationLat, _destinationLng));
    }

    if (_currentPosition != null) {
      points.add(
        LatLng(_currentPosition!.latitude, _currentPosition!.longitude),
      );
    }

    if (points.length == 1) {
      _mapController.move(points.first, 15.0);
    } else {
      // Calcular los límites para incluir todos los puntos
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

      LatLng southwest = LatLng(minLat, minLng);
      LatLng northeast = LatLng(maxLat, maxLng);

      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: LatLngBounds(southwest, northeast),
          padding: const EdgeInsets.all(50),
        ),
      );
    }
  }

  /// Calcula información de distancia y tiempo
  String _calculateDistanceInfo() {
    print('🔍 DEBUG: Calculando info de distancia...');

    final distance = _distanciaAlPasajero;
    final tiempo = _tiempoEstimado;
    print('🔍 DEBUG: Distancia: $distance km, Tiempo: $tiempo min');
    print(
      '🔍 DEBUG: Posición actual: ${_currentPosition?.latitude}, ${_currentPosition?.longitude}',
    );
    print('🔍 DEBUG: Pickup: $_pickupLat, $_pickupLng');

    if (distance != null && tiempo != null) {
      return '${distance.toStringAsFixed(1)} km • ${tiempo} min';
    } else if (distance != null) {
      return '${distance.toStringAsFixed(1)} km';
    } else if (tiempo != null) {
      return '${tiempo} min';
    }

    return 'Calculando...';
  }

  /// Inicializa el controlador de precio con el precio sugerido
  void _initializePriceController() {
    final price = double.tryParse(_priceController.text) ?? _suggestedPrice;
    setState(() {
      _currentOfferPrice = price;
    });
    _priceController.text = _suggestedPrice.toStringAsFixed(0);
  }

  /// Maneja cambios en el precio de la oferta
  void _onPriceChanged(String value) {
    final price = double.tryParse(value) ?? _suggestedPrice;
    setState(() {
      _currentOfferPrice = price;
    });
  }

  /// Acepta el precio original del viaje
  Future<void> _acceptOriginalPrice() async {
    print('�🟢🟢 FUNCIÓN _acceptOriginalPrice INICIADA 🟢🟢🟢');
    print('�🔍 DEBUG: ===== INICIANDO ACEPTACIÓN DE PRECIO ORIGINAL =====');
    print('🔍 DEBUG: ID del viaje actual: "$_rideId"');
    print('🔍 DEBUG: Longitud del ID: ${_rideId.length}');
    print('🔍 DEBUG: ¿ID está vacío?: ${_rideId.isEmpty}');
    print('🔍 DEBUG: Request original: ${widget.request}');

    if (_rideId.isEmpty) {
      print('🚨 ERROR: ID del viaje está vacío');
      print('🔍 DEBUG: Re-intentando extraer ID del request...');

      // Re-intentar extraer datos una vez más
      _extractRequestData();

      if (_rideId.isEmpty) {
        print('🚨 ERROR FINAL: ID sigue vacío después de re-extracción');
        _showMessage(
          'Error: ID de viaje no válido. No se puede aceptar el precio.',
          isError: true,
        );
        return;
      } else {
        print('✅ DEBUG: ID extraído en segundo intento: "$_rideId"');
      }
    }

    setState(() {
      _isSendingOffer = true;
    });

    try {
      print('🔍 DEBUG: Intentando obtener AcceptOriginalPriceUseCase...');

      // Verificar si el servicio está registrado
      if (!GetIt.instance.isRegistered<AcceptOriginalPriceUseCase>()) {
        print(
          '🚨 ERROR: AcceptOriginalPriceUseCase NO está registrado en GetIt',
        );
        throw Exception('AcceptOriginalPriceUseCase no está registrado');
      }

      final useCase = GetIt.instance<AcceptOriginalPriceUseCase>();
      print('✅ DEBUG: AcceptOriginalPriceUseCase obtenido exitosamente');

      print('🔍 DEBUG: Llamando useCase.call con rideId: "$_rideId"');
      await useCase.call(
        rideId: _rideId,
        mensaje: 'Precio original aceptado desde app móvil',
      );

      print('✅ DEBUG: UseCase ejecutado exitosamente');

      if (mounted) {
        _showMessage('Precio original aceptado exitosamente');
        Navigator.pop(context);
      }
    } catch (e) {
      print('🚨 ERROR en _acceptOriginalPrice: $e');
      print('🚨 ERROR Stack trace: ${e.toString()}');

      setState(() {
        _isSendingOffer = false;
      });
      _showMessage('Error al aceptar precio: $e', isError: true);
    }
  }

  /// Crea una nueva oferta con precio personalizado
  Future<void> _createOffer() async {
    print('�🔴🔴 FUNCIÓN _createOffer INICIADA 🔴🔴🔴');
    print('�🔍 DEBUG: Intentando crear oferta...');
    print('🔍 DEBUG: ID del viaje: "$_rideId"');
    print('🔍 DEBUG: Longitud del ID: ${_rideId.length}');

    if (_rideId.isEmpty) {
      print('🚨 ERROR: ID del viaje está vacío');
      _showMessage(
        'Error: ID de viaje no válido. No se puede crear oferta.',
        isError: true,
      );
      return;
    }

    if (_currentOfferPrice <= 0) {
      _showMessage(
        'Por favor ingresa un precio válido para tu oferta',
        isError: true,
      );
      return;
    }

    setState(() {
      _isSendingOffer = true;
    });

    try {
      // TODO: Temporal - Usar repositorio directamente hasta resolver el problema del caso de uso
      final repository = GetIt.instance<RideRepository>();
      await repository.makeDriverOffer(
        rideId: _rideId,
        tarifaPropuesta: _currentOfferPrice,
        mensaje:
            'Oferta desde app móvil: S/ ${_currentOfferPrice.toStringAsFixed(2)}',
      );

      if (mounted) {
        _showMessage('Oferta enviada exitosamente');
        Navigator.pop(context);
      }
    } catch (e) {
      setState(() {
        _isSendingOffer = false;
      });
      _showMessage('Error al enviar oferta: $e', isError: true);
    }
  }

  /// Muestra un mensaje al usuario
  void _showMessage(String message, {bool isError = false}) {
    if (isError) {
      NotificationService.showError(message);
    } else {
      NotificationService.showSuccess(message);
    }
  }

  /// Extrae el ID directamente del Map del WebSocket (más confiable)
  String _extractIdFromMap(Map<String, dynamic> data) {
    print('🔍 DEBUG: ===== EXTRAYENDO ID DEL MAP =====');

    final possibleIds = [
      'viaje_id', // ✅ PRIORIDAD: Backend envía "viaje_id"
      'id',
      'rideId',
      'ride_id',
      '_id',
    ];

    for (var key in possibleIds) {
      final value = data[key];
      print(
        '🔍 DEBUG: Verificando clave "$key": valor="$value", tipo=${value.runtimeType}',
      );

      if (value != null && value.toString().trim().isNotEmpty) {
        final idString = value.toString();
        print('✅ DEBUG: ID ENCONTRADO! Clave="$key", Valor="$idString"');
        return idString;
      }
    }

    print('🚨 DEBUG: NO SE ENCONTRÓ ID VÁLIDO EN NINGUNA CLAVE');
    print('🔍 DEBUG: Claves disponibles en el Map: ${data.keys.toList()}');
    print('🔍 DEBUG: ===== FIN EXTRACCIÓN ID =====');
    return '';
  }

  /// Extrae todos los datos del Map del WebSocket
  void _extractDataFromMap(Map<String, dynamic> data) {
    print('🔍 DEBUG: Extrayendo datos del Map del WebSocket...');

    // ✅ Coordenadas - priorizar estructura anidada del backend
    if (data['origen'] != null && data['origen'] is Map<String, dynamic>) {
      final origen = data['origen'] as Map<String, dynamic>;
      _pickupLat = _parseDouble(origen['lat']) ?? 0.0;
      _pickupLng = _parseDouble(origen['lng']) ?? 0.0;
      _pickupAddress = origen['direccion'] ?? 'Dirección de recogida';
    } else {
      // Fallback a estructura plana
      _pickupLat = _parseDouble(data['origen_lat']) ?? 0.0;
      _pickupLng = _parseDouble(data['origen_lng']) ?? 0.0;
      _pickupAddress = data['origen_direccion'] ?? 'Dirección de recogida';
    }

    if (data['destino'] != null && data['destino'] is Map<String, dynamic>) {
      final destino = data['destino'] as Map<String, dynamic>;
      _destinationLat = _parseDouble(destino['lat']) ?? 0.0;
      _destinationLng = _parseDouble(destino['lng']) ?? 0.0;
      _destinationAddress = destino['direccion'] ?? 'Dirección de destino';
    } else {
      // Fallback a estructura plana
      _destinationLat = _parseDouble(data['destino_lat']) ?? 0.0;
      _destinationLng = _parseDouble(data['destino_lng']) ?? 0.0;
      _destinationAddress = data['destino_direccion'] ?? 'Dirección de destino';
    }

    _suggestedPrice = _parseDouble(data['precio_sugerido']) ?? 0.0;
    _distanciaAlPasajero = _parseDouble(data['distancia_km']);
    _tiempoEstimado = _parseInt(data['tiempo_estimado']);

    print('🗺️ DEBUG: Datos extraídos del Map:');
    print('   ID: $_rideId');
    print('   Pickup: $_pickupLat, $_pickupLng');
    print('   Destination: $_destinationLat, $_destinationLng');
    print('   Price: $_suggestedPrice');
  }

  /// Valida que todos los datos necesarios estén presentes
  void _validateFinalData() {
    if (_rideId.isEmpty) {
      print('🚨 CRÍTICO: ID del viaje sigue vacío después de la extracción');
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _showMessage(
          'Error crítico: No se pudo obtener el ID del viaje. No se podrán realizar ofertas.',
          isError: true,
        );
      });
    } else {
      print('✅ SUCCESS: ID del viaje extraído exitosamente: "$_rideId"');
    }

    print('✅ Validación final - Datos extraídos exitosamente');
  }

  /// Parsea un valor a double de forma segura
  double? _parseDouble(dynamic value) {
    if (value == null) return null;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  /// Parsea un valor a int de forma segura
  int? _parseInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is double) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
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
    final value = _getProperty(keys);
    return _parseDouble(value);
  }

  /// Obtiene una propiedad de tipo int de forma segura
  int? _getIntProperty(List<String> keys) {
    final value = _getProperty(keys);
    return _parseInt(value);
  }

  /// Obtiene propiedades anidadas de forma segura
  dynamic _getNestedProperty(List<String> parentKeys, String childKey) {
    if (widget.request == null) return null;
    for (String parentKey in parentKeys) {
      try {
        if (widget.request is Map<String, dynamic> &&
            widget.request.containsKey(parentKey)) {
          final parent = widget.request[parentKey];
          if (parent is Map<String, dynamic> && parent.containsKey(childKey)) {
            final value = parent[childKey];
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

  /// Obtiene una propiedad anidada de tipo double de forma segura
  double? _getNestedDoubleProperty(List<String> parentKeys, String childKey) {
    final value = _getNestedProperty(parentKeys, childKey);
    return _parseDouble(value);
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoadingLocation) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Detalles del Viaje'),
          backgroundColor: Colors.white,
          elevation: 0,
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detalles del Viaje'),
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Column(
        children: [
          // Mapa
          Expanded(flex: 2, child: _buildMap()),
          // Información del viaje
          Expanded(flex: 1, child: _buildTripInfo()),
        ],
      ),
    );
  }

  /// Construye el widget del mapa
  Widget _buildMap() {
    List<Marker> markers = [];

    // Marcador del conductor (posición actual)
    if (_currentPosition != null) {
      markers.add(
        Marker(
          point: LatLng(
            _currentPosition!.latitude,
            _currentPosition!.longitude,
          ),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.blue.withOpacity(0.8),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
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

    // Marcador de recogida
    if (_pickupLat != 0.0 && _pickupLng != 0.0) {
      markers.add(
        Marker(
          point: LatLng(_pickupLat, _pickupLng),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.green.withOpacity(0.8),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
            ),
            child: const Icon(Icons.person, color: Colors.white, size: 20),
          ),
        ),
      );
    }

    // Marcador de destino
    if (_destinationLat != 0.0 && _destinationLng != 0.0) {
      markers.add(
        Marker(
          point: LatLng(_destinationLat, _destinationLng),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.red.withOpacity(0.8),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
            ),
            child: const Icon(Icons.location_on, color: Colors.white, size: 20),
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.withOpacity(0.3)),
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(16),
          bottomRight: Radius.circular(16),
        ),
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(16),
          bottomRight: Radius.circular(16),
        ),
        child: FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter:
                _currentPosition != null
                    ? LatLng(
                      _currentPosition!.latitude,
                      _currentPosition!.longitude,
                    )
                    : LatLng(_pickupLat, _pickupLng),
            initialZoom: 13.0,
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.joyaexpress.app',
            ),
            MarkerLayer(markers: markers),
          ],
        ),
      ),
    );
  }

  /// Construye la información del viaje
  Widget _buildTripInfo() {
    print('🔍 DEBUG: Construyendo info del viaje...');
    print('🔍 DEBUG: ID disponible: "$_rideId"');
    print('🔍 DEBUG: Pickup: $_pickupAddress');
    print('🔍 DEBUG: Destination: $_destinationAddress');
    print(
      '🔍 DEBUG: Current position: ${_currentPosition?.latitude}, ${_currentPosition?.longitude}',
    );
    print('🔍 DEBUG: Pickup coords: $_pickupLat, $_pickupLng');

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(16),
          topRight: Radius.circular(16),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Información del pasajero (usando widget reutilizable)
          PassengerInfoCard(request: widget.request),
          const SizedBox(height: 16),
          // Información de la ruta
          _buildRouteInfo(),
          const SizedBox(height: 16),
          // Botones de acción
          Row(
            children: [
              // Botón Aceptar Precio Original
              Expanded(
                child: ElevatedButton(
                  onPressed:
                      _isSendingOffer || _rideId.isEmpty
                          ? null
                          : _acceptOriginalPrice,
                  style: ElevatedButton.styleFrom(
                    backgroundColor:
                        _rideId.isEmpty ? Colors.grey : Colors.green,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child:
                      _isSendingOffer
                          ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                          : Text(
                            'Aceptar S/ ${_suggestedPrice.toStringAsFixed(0)}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                ),
              ),
              const SizedBox(width: 12),
              // Botón Crear Oferta
              Expanded(
                child: ElevatedButton(
                  onPressed: _rideId.isEmpty ? null : () => _showOfferDialog(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor:
                        _rideId.isEmpty ? Colors.grey : const Color(0xFF2c3e50),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: const Text(
                    'Crear Oferta',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
          // Mensaje de error si no hay ID
          if (_rideId.isEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.red.withOpacity(0.3)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.warning, color: Colors.red, size: 16),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'ID de viaje no válido. No se pueden realizar ofertas.',
                      style: TextStyle(
                        color: Colors.red,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Construye la información de la ruta
  Widget _buildRouteInfo() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Origen
        Row(
          children: [
            const Icon(Icons.trip_origin, color: Colors.green, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Origen',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Text(
                    _pickupAddress,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        // Destino
        Row(
          children: [
            const Icon(Icons.location_on, color: Colors.red, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Destino',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Text(
                    _destinationAddress,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        // Distancia y tiempo
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.blue.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              const Icon(Icons.directions_car, color: Colors.blue, size: 16),
              const SizedBox(width: 8),
              Text(
                _calculateDistanceInfo(),
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF2c3e50),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Muestra el diálogo para crear oferta personalizada
  void _showOfferDialog() {
    // Usar un diálogo personalizado más atractivo
    showDialog(
      context: context,
      builder:
          (context) => Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            backgroundColor: Theme.of(context).colorScheme.surface,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Icono y título
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).primaryColor.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.local_offer,
                      size: 30,
                      color: Theme.of(context).primaryColor,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Crear Oferta',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Precio sugerido: S/ ${_suggestedPrice.toStringAsFixed(0)}',
                    style: TextStyle(
                      color: Theme.of(
                        context,
                      ).colorScheme.onSurface.withValues(alpha: 0.7),
                    ),
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _priceController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'Tu oferta (S/)',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      prefixIcon: Icon(Icons.attach_money),
                    ),
                    onChanged: _onPriceChanged,
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text('Cancelar'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.pop(context);
                            _createOffer();
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Theme.of(context).primaryColor,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text('Enviar Oferta'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
    );
  }
}
