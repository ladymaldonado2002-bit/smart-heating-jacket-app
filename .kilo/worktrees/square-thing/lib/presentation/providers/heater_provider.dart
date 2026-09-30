import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/theme/thermal_ramp.dart';
import '../../domain/entities/chompa_failure.dart';
import '../../domain/repositories/chompa_repository.dart';
import 'heat_level.dart';

/// Estado de la resistencia calefactora y de la lectura de temperatura.
///
/// Separado de `BluetoothProvider` a propósito: transporte y termostato cambian
/// por motivos distintos, y así el medidor no se repinta cada vez que se mueve
/// el RSSI.
class HeaterProvider extends ChangeNotifier {
  HeaterProvider({required ChompaRepository repository})
    : _repository = repository {
    _heatingSubscription = _repository.heating.listen(_onHeatingChanged);
    _temperatureSubscription = _repository.temperature.listen((value) {
      _temperature = value;
      notifyListeners();
    });
    _telemetrySubscription = _repository.isTelemetryLive.listen((value) {
      _isTelemetryLive = value;
      notifyListeners();
    });
  }

  final ChompaRepository _repository;
  StreamSubscription<bool>? _heatingSubscription;
  StreamSubscription<double>? _temperatureSubscription;
  StreamSubscription<bool>? _telemetrySubscription;

  bool _isHeating = false;
  bool _isSendingCommand = false;
  double _temperature = 16;
  bool _isTelemetryLive = false;
  ChompaFailure? _failure;

  HeatLevel _selectedLevel = HeatLevel.apagado;

  /// Último nivel distinto de apagado. Lo usa el interruptor gigante del
  /// Dashboard para devolver al usuario al nivel que tenía, en vez de partir
  /// siempre del mismo.
  HeatLevel _lastActiveLevel = HeatLevel.optimo;

  bool get isHeating => _isHeating;

  /// Comando en vuelo: el interruptor se bloquea para evitar dobles
  /// pulsaciones con guantes.
  bool get isSendingCommand => _isSendingCommand;

  double get temperature => _temperature;
  int get temperatureCelsius => _temperature.round();

  /// `false` mientras no haya llegado ninguna lectura del sensor de la chompa.
  bool get isTelemetryLive => _isTelemetryLive;

  /// Consigna objetivo elegida por el usuario. Ver [HeatLevel] sobre por qué
  /// no es un modo del hardware.
  HeatLevel get selectedLevel => _selectedLevel;

  ThermalBand get band => ThermalRamp.bandOf(_temperature);

  bool get isOverheating => band.isDangerous;

  /// `true` cuando la lectura ya está dentro del rango objetivo del nivel.
  bool get isAtTarget => switch (_selectedLevel) {
    HeatLevel.apagado => false,
    HeatLevel.bajo => _temperature < ThermalRamp.optimalMin,
    HeatLevel.optimo => band == ThermalBand.optimo,
    HeatLevel.alto => band == ThermalBand.alto,
  };

  ChompaFailure? get failure => _failure;

  /// Interruptor del Dashboard: apaga, o restaura el último nivel activo.
  Future<void> toggle() =>
      setLevel(_isHeating ? HeatLevel.apagado : _lastActiveLevel);

  /// Cambia la consigna. Traduce el nivel al comando BLE que el prototipo
  /// entiende ('1' o '0') mediante [HeatLevel.requiresHeating].
  Future<void> setLevel(HeatLevel level) async {
    if (_isSendingCommand) return;

    _isSendingCommand = true;
    _failure = null;
    notifyListeners();

    try {
      await _repository.setHeating(level.requiresHeating);
      _selectedLevel = level;
      if (level.requiresHeating) _lastActiveLevel = level;
    } on ChompaFailure catch (failure) {
      _failure = failure;
    } catch (error) {
      _failure = ChompaFailure(
        ChompaFailureKind.commandFailed,
        'No se pudo enviar el comando a la chompa.',
        cause: error,
      );
    } finally {
      _isSendingCommand = false;
      notifyListeners();
    }
  }

  /// El repositorio apaga la calefacción de forma defensiva al desconectar.
  /// Cuando eso ocurre hay que reflejarlo también en la consigna, o la UI
  /// mostraría un nivel activo con la prenda ya fría.
  void _onHeatingChanged(bool value) {
    _isHeating = value;
    if (!value && _selectedLevel.requiresHeating) {
      _selectedLevel = HeatLevel.apagado;
    }
    notifyListeners();
  }

  void clearFailure() {
    if (_failure == null) return;
    _failure = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _heatingSubscription?.cancel();
    _temperatureSubscription?.cancel();
    _telemetrySubscription?.cancel();
    super.dispose();
  }
}
