import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:joya_express/data/models/ride_request_model.dart';
import 'package:joya_express/data/services/websocket_service.dart';
import 'package:joya_express/core/di/service_locator.dart';

// Provider para tener una única instancia de nuestro WebSocketService usando GetIt.
final socketServiceProvider = Provider<WebSocketService>((ref) {
  // Usar la misma instancia que está registrada en GetIt
  final service = sl<WebSocketService>();
  // No llamar dispose aquí porque GetIt maneja el ciclo de vida
  return service;
});

// --- STREAM PROVIDERS PARA EVENTOS DEL CONDUCTOR ---

final nearbyRidesProvider = StreamProvider.autoDispose<List<RideRequestModel>>((ref) {
  final socketService = ref.watch(socketServiceProvider);
  return socketService.nearbyRequestsStream;
});

final rideOfferAcceptedProvider = StreamProvider.autoDispose<Map<String, dynamic>>((ref) {
  final socketService = ref.watch(socketServiceProvider);
  return socketService.rideOfferAcceptedStream;
});

final rideCancelledProvider = StreamProvider.autoDispose<Map<String, dynamic>>((ref) {
  final socketService = ref.watch(socketServiceProvider);
  return socketService.rideCancelledStream;
});