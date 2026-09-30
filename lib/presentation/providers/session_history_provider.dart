import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/research/thermal_metrics.dart';
import '../../domain/entities/thermal_sample.dart';
import '../../domain/repositories/chompa_repository.dart';

/// Una muestra de temperatura con marca de tiempo.
///
/// Alias del tipo del dominio: el historial en vivo y el módulo de estudio de
/// campo guardan exactamente el mismo dato, y tenerlo dos veces garantizaba que
/// algún día divergieran. Se conserva el nombre local porque es el que usa la
/// pantalla de Historial.
typedef TemperatureSample = ThermalSample;

/// Resumen agregado de la sesión, con las métricas que interesan a la tesis.
///
/// Alias de [ThermalMetrics]: el cálculo es el mismo que exporta el reporte del
/// estudio, de modo que la cifra que ve el guardia en Historial y la que
/// tabula la investigadora no pueden discrepar.
typedef SessionSummary = ThermalMetrics;

/// Acumula el stream de temperatura para alimentar la pantalla de Historial.
///
/// Vive íntegramente en presentación: `data/` no guarda histórico, así que este
/// provider escucha el mismo stream que el medidor y lo persiste. Es lo que
/// permite documentar una jornada completa (19:00–06:00) sin tocar el
/// repositorio.
class SessionHistoryProvider extends ChangeNotifier {
  SessionHistoryProvider({
    required ChompaRepository repository,
    SharedPreferences? preferences,
  }) : _repository = repository,
       _preferences = preferences {
    _subscription = _repository.temperature.listen(_onSample);
    _liveSubscription = _repository.isTelemetryLive.listen((value) {
      _isLive = value;
    });
    if (_preferences != null) {
      _restore();
    } else {
      _init();
    }
  }

  static const _kSamples = 'session_samples';

  /// Tope de muestras conservadas. A 1 muestra cada 15 s son ~12 horas, que
  /// cubre un turno nocturno completo sin inflar el almacenamiento.
  static const int _maxSamples = 2880;

  /// Cadencia de registro. El stream emite cada segundo, pero guardar a esa
  /// frecuencia llenaría el disco sin añadir información útil: la inercia
  /// térmica de una prenda se mide en decenas de segundos.
  static const Duration _sampleInterval = Duration(seconds: 15);

  final ChompaRepository _repository;
  SharedPreferences? _preferences;
  StreamSubscription<double>? _subscription;
  StreamSubscription<bool>? _liveSubscription;

  final List<TemperatureSample> _samples = [];
  DateTime? _lastRecorded;
  bool _isLive = false;
  bool _isReady = false;

  List<TemperatureSample> get samples => List.unmodifiable(_samples);
  bool get isReady => _isReady;
  bool get isEmpty => _samples.isEmpty;

  Future<void> _init() async {
    _preferences = await SharedPreferences.getInstance();
    _restore();
  }

  void _restore() {
    final raw = _preferences?.getString(_kSamples);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as List<dynamic>;
        _samples
          ..clear()
          ..addAll(
            decoded.map(
              (e) => TemperatureSample.fromJson(e as Map<String, dynamic>),
            ),
          );
      } catch (_) {
        // Formato corrupto o de una versión anterior: se descarta en silencio
        // en vez de dejar la pantalla de historial rota.
        _samples.clear();
      }
    }
    _isReady = true;
    notifyListeners();
  }

  void _onSample(double celsius) {
    final now = DateTime.now();
    final last = _lastRecorded;
    if (last != null && now.difference(last) < _sampleInterval) return;

    _lastRecorded = now;
    _samples.add(
      TemperatureSample(timestamp: now, celsius: celsius, isLive: _isLive),
    );
    if (_samples.length > _maxSamples) {
      _samples.removeRange(0, _samples.length - _maxSamples);
    }

    notifyListeners();
    unawaited(_persist());
  }

  Future<void> _persist() async {
    final encoded = jsonEncode(_samples.map((s) => s.toJson()).toList());
    await _preferences?.setString(_kSamples, encoded);
  }

  Future<void> clear() async {
    _samples.clear();
    _lastRecorded = null;
    notifyListeners();
    await _preferences?.remove(_kSamples);
  }

  /// Métricas agregadas de todo lo registrado.
  SessionSummary get summary => ThermalMetrics.fromSamples(_samples);

  @override
  void dispose() {
    _subscription?.cancel();
    _liveSubscription?.cancel();
    super.dispose();
  }
}
