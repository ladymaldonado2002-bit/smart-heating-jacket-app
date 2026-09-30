import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_typography.dart';

/// Accesores cortos al tema activo.
///
/// Sin esto, cada línea de UI sería
/// `Theme.of(context).extension<AppColors>()!.textPrimary`, que es tan verboso
/// que invita a escribir el color a mano — justo lo que este refactor elimina.
/// Con la extensión queda `context.colors.textPrimary`, tan corto como el
/// literal al que sustituye.
extension AppThemeContext on BuildContext {
  /// Tokens de color del tema activo.
  AppColors get colors => Theme.of(this).extension<AppColors>()!;

  /// Estilos de texto ya coloreados según el tema.
  AppTextStyles get type => AppTextStyles(Theme.of(this).textTheme);

  /// `true` si el tema resuelto es oscuro.
  ///
  /// Sólo para decisiones que no se pueden expresar como token (por ejemplo el
  /// brillo de los íconos de la barra de estado del sistema). Si aparece dentro
  /// de un widget para elegir entre dos colores, es que falta un token.
  bool get isDarkTheme => Theme.of(this).brightness == Brightness.dark;
}

/// Vista con nombres de producto sobre el [TextTheme] de Material.
///
/// Mantiene la legibilidad de `AppTypography.cardTitle` pero devolviendo el
/// estilo del tema activo, con su color ya resuelto.
@immutable
class AppTextStyles {
  const AppTextStyles(this._theme);

  final TextTheme _theme;

  TextStyle get gaugeReading => _theme.displayLarge!;
  TextStyle get metricLarge => _theme.displayMedium!;
  TextStyle get metricMedium => _theme.displaySmall!;
  TextStyle get metricSmall => _theme.headlineSmall!;
  TextStyle get heroTitle => _theme.headlineLarge!;
  TextStyle get screenTitle => _theme.headlineMedium!;
  TextStyle get sectionTitle => _theme.titleLarge!;
  TextStyle get cardTitle => _theme.titleMedium!;
  TextStyle get bodyLarge => _theme.bodyLarge!;
  TextStyle get body => _theme.bodyMedium!;
  TextStyle get bodySmall => _theme.bodySmall!;

  /// Texto de apoyo, ya apagado. Ver [AppTypography.caption].
  TextStyle get caption => _theme.titleSmall!;
  TextStyle get button => _theme.labelLarge!;
  TextStyle get pill => _theme.labelMedium!;
  TextStyle get overline => _theme.labelSmall!;

  // Los cuatro de abajo no tienen ranura propia en Material —ya están las 15
  // ocupadas—, así que se construyen sobre la marcha tomando el color de la
  // ranura hermana. Todos son de uso puntual y fuera de bucles de render; si
  // alguno acabara dibujándose por fotograma, merecería su ranura antes que
  // reconstruir el estilo en cada llamada.

  /// Etiqueta de la barra de navegación.
  TextStyle get navLabel =>
      AppTypography.navLabel.copyWith(color: _theme.bodySmall!.color);

  /// Rótulo de un control pequeño.
  TextStyle get buttonSmall =>
      AppTypography.buttonSmall.copyWith(color: _theme.labelLarge!.color);

  /// Rótulo de un control pequeño que comparte sitio con un icono.
  TextStyle get buttonDense =>
      AppTypography.buttonDense.copyWith(color: _theme.labelLarge!.color);

  /// Píldora apretada.
  TextStyle get pillDense =>
      AppTypography.pillDense.copyWith(color: _theme.labelMedium!.color);
}
