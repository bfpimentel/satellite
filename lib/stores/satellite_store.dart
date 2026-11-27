import 'package:shared_preferences/shared_preferences.dart';
import 'package:signals_flutter/signals_flutter.dart';

class SatelliteStore {
  static final SatelliteStore _instance = SatelliteStore._internal();
  factory SatelliteStore() => _instance;
  SatelliteStore._internal();

  final Signal<bool> hasPermissions = signal(false);

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    hasPermissions.value = prefs.getBool('notifications_granted') ?? false;
  }

  Future<void> requestPermissions() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('notifications_granted', true);
    hasPermissions.value = true;
  }
}
