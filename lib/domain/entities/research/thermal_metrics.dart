import 'package:flutter/foundation.dart';

import '../../../core/theme/thermal_ramp.dart';
import '../thermal_sample.dart';

/// Métricas agregadas de un tramo de muestras.
///
/// Es el resumen que la tesis tabula junto a la encuesta: sin esto, el CSV
/// tendría 2.900 filas por guardia y ninguna cifra comparable entre ellos.
///
/// Se calcula siempre a partir de las muestras ([fromSamples]) y nunca se
/// escribe a mano, de modo que la cifra que ve el guardia al cerrar su turno y
/// la que exporta la investigadora salgan del mismo código.
@immutable
class ThermalMetrics {
  final double averageCelsius;
  final double maxCelsius;
  final double minCelsius;

  /// Fracción 0..1 del tiempo registrado dentro del rango objetivo (30–35 ºC).
  final double timeInOptimalRatio;

  /// Cuánto tardó en entrar al rango objetivo desde la primera muestra.
  /// `null` si no llegó a entrar.
  final Duration? timeToOptimal;

  final Duration totalDuration;
  final int sampleCount;

  /// `true` si al menos una muestra proviene del sensor real.
  ///
  /// La investigadora lo necesita para descartar sesiones de prueba en seco:
  /// una fila con `hasLiveData == false` no es evidencia de campo.
  final bool hasLiveData;

  const ThermalMetrics({
    required this.averageCelsius,
    required this.maxCelsius,
    required this.minCelsius,
    required this.timeInOptimalRatio,
    required this.timeToOptimal,
    required this.totalDuration,
    required this.sampleCount,
    required this.hasLiveData,
  });

  static const empty = ThermalMetrics(
    averageCelsius: 0,
    maxCelsius: 0,
    minCelsius: 0,
    timeInOptimalRatio: 0,
    timeToOptimal: null,
    totalDuration: Duration.zero,
    sampleCount: 0,
    hasLiveData: false,
  );

  factory ThermalMetrics.fromSamples(List<ThermalSample> samples) {
    if (samples.isEmpty) return empty;

    var sum = 0.0;
    var max = samples.first.celsius;
    var min = samples.first.celsius;
    var inOptimal = 0;
    DateTime? reachedOptimal;

    for (final sample in samples) {
      sum += sample.celsius;
      if (sample.celsius > max) max = sample.celsius;
      if (sample.celsius < min) min = sample.celsius;

      if (ThermalRamp.bandOf(sample.celsius) == ThermalBand.optimo) {
        inOptimal++;
        reachedOptimal ??= sample.timestamp;
      }
    }

    final start = samples.first.timestamp;
    final end = samples.last.timestamp;

    return ThermalMetrics(
      averageCelsius: sum / samples.length,
      maxCelsius: max,
      minCelsius: min,
      timeInOptimalRatio: inOptimal / samples.length,
      timeToOptimal: reachedOptimal?.difference(start),
      totalDuration: end.difference(start),
      sampleCount: samples.length,
      hasLiveData: samples.any((s) => s.isLive),
    );
  }

  /// Porcentaje del tiempo en rango objetivo, ya redondeado.
  int get timeInOptimalPercent => (timeInOptimalRatio * 100).round();

  Map<String, dynamic> toJson() => {
    'avg': averageCelsius,
    'max': maxCelsius,
    'min': minCelsius,
    'optimalRatio': timeInOptimalRatio,
    'timeToOptimalMs': timeToOptimal?.inMilliseconds,
    'durationMs': totalDuration.inMilliseconds,
    'samples': sampleCount,
    'live': hasLiveData,
  };

  factory ThermalMetrics.fromJson(Map<String, dynamic> json) {
    final toOptimal = json['timeToOptimalMs'] as int?;
    return ThermalMetrics(
      averageCelsius: (json['avg'] as num? ?? 0).toDouble(),
      maxCelsius: (json['max'] as num? ?? 0).toDouble(),
      minCelsius: (json['min'] as num? ?? 0).toDouble(),
      timeInOptimalRatio: (json['optimalRatio'] as num? ?? 0).toDouble(),
      timeToOptimal: toOptimal == null ? null : Duration(milliseconds: toOptimal),
      totalDuration: Duration(milliseconds: json['durationMs'] as int? ?? 0),
      sampleCount: json['samples'] as int? ?? 0,
      hasLiveData: json['live'] as bool? ?? false,
    );
  }
}
