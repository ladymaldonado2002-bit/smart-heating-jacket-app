import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Etiquetas de producto para [ThemeMode].
extension ThemeModeLabel on ThemeMode {
  String get label => switch (this) {
    ThemeMode.light => 'Claro',
    ThemeMode.dark => 'Oscuro',
    ThemeMode.system => 'Sistema',
  };

  IconData get icon => switch (this) {
    ThemeMode.light => Icons.light_mode_rounded,
    ThemeMode.dark => Icons.dark_mode_rounded,
    ThemeMode.system => Icons.brightness_auto_rounded,
  };
}

/// Preferencia de tema del usuario, persistida entre sesiones.
///
/// Vive en `core/theme/` y no en `presentation/providers/` porque es parte del
/// sistema de diseño: cualquier capa de UI que se añada en el futuro lo
/// necesita, y no depende de ninguna pantalla concreta.
class ThemeProvider extends ChangeNotifier {
  /// [preferences] se inyecta ya resuelto desde `main`, de modo que el primer
  /// frame se pinte con el tema correcto. Si se resolviera de forma asíncrona,
  /// la app arrancaría en oscuro y saltaría a claro medio segundo después.
  ThemeProvider({required SharedPreferences preferences})
    : _preferences = preferences {
    final stored = _preferences.getInt(_key);
    if (stored != null && stored >= 0 && stored < ThemeMode.values.length) {
      _mode = ThemeMode.values[stored];
    }
  }

  static const _key = 'theme_mode';

  final SharedPreferences _preferences;

  /// Por defecto oscuro, no `system`: el escenario principal es un turno
  /// nocturno al aire libre, donde un tema claro heredado del sistema
  /// deslumbraría. El usuario puede cambiarlo, pero el arranque en frío
  /// favorece el caso de uso real.
  ThemeMode _mode = ThemeMode.dark;

  ThemeMode get mode => _mode;

  bool get isSystem => _mode == ThemeMode.system;

  /// Brillo efectivo, resolviendo [ThemeMode.system] contra el ajuste del
  /// dispositivo. Lo usa la barra de estado, que necesita un valor concreto.
  Brightness resolvedBrightness(BuildContext context) => switch (_mode) {
    ThemeMode.light => Brightness.light,
    ThemeMode.dark => Brightness.dark,
    ThemeMode.system => MediaQuery.platformBrightnessOf(context),
  };

  Future<void> setThemeMode(ThemeMode mode) async {
    if (_mode == mode) return;
    _mode = mode;
    notifyListeners();
    await _preferences.setInt(_key, mode.index);
  }

  /// Alterna claro ↔ oscuro.
  ///
  /// [current] es el brillo que el usuario tiene delante en este momento.
  /// Importa cuando el modo es [ThemeMode.system]: sin ese dato no se sabe
  /// hacia dónde alternar, y con el teléfono en claro el usuario podría pulsar
  /// el interruptor y no ver ningún cambio. Con `context` a mano, pásalo:
  ///
  /// ```dart
  /// provider.toggle(current: Theme.of(context).brightness);
  /// ```
  ///
  /// Alternar siempre deja un modo explícito: si el usuario acciona el
  /// interruptor es porque quiere decidir él, no seguir al sistema.
  Future<void> toggle({Brightness? current}) {
    final showing =
        current ??
        (_mode == ThemeMode.light ? Brightness.light : Brightness.dark);

    return setThemeMode(
      showing == Brightness.dark ? ThemeMode.light : ThemeMode.dark,
    );
  }
}
