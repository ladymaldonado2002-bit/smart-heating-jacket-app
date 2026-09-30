import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

/// Escala tipográfica del sistema de diseño.
///
/// - **Sora** (geométrica) para cifras y titulares: sus números tienen un ancho
///   consistente y un aire técnico que encaja con un instrumento de medición.
/// - **Inter** para cuerpo y UI: diseñada para pantalla, legible a tamaños
///   pequeños y con brillo bajo.
///
/// Ambas se sirven desde `assets/google_fonts/`, nunca por red.
///
/// **Los estilos de aquí no llevan color.** El color lo inyecta
/// [AppTypography.textTheme] a partir de los tokens del tema activo, y los
/// widgets los consumen ya coloreados mediante `context.type`. Así el mismo
/// texto se pinta oscuro sobre claro y claro sobre oscuro sin que ningún widget
/// tenga que preguntar en qué modo está.
class AppTypography {
  const AppTypography._();

  /// Desactiva la descarga en runtime de google_fonts.
  ///
  /// Debe llamarse antes de `runApp`. Si faltara algún .ttf del bundle, el
  /// paquete lanza en debug en lugar de intentar bajarlo en silencio — así un
  /// asset olvidado se detecta en desarrollo y no en el turno de un guardia.
  static void bootstrap() {
    GoogleFonts.config.allowRuntimeFetching = false;
  }

  static TextStyle _sora({
    required double size,
    required FontWeight weight,
    double? height,
    double? letterSpacing,
  }) => GoogleFonts.sora(
    fontSize: size,
    fontWeight: weight,
    height: height,
    letterSpacing: letterSpacing,
  );

  static TextStyle _inter({
    required double size,
    required FontWeight weight,
    double? height,
    double? letterSpacing,
  }) => GoogleFonts.inter(
    fontSize: size,
    fontWeight: weight,
    height: height,
    letterSpacing: letterSpacing,
  );

  // --- Display: la lectura de temperatura ----------------------------------

  /// Cifra principal del medidor del Dashboard.
  static TextStyle get gaugeReading =>
      _sora(size: 88, weight: FontWeight.w800, height: 1.0, letterSpacing: -3);

  /// Cifra del medidor compacto y de las métricas del historial.
  static TextStyle get metricLarge =>
      _sora(size: 40, weight: FontWeight.w700, height: 1.0, letterSpacing: -1);

  static TextStyle get metricMedium =>
      _sora(size: 26, weight: FontWeight.w700, height: 1.1);

  /// Cifra dentro de una celda o de una insignia: el tablero compacto y los
  /// números de ODS. Un escalón por debajo de [metricMedium], que a 26 no cabe
  /// en un círculo de 44.
  static TextStyle get metricSmall =>
      _sora(size: 22, weight: FontWeight.w700, height: 1.1);

  // --- Títulos --------------------------------------------------------------

  /// Titular de una pantalla que no tiene nada más que leer: el onboarding.
  /// Por encima de [screenTitle] porque ahí el título **es** el contenido, no
  /// el encabezado de algo que viene debajo.
  static TextStyle get heroTitle =>
      _sora(size: 28, weight: FontWeight.w700, letterSpacing: -0.4);

  static TextStyle get screenTitle =>
      _sora(size: 24, weight: FontWeight.w700, letterSpacing: -0.3);

  static TextStyle get sectionTitle =>
      _sora(size: 19, weight: FontWeight.w600, letterSpacing: -0.2);

  static TextStyle get cardTitle => _inter(size: 17, weight: FontWeight.w600);

  // --- Cuerpo ---------------------------------------------------------------

  static TextStyle get bodyLarge =>
      _inter(size: 17, weight: FontWeight.w500, height: 1.45);

  static TextStyle get body =>
      _inter(size: 15, weight: FontWeight.w400, height: 1.55);

  static TextStyle get bodySmall =>
      _inter(size: 13.5, weight: FontWeight.w400, height: 1.5);

  /// Texto de apoyo que acompaña a otro: identificadores de dispositivo, pies
  /// de métrica, rótulos de eje, la característica ISO bajo su dimensión.
  ///
  /// Existe porque diez sitios pedían "un poco más pequeño que [bodySmall]" y
  /// cada uno se lo inventaba entre 10 y 12. Un escalón único los reúne: por
  /// debajo de 12 el texto deja de ser legible con guantes y poca luz, que es
  /// la condición real de uso de esta app.
  static TextStyle get caption =>
      _inter(size: 12, weight: FontWeight.w400, height: 1.4);

  // --- Etiquetas ------------------------------------------------------------

  /// Texto de botones grandes.
  static TextStyle get button =>
      _inter(size: 17, weight: FontWeight.w700, letterSpacing: 0.4);

  /// Rótulo de un control pequeño: un segmento, el número de un paso.
  static TextStyle get buttonSmall =>
      _inter(size: 14, weight: FontWeight.w700, letterSpacing: 0.4);

  /// El mismo rótulo cuando comparte el segmento con un icono y hay que
  /// repartir el ancho entre los dos.
  static TextStyle get buttonDense =>
      _inter(size: 12, weight: FontWeight.w700, letterSpacing: 0.4);

  /// Etiqueta en mayúsculas con tracking, para encabezados de sección y
  /// píldoras de estado.
  static TextStyle get overline =>
      _inter(size: 12, weight: FontWeight.w700, letterSpacing: 1.4);

  static TextStyle get pill =>
      _inter(size: 13, weight: FontWeight.w700, letterSpacing: 0.6);

  /// Píldora apretada, la que va dentro de una fila con más cosas.
  static TextStyle get pillDense =>
      _inter(size: 11.5, weight: FontWeight.w700, letterSpacing: 0.6);

  static TextStyle get navLabel =>
      _inter(size: 11.5, weight: FontWeight.w600, letterSpacing: 0.2);

  /// Construye el [TextTheme] de Material con los colores del tema dado.
  ///
  /// El mapeo a las ranuras de Material no es decorativo: es lo que permite que
  /// `context.type.body` devuelva el estilo ya coloreado, y que los widgets del
  /// framework hereden la tipografía correcta sin pasarles estilos a mano.
  static TextTheme textTheme(AppColors colors) => TextTheme(
    displayLarge: gaugeReading.copyWith(color: colors.textPrimary),
    displayMedium: metricLarge.copyWith(color: colors.textPrimary),
    displaySmall: metricMedium.copyWith(color: colors.textPrimary),
    headlineLarge: heroTitle.copyWith(color: colors.textPrimary),
    headlineMedium: screenTitle.copyWith(color: colors.textPrimary),
    headlineSmall: metricSmall.copyWith(color: colors.textPrimary),
    titleLarge: sectionTitle.copyWith(color: colors.textPrimary),
    titleMedium: cardTitle.copyWith(color: colors.textPrimary),
    // `caption` nace apagado: los diez sitios que lo pedían ponían
    // `textMuted` a mano, sin excepción.
    titleSmall: caption.copyWith(color: colors.textMuted),
    bodyLarge: bodyLarge.copyWith(color: colors.textPrimary),
    bodyMedium: body.copyWith(color: colors.textSecondary),
    bodySmall: bodySmall.copyWith(color: colors.textSecondary),
    labelLarge: button.copyWith(color: colors.textPrimary),
    labelMedium: pill.copyWith(color: colors.textPrimary),
    labelSmall: overline.copyWith(color: colors.textMuted),
  );
}
