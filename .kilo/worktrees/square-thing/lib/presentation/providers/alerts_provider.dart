import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../core/theme/thermal_ramp.dart';

enum ChompaAlert {
  /// Temperatura por encima del límite de seguridad (40 ºC).
  sobrecalentamiento,

  /// Batería del power bank baja. Reservado: el prototipo aún no reporta
  /// batería por BLE, así que hoy no la dispara nadie.
  bateriaBaja,
}

/// Centraliza las alertas activas y su feedback háptico.
///
/// Está separado de `HeaterProvider` porque una alerta tiene ciclo de vida
/// propio: se dispara al cruzar un umbral, se puede descartar, y no debe
/// volver a vibrar hasta que la condición se resuelva y reaparezca. Meter esa
/// histéresis dentro del provider de la resistencia lo ensuciaría.
class AlertsProvider extends ChangeNotifier {
  final Set<ChompaAlert> _active = {};
  final Set<ChompaAlert> _dismissed = {};

  bool _overheatEnabled = true;

  Set<ChompaAlert> get visible => _active.difference(_dismissed);
  bool get hasVisibleAlerts => visible.isNotEmpty;

  bool isVisible(ChompaAlert alert) => visible.contains(alert);

  /// Aplica la preferencia del usuario sobre alertas de sobrecalentamiento.
  void setOverheatEnabled(bool enabled) {
    if (_overheatEnabled == enabled) return;
    _overheatEnabled = enabled;
    if (!enabled) _active.remove(ChompaAlert.sobrecalentamiento);
    notifyListeners();
  }

  /// Evalúa la lectura actual. Se llama desde la UI cuando cambia la
  /// temperatura; es idempotente.
  void evaluateTemperature(double celsius) {
    if (!_overheatEnabled) return;

    final isDangerous = ThermalRamp.bandOf(celsius).isDangerous;

    if (isDangerous && !_active.contains(ChompaAlert.sobrecalentamiento)) {
      _active.add(ChompaAlert.sobrecalentamiento);
      // Háptico fuerte: puede que el teléfono esté en el bolsillo.
      HapticFeedback.heavyImpact();
      notifyListeners();
      return;
    }

    if (!isDangerous && _active.contains(ChompaAlert.sobrecalentamiento)) {
      // La condición se resolvió: se rearma para poder volver a avisar.
      _active.remove(ChompaAlert.sobrecalentamiento);
      _dismissed.remove(ChompaAlert.sobrecalentamiento);
      notifyListeners();
    }
  }

  /// Oculta la alerta sin resolver la condición. Vuelve a mostrarse si la
  /// condición desaparece y se repite.
  void dismiss(ChompaAlert alert) {
    if (_dismissed.add(alert)) notifyListeners();
  }

  void clearAll() {
    _active.clear();
    _dismissed.clear();
    notifyListeners();
  }
}
