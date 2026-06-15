import 'package:flutter/foundation.dart';

class RideHistoryItem {
  final String origin;
  final String destination;
  final DateTime date;
  final double price;

  RideHistoryItem({
    required this.origin,
    required this.destination,
    required this.date,
    required this.price,
  });
}

class RideHistoryViewModel extends ChangeNotifier {
  final List<RideHistoryItem> _rides = [
    RideHistoryItem(
      origin: 'Av. Lima 123',
      destination: 'Plaza Mayor',
      date: DateTime(2024, 4, 1, 8, 30),
      price: 5.5,
    ),
    RideHistoryItem(
      origin: 'Calle 50',
      destination: 'Universidad',
      date: DateTime(2024, 4, 3, 14, 10),
      price: 6.0,
    ),
    RideHistoryItem(
      origin: 'Terminal',
      destination: 'Mall Central',
      date: DateTime(2024, 4, 7, 19, 45),
      price: 7.25,
    ),
  ];

  List<RideHistoryItem> get rides => List.unmodifiable(_rides);
}
