import 'package:flutter/foundation.dart';

/// Una lectura del sensor con marca de tiempo.
///
/// Vive en el dominio porque ahora la consumen dos capas distintas: el
/// historial en vivo de la app y el módulo de estudio de campo, que la
/// persiste por sesión y la exporta a CSV. Si cada una tuviera su propia
/// versión, el día que cambie el formato habría dos sitios que arreglar y un
/// reporte de tesis que podría no cuadrar con la gráfica que vio el guardia.
@immutable
class ThermalSample {
  /// Instante de la lectura, en hora local del dispositivo.
  final DateTime timestamp;

  final double celsius;

  /// `false` si la muestra se registró sin sensor conectado.
  ///
  /// Se guarda por muestra, no por sesión: un enlace BLE puede caerse a mitad
  /// de la noche y el reporte tiene que poder distinguir la parte medida de la
  /// parte en la que sólo había un valor en reposo.
  final bool isLive;

  const ThermalSample({
    required this.timestamp,
    required this.celsius,
    required this.isLive,
  });

  /// Claves cortas a propósito: con ~2.900 muestras por jornada, `'timestamp'`
  /// en lugar de `'t'` engorda el fichero casi un 40% sin aportar nada.
  Map<String, dynamic> toJson() => {
    't': timestamp.millisecondsSinceEpoch,
    'c': celsius,
    'l': isLive,
  };

  factory ThermalSample.fromJson(Map<String, dynamic> json) => ThermalSample(
    timestamp: DateTime.fromMillisecondsSinceEpoch(json['t'] as int),
    celsius: (json['c'] as num).toDouble(),
    isLive: json['l'] as bool? ?? false,
  );
}
