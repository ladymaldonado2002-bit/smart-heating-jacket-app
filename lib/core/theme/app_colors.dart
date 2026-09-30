import 'package:flutter/material.dart';

import 'thermal_ramp.dart';

/// Tokens de color semánticos de la app, como [ThemeExtension].
///
/// El `ColorScheme` de Material no alcanza para esta app: no tiene concepto de
/// "vidrio esmerilado", "resplandor" ni "rampa térmica". Esos son colores de
/// producto, así que viven aquí y se resuelven contra el tema activo mediante
/// `context.colors`.
///
/// Regla del sistema: **ninguna pantalla escribe un color a mano**. Si un
/// widget necesita un color que no está en esta lista, el token falta y hay que
/// añadirlo aquí, no inventarlo en el widget.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  // --- Superficies ---------------------------------------------------------

  /// Fondo raíz de todas las pantallas.
  final Color background;

  /// Segunda parada del fondo: el azul-petróleo al que abre el degradado
  /// radial detrás del medidor.
  ///
  /// El oscuro de esta app no es negro plano a propósito. Un relleno liso
  /// aplana la pantalla y, de noche, hace que el medidor parezca pegado encima
  /// en lugar de encendido dentro. Con dos paradas muy próximas —#0B1017 a
  /// #0E1622— aparece profundidad sin que llegue a leerse como un degradado.
  final Color backgroundAmbient;

  /// Superficie de segundo nivel (barras, hojas modales, diálogos).
  final Color surface;

  /// Superficie elevada o seleccionada: la tarjeta activa, el nivel de calor
  /// escogido, la pista del medidor.
  ///
  /// Es el `surface-2` del sistema. Separarlo de [surface] es lo que permite
  /// codificar "esto está seleccionado" con elevación y no sólo con un borde de
  /// color, que de noche y con el brillo al mínimo casi no se distingue.
  final Color surfaceElevated;

  /// Relleno de las tarjetas de vidrio, antes de aplicar [glassOpacity].
  final Color surfaceGlass;

  /// Opacidad del relleno de vidrio sobre el desenfoque.
  ///
  /// En oscuro basta con poca opacidad porque el blur ya oscurece; en claro
  /// hace falta más para que el texto no compita con lo que hay detrás.
  final double glassOpacity;

  /// Borde de 1px que define el canto del vidrio.
  final Color border;

  /// Borde de vidrio cuando la tarjeta está activa o enfocada.
  final Color borderStrong;

  /// Pista de fondo del medidor y del anillo de batería.
  final Color gaugeTrack;

  // --- Texto ---------------------------------------------------------------

  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;

  /// Texto e íconos sobre el degradado de marca o sobre un relleno térmico
  /// saturado. No es blanco ni negro puro: es el tono que da mejor contraste
  /// sobre naranja en ambos temas.
  final Color onBrand;

  // --- Marca ---------------------------------------------------------------

  /// Naranja de marca. Idéntico en ambos temas: es la identidad del producto.
  final Color brand;

  /// Extremo cálido del degradado de marca.
  final Color brandAlt;

  /// Filo de 1px sobre un relleno de marca.
  ///
  /// Existe por un requisito de accesibilidad concreto. El degradado naranja es
  /// identidad del producto y no se toca, pero sobre el papel claro da 2,6:1 en
  /// su parada fría y 1,6:1 en la cálida: por debajo del 3:1 que la WCAG 1.4.11
  /// pide para el **contorno** de un control. Un guardia con baja visión no
  /// vería dónde empieza el botón.
  ///
  /// La salida es separar las dos cosas que el color estaba haciendo a la vez:
  /// el relleno sigue siendo la marca y el contorno pasa a este naranja
  /// profundo, que sí contrasta. En oscuro el relleno ya destaca por sí solo
  /// (5,5:1) y el filo queda transparente.
  final Color brandEdge;

  // --- Estados semánticos ---------------------------------------------------

  final Color success;
  final Color warning;
  final Color danger;
  final Color info;

  /// Gris de los elementos inactivos o sin dato.
  final Color neutral;

  // --- Efectos --------------------------------------------------------------

  /// Multiplicador global del resplandor.
  ///
  /// El glow fuerte sólo luce sobre fondo oscuro; sobre blanco se lee como una
  /// mancha sucia. En claro baja a una fracción y se compensa con [shadow].
  final double glowStrength;

  /// Sombra de elevación de las tarjetas. Transparente en oscuro (allí la
  /// profundidad la da el borde luminoso), suave y neutra en claro.
  final Color shadow;

  /// Velo tras una hoja modal o un diálogo.
  final Color scrim;

  /// Superficie invertida respecto al tema: el snackbar, que en claro tiene que
  /// ser oscuro para despegarse del fondo.
  final Color inverseSurface;

  /// Texto sobre [inverseSurface].
  final Color onInverseSurface;

  /// Colores de la rampa térmica del tema activo.
  final ThermalPalette thermal;

  const AppColors({
    required this.background,
    required this.backgroundAmbient,
    required this.surface,
    required this.surfaceElevated,
    required this.surfaceGlass,
    required this.glassOpacity,
    required this.border,
    required this.borderStrong,
    required this.gaugeTrack,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.onBrand,
    required this.brand,
    required this.brandAlt,
    required this.brandEdge,
    required this.success,
    required this.warning,
    required this.danger,
    required this.info,
    required this.neutral,
    required this.glowStrength,
    required this.shadow,
    required this.scrim,
    required this.inverseSurface,
    required this.onInverseSurface,
    required this.thermal,
  });

  // --- Instancias por tema --------------------------------------------------

  /// Modo oscuro: azul-petróleo profundo, no negro plano.
  ///
  /// Es el modo principal —la prenda se usa en turnos de noche— y por eso la
  /// base no es un gris neutro: un fondo ligeramente azulado deja que el naranja
  /// de marca y el ámbar del rango óptimo se lean como *calor* por contraste de
  /// temperatura de color, y no sólo por tono.
  static const dark = AppColors(
    background: Color(0xFF0B1017),
    backgroundAmbient: Color(0xFF0E1622),
    surface: Color(0xFF141B26),
    surfaceElevated: Color(0xFF1C2532),
    surfaceGlass: Color(0xFF141B26),
    glassOpacity: 0.72,
    // Filo de 1px al 7%: separa dos superficies contiguas sin llegar a dibujar
    // una rejilla de cajas.
    border: Color(0x12FFFFFF),
    borderStrong: Color(0x2EFFFFFF),
    gaugeTrack: Color(0xFF1C2532),
    textPrimary: Color(0xFFF4F7FB),
    textSecondary: Color(0xFF9AA6B5),
    // El brief proponía #5B6675 (2,65:1 sobre la tarjeta elevada). Sube hasta
    // 4,58:1 porque este gris rotula marcas de tiempo y pistas en texto
    // pequeño, y de noche el mínimo de 3:1 —pensado para texto grande— deja
    // esas líneas al borde de lo ilegible. Sigue siendo el escalón más apagado:
    // el secundario está en 6,25:1, así que la jerarquía no se aplana.
    textMuted: Color(0xFF818D9C),
    onBrand: Color(0xFF1A0F02),
    brand: Color(0xFFF97316),
    brandAlt: Color(0xFFFBBF24),
    brandEdge: Color(0x00000000),
    success: Color(0xFF34D399),
    warning: Color(0xFFFBBF24),
    danger: Color(0xFFF87171),
    info: Color(0xFF38BDF8),
    neutral: Color(0xFF6B7688),
    glowStrength: 1.0,
    shadow: Color(0x00000000),
    scrim: Color(0xB3060A10),
    inverseSurface: Color(0xFF1C2532),
    onInverseSurface: Color(0xFFF4F7FB),
    thermal: ThermalPalette.dark,
  );

  /// Modo claro: papel cálido, no blanco clínico.
  ///
  /// Es el modo de revisión diurna —configurar el estudio, leer el historial—,
  /// así que prioriza la lectura sostenida sobre el impacto.
  static const light = AppColors(
    // Tres escalones con separación medida, no a ojo. Con el reparto del brief
    // —fondo #F5F7FA, tarjeta blanca, elevada #FBFCFE— la tarjeta se
    // despegaba del fondo a 1,07:1 y la elevada de la tarjeta a 1,03:1: por
    // debajo de lo que separa esos mismos planos en oscuro (1,10 y 1,12), que
    // es justo la queja de "las tarjetas se pierden contra el fondo".
    //
    // Ahora el fondo baja dos escalones, la tarjeta deja de ser blanco puro y
    // el blanco se reserva para lo elevado. Resultado: 1,103 y 1,055, es decir
    // la misma separación fondo→tarjeta que en oscuro. La jerarquía crece hacia
    // la luz, que es como funciona la elevación sobre papel, y queda paralela a
    // la del tema oscuro en lugar de invertida.
    background: Color(0xFFEAEEF5),
    backgroundAmbient: Color(0xFFFFFFFF),
    surface: Color(0xFFF7F9FC),
    surfaceElevated: Color(0xFFFFFFFF),
    surfaceGlass: Color(0xFFF7F9FC),
    // Bastante más opaco que en oscuro, y medido, no estimado.
    //
    // Con 0,82 la sonda de contraste (`test/tools/light_contrast_probe.dart`)
    // encontró que la tarjeta del gráfico de Historial se separaba del papel
    // sólo 1,039:1, frente a 1,09 de las tarjetas de más abajo. La causa es
    // que el vidrio deja pasar el fondo, y la veladura del acento es más
    // intensa en la parte alta de la pantalla: la misma tarjeta se despega
    // menos cuanto más arriba está, que es justo lo que no puede pasar en un
    // sistema de superficies.
    //
    // A 0,92 las tres tarjetas miden 1,109–1,132:1, por encima incluso de la
    // separación del tema oscuro (1,103). Se pierde algo de transparencia; en
    // claro el vidrio ya era casi opaco y el efecto lo sostienen el filo y la
    // sombra.
    glassOpacity: 0.92,
    border: Color(0x140B1017),
    borderStrong: Color(0x240B1017),
    gaugeTrack: Color(0xFFE3E8EF),
    textPrimary: Color(0xFF0E1621),
    textSecondary: Color(0xFF48566A),
    // Mismo criterio que en oscuro: el #8A97A8 del brief daba 2,7:1 y este gris
    // rotula texto pequeño. Baja hasta 4,58:1 y conserva distancia con el
    // secundario, que está en 6,95:1.
    textMuted: Color(0xFF5E6C7D),
    onBrand: Color(0xFF1A0F02),
    brand: Color(0xFFF97316),
    brandAlt: Color(0xFFFBBF24),
    brandEdge: Color(0xFFC2410C),
    // Verde y ámbar bajan de luminosidad: los tonos del modo oscuro se vuelven
    // ilegibles sobre blanco.
    success: Color(0xFF059669),
    // 2,97:1 con el #D97706 del brief. Tras bajar el fondo un par de escalones
    // hay que profundizarlo otro tanto para conservar el 3:1; el cambio sigue
    // siendo imperceptible y la diferencia es cumplir o no cumplir.
    warning: Color(0xFFCB7006),
    danger: Color(0xFFDC2626),
    info: Color(0xFF0284C7),
    // Mismo caso que en la rampa: #94A3B8 daba 2,39:1 sobre el papel.
    neutral: Color(0xFF7689A4),
    // El resplandor se reduce a un tercio y la profundidad pasa a la sombra.
    glowStrength: 0.32,
    // Un punto más de sombra que antes: en claro es la sombra —y no el color—
    // la que hace que una tarjeta se lea por encima del papel.
    shadow: Color(0x210B1017),
    scrim: Color(0x660B1017),
    inverseSurface: Color(0xFF1C2532),
    onInverseSurface: Color(0xFFF4F7FB),
    thermal: ThermalPalette.light,
  );

  // --- Derivados ------------------------------------------------------------

  /// Primer plano y realces sobre un relleno de color **saturado y oscuro**
  /// (distintivo ODS, borde interior de un botón encendido, aclarado de un
  /// nivel activo).
  ///
  /// Es blanco en ambos temas, y eso es correcto: el relleno sobre el que se
  /// dibuja tampoco cambia con el tema — el naranja de marca y los colores ODS
  /// son los mismos en claro y en oscuro. Existe como token, y no como
  /// `Colors.white` suelto en los widgets, para que la regla "ninguna pantalla
  /// escribe un color" no tenga excepciones que haya que recordar.
  Color get onSaturated => const Color(0xFFFFFFFF);

  /// Degradado de los botones primarios y elementos activos.
  LinearGradient get brandGradient => LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [brand, brandAlt],
  );

  /// Veladura del color de acento en la parte superior de la pantalla, que
  /// rompe la planitud del fondo sin robar contraste.
  LinearGradient ambientBackdrop(Color accent) => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    stops: const [0.0, 0.45],
    colors: [accent.withValues(alpha: 0.10 * glowStrength), background],
  );

  /// Halo radial detrás del medidor.
  ///
  /// Es lo que convierte el fondo en un volumen: el instrumento queda dentro de
  /// una zona levemente más clara, como si la propia lectura iluminara la
  /// pantalla. Tres paradas y no dos —acento, ambiente, fondo— porque con dos
  /// el borde del halo se ve como un anillo.
  ///
  /// [accent] es el color térmico de la lectura actual, de modo que el fondo
  /// sube de temperatura con la prenda.
  RadialGradient ambientHalo(Color accent, {double radius = 0.9}) =>
      RadialGradient(
        radius: radius,
        stops: const [0.0, 0.45, 1.0],
        colors: [
          accent.withValues(alpha: 0.14 * glowStrength),
          // Elevación del fondo, no un relleno: va con alfa para que el halo
          // se funda con lo que tenga debajo. Con un color opaco aquí, el halo
          // dibujaría un disco de borde visible sobre la veladura superior.
          backgroundAmbient.withValues(alpha: 0.55),
          backgroundAmbient.withValues(alpha: 0.0),
        ],
      );

  // --- Escala de elevación ---------------------------------------------------
  //
  // Tres niveles y no más, porque en esta app la profundidad codifica una sola
  // cosa: qué está por encima de qué. Nivel 1 la tarjeta en reposo, nivel 2 la
  // tarjeta elevada o seleccionada, nivel 3 lo que flota sobre la pantalla
  // (hoja modal, diálogo).
  //
  // Los dos temas expresan la misma jerarquía con medios distintos: en claro
  // con sombra, en oscuro con borde luminoso y halo, porque una sombra negra
  // sobre un fondo casi negro no se ve. Por eso estos accesores devuelven lista
  // vacía en oscuro en lugar de una sombra que nadie percibiría y que costaría
  // una capa de composición por tarjeta.

  /// Nivel 1 — tarjeta en reposo.
  List<BoxShadow> get cardShadow => _shadowAt(24, 6, 1.0);

  /// Nivel 2 — tarjeta elevada o seleccionada.
  List<BoxShadow> get elevatedShadow => _shadowAt(32, 10, 1.15);

  /// Nivel 3 — superficie flotante (hoja modal, diálogo).
  List<BoxShadow> get floatingShadow => _shadowAt(48, 16, 1.3);

  List<BoxShadow> _shadowAt(double blur, double dy, double intensity) =>
      shadow.a == 0
      ? const []
      : [
          BoxShadow(
            color: shadow.withValues(alpha: (shadow.a * intensity).clamp(0, 1)),
            blurRadius: blur,
            offset: Offset(0, dy),
          ),
        ];

  /// Resplandor de color, atenuado según el tema.
  ///
  /// Centraliza el ajuste: ningún widget decide por su cuenta cuánto brilla,
  /// así el modo claro no acaba con halos de intensidades dispares.
  List<BoxShadow> glow(
    Color color, {
    double alpha = 0.35,
    double blurRadius = 24,
    double spreadRadius = 0,
    Offset offset = Offset.zero,
  }) {
    final effective = alpha * glowStrength;
    if (effective < 0.02) return const [];
    return [
      BoxShadow(
        color: color.withValues(alpha: effective),
        blurRadius: blurRadius,
        spreadRadius: spreadRadius,
        offset: offset,
      ),
    ];
  }

  // --- ThemeExtension -------------------------------------------------------

  @override
  AppColors copyWith({
    Color? background,
    Color? backgroundAmbient,
    Color? surface,
    Color? surfaceElevated,
    Color? surfaceGlass,
    double? glassOpacity,
    Color? border,
    Color? borderStrong,
    Color? gaugeTrack,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? onBrand,
    Color? brand,
    Color? brandAlt,
    Color? brandEdge,
    Color? success,
    Color? warning,
    Color? danger,
    Color? info,
    Color? neutral,
    double? glowStrength,
    Color? shadow,
    Color? scrim,
    Color? inverseSurface,
    Color? onInverseSurface,
    ThermalPalette? thermal,
  }) => AppColors(
    background: background ?? this.background,
    backgroundAmbient: backgroundAmbient ?? this.backgroundAmbient,
    surface: surface ?? this.surface,
    surfaceElevated: surfaceElevated ?? this.surfaceElevated,
    surfaceGlass: surfaceGlass ?? this.surfaceGlass,
    glassOpacity: glassOpacity ?? this.glassOpacity,
    border: border ?? this.border,
    borderStrong: borderStrong ?? this.borderStrong,
    gaugeTrack: gaugeTrack ?? this.gaugeTrack,
    textPrimary: textPrimary ?? this.textPrimary,
    textSecondary: textSecondary ?? this.textSecondary,
    textMuted: textMuted ?? this.textMuted,
    onBrand: onBrand ?? this.onBrand,
    brand: brand ?? this.brand,
    brandAlt: brandAlt ?? this.brandAlt,
    brandEdge: brandEdge ?? this.brandEdge,
    success: success ?? this.success,
    warning: warning ?? this.warning,
    danger: danger ?? this.danger,
    info: info ?? this.info,
    neutral: neutral ?? this.neutral,
    glowStrength: glowStrength ?? this.glowStrength,
    shadow: shadow ?? this.shadow,
    scrim: scrim ?? this.scrim,
    inverseSurface: inverseSurface ?? this.inverseSurface,
    onInverseSurface: onInverseSurface ?? this.onInverseSurface,
    thermal: thermal ?? this.thermal,
  );

  /// Interpolación entre temas: Flutter la usa para animar el cambio de tema,
  /// de modo que pasar de claro a oscuro sea una transición y no un parpadeo.
  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    return AppColors(
      background: Color.lerp(background, other.background, t)!,
      backgroundAmbient: Color.lerp(
        backgroundAmbient,
        other.backgroundAmbient,
        t,
      )!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      surfaceGlass: Color.lerp(surfaceGlass, other.surfaceGlass, t)!,
      glassOpacity: _lerpDouble(glassOpacity, other.glassOpacity, t),
      border: Color.lerp(border, other.border, t)!,
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t)!,
      gaugeTrack: Color.lerp(gaugeTrack, other.gaugeTrack, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      onBrand: Color.lerp(onBrand, other.onBrand, t)!,
      brand: Color.lerp(brand, other.brand, t)!,
      brandAlt: Color.lerp(brandAlt, other.brandAlt, t)!,
      brandEdge: Color.lerp(brandEdge, other.brandEdge, t)!,
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      info: Color.lerp(info, other.info, t)!,
      neutral: Color.lerp(neutral, other.neutral, t)!,
      glowStrength: _lerpDouble(glowStrength, other.glowStrength, t),
      shadow: Color.lerp(shadow, other.shadow, t)!,
      scrim: Color.lerp(scrim, other.scrim, t)!,
      inverseSurface: Color.lerp(inverseSurface, other.inverseSurface, t)!,
      onInverseSurface: Color.lerp(
        onInverseSurface,
        other.onInverseSurface,
        t,
      )!,
      thermal: ThermalPalette.lerp(thermal, other.thermal, t),
    );
  }

  static double _lerpDouble(double a, double b, double t) => a + (b - a) * t;
}
