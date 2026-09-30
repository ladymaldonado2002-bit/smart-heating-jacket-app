import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Unidad de temperatura mostrada. El dato del sensor siempre llega en ºC;
/// esto sólo afecta a la presentación.
enum TemperatureUnit {
  celsius,
  fahrenheit;

  String get symbol => this == celsius ? 'ºC' : 'ºF';

  String get label => this == celsius ? 'Celsius (ºC)' : 'Fahrenheit (ºF)';

  double convert(double celsius) =>
      this == TemperatureUnit.celsius ? celsius : celsius * 9 / 5 + 32;
}

/// Preferencias del usuario, persistidas en disco.
///
/// Vive en la capa de presentación: son ajustes de interfaz, no reglas de
/// negocio, así que no tienen por qué atravesar el dominio.
class SettingsProvider extends ChangeNotifier {
  SettingsProvider({SharedPreferences? preferences})
    : _preferences = preferences {
    if (_preferences != null) {
      _readAll();
    } else {
      _load();
    }
  }

  static const _kOnboardingSeen = 'onboarding_seen';
  static const _kUnit = 'temperature_unit';
  static const _kOverheatAlerts = 'alerts_overheat';
  static const _kBatteryAlerts = 'alerts_battery';

  SharedPreferences? _preferences;
  bool _isReady = false;

  bool _onboardingSeen = false;
  TemperatureUnit _unit = TemperatureUnit.celsius;
  bool _overheatAlertsEnabled = true;
  bool _batteryAlertsEnabled = true;

  /// `false` hasta que se lee el disco: la app muestra un splash mientras
  /// tanto, para no parpadear del onboarding al dashboard.
  bool get isReady => _isReady;

  bool get onboardingSeen => _onboardingSeen;
  TemperatureUnit get unit => _unit;
  bool get overheatAlertsEnabled => _overheatAlertsEnabled;
  bool get batteryAlertsEnabled => _batteryAlertsEnabled;

  /// Formatea una lectura en ºC según la unidad elegida.
  String format(double celsius, {bool withSymbol = true}) {
    final value = _unit.convert(celsius).round();
    return withSymbol ? '$value ${_unit.symbol}' : '$value';
  }

  Future<void> _load() async {
    _preferences = await SharedPreferences.getInstance();
    _readAll();
  }

  void _readAll() {
    final prefs = _preferences!;
    _onboardingSeen = prefs.getBool(_kOnboardingSeen) ?? false;
    _unit = TemperatureUnit
        .values[prefs.getInt(_kUnit) ?? TemperatureUnit.celsius.index];
    _overheatAlertsEnabled = prefs.getBool(_kOverheatAlerts) ?? true;
    _batteryAlertsEnabled = prefs.getBool(_kBatteryAlerts) ?? true;
    _isReady = true;
    notifyListeners();
  }

  Future<void> markOnboardingSeen() async {
    if (_onboardingSeen) return;
    _onboardingSeen = true;
    notifyListeners();
    await _preferences?.setBool(_kOnboardingSeen, true);
  }

  Future<void> setUnit(TemperatureUnit unit) async {
    if (_unit == unit) return;
    _unit = unit;
    notifyListeners();
    await _preferences?.setInt(_kUnit, unit.index);
  }

  Future<void> setOverheatAlerts(bool enabled) async {
    if (_overheatAlertsEnabled == enabled) return;
    _overheatAlertsEnabled = enabled;
    notifyListeners();
    await _preferences?.setBool(_kOverheatAlerts, enabled);
  }

  Future<void> setBatteryAlerts(bool enabled) async {
    if (_batteryAlertsEnabled == enabled) return;
    _batteryAlertsEnabled = enabled;
    notifyListeners();
    await _preferences?.setBool(_kBatteryAlerts, enabled);
  }

  /// Sólo para depuración desde Configuración.
  Future<void> resetOnboarding() async {
    _onboardingSeen = false;
    notifyListeners();
    await _preferences?.setBool(_kOnboardingSeen, false);
  }
}
