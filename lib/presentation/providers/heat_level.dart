import '../../core/theme/thermal_ramp.dart';

/// Nivel de calor elegido por el usuario.
///
/// **Importante — alcance real:** el prototipo actual sólo acepta los comandos
/// BLE '1' (encender) y '0' (apagar); el ESP32 regula la potencia por su cuenta
/// y limita la temperatura máxima. Por tanto el nivel NO es un modo del
/// hardware, sino la **consigna objetivo** del usuario: qué rango quiere
/// alcanzar. La app lo usa para el color de la interfaz, las alertas y las
/// métricas del historial, y traduce cualquier nivel distinto de [apagado] al
/// mismo comando '1'.
///
/// La UI lo dice explícitamente para no dar a entender una capacidad que la
/// prenda todavía no tiene.
enum HeatLevel {
  apagado,
  bajo,
  optimo,
  alto;

  /// `true` si este nivel implica enviar '1' al ESP32.
  bool get requiresHeating => this != HeatLevel.apagado;

  String get label => switch (this) {
    HeatLevel.apagado => 'Apagado',
    HeatLevel.bajo => 'Bajo',
    HeatLevel.optimo => 'Óptimo',
    HeatLevel.alto => 'Alto',
  };

  String get targetRange => switch (this) {
    HeatLevel.apagado => 'Sin calefacción',
    HeatLevel.bajo => 'Menos de 30 ºC',
    HeatLevel.optimo => '30 – 35 ºC',
    HeatLevel.alto => '35 – 40 ºC',
  };

  String get description => switch (this) {
    HeatLevel.apagado => 'La resistencia queda sin alimentación.',
    HeatLevel.bajo => 'Para noches templadas o actividad en movimiento.',
    HeatLevel.optimo => 'Rango recomendado del prototipo para turno nocturno.',
    HeatLevel.alto => 'Para frío intenso o guardia estática. Vigila la batería.',
  };

  /// Banda térmica equivalente, para reutilizar la rampa de color.
  ThermalBand? get band => switch (this) {
    HeatLevel.apagado => null,
    HeatLevel.bajo => ThermalBand.bajo,
    HeatLevel.optimo => ThermalBand.optimo,
    HeatLevel.alto => ThermalBand.alto,
  };

  /// Temperatura representativa del nivel, para previsualizar el color.
  double get previewCelsius => switch (this) {
    HeatLevel.apagado => 16,
    HeatLevel.bajo => 27,
    HeatLevel.optimo => 33,
    HeatLevel.alto => 38,
  };
}
