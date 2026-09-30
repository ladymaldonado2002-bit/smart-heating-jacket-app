/// Medidas del sistema de diseño.
///
/// Conserva y amplía el `AppSizing` original. Los objetivos táctiles están
/// dimensionados para el escenario real: guardia de pie, de noche, con guantes
/// gruesos y una sola mano.
class AppSizing {
  const AppSizing._();

  // --- Escala de espaciado (múltiplos de 4) --------------------------------

  static const double space4 = 4;
  static const double space8 = 8;
  static const double space12 = 12;
  static const double space16 = 16;
  static const double space20 = 20;
  static const double space24 = 24;
  static const double space32 = 32;
  static const double space48 = 48;

  /// Margen lateral de todas las pantallas.
  static const double screenPadding = space20;

  // --- Radios ---------------------------------------------------------------

  /// Radio de los elementos pequeños: píldoras cuadradas, celdas del mapa de
  /// calor, distintivos. Es el escalón que falta entre el borde vivo y la
  /// tarjeta, y el que mantiene proporcional un contenedor de 32–44 dp de alto.
  static const double radiusCompact = 12;

  static const double radiusCard = 24;
  static const double radiusCardLarge = 28;
  static const double radiusSmall = 16;
  static const double radiusPill = 999;

  // --- Objetivos táctiles ---------------------------------------------------

  /// Mínimo absoluto de cualquier control. Material exige 48; se sube a 64
  /// porque un guante de trabajo engorda la yema del dedo ~8mm por lado.
  static const double touchMin = 64;

  /// Altura de los botones primarios.
  static const double primaryButtonHeight = 72;

  /// Altura del interruptor gigante de calefacción del Dashboard.
  static const double giantToggleHeight = 184;

  /// Altura de las tarjetas del selector de nivel de calor.
  static const double levelCardHeight = 88;

  /// Altura de la barra de navegación inferior.
  static const double navBarHeight = 76;

  // --- Medidor térmico ------------------------------------------------------

  static const double gaugeDiameter = 268;
  static const double gaugeStroke = 20;

  /// Diámetro reducido para el medidor de la pantalla de Control.
  static const double gaugeDiameterCompact = 176;

  // --- Vidrio ---------------------------------------------------------------

  /// Sigma del desenfoque de las tarjetas de vidrio.
  static const double glassBlur = 20;

  /// Opacidad del relleno sobre el desenfoque.
  static const double glassOpacity = 0.72;

  // --- Glow -----------------------------------------------------------------

  static const double glowBlurSoft = 24;
  static const double glowBlurStrong = 48;
}
