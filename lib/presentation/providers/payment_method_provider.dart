import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PaymentMethodProvider extends ChangeNotifier {
  static const String _prefKey = 'preferred_payment_method';
  String _method = 'efectivo';

  String get method => _method;

  PaymentMethodProvider() {
    _loadMethod();
  }

  Future<void> _loadMethod() async {
    final prefs = await SharedPreferences.getInstance();
    _method = prefs.getString(_prefKey) ?? 'efectivo';
    notifyListeners();
  }

  Future<void> setMethod(String value) async {
    if (_method == value) return;
    _method = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKey, value);
    notifyListeners();
  }
}
