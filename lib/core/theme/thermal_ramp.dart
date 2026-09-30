import 'package:flutter/material.dart';

/// Banda térmica según la norma de uso del prototipo.
///
/// Los cortes salen del proyecto de titulación: el rango objetivo dentro de la
/// prenda es 30–40 ºC, con riesgo por encima de 40 ºC.
enum ThermalBand {
  /// Por debajo del confort: la prenda aún no calienta lo suficiente.
  bajo,

  /// Rango objetivo del prototipo.
  optimo,

  /// Por encima del objetivo pero dentro del límite de seguridad.
  alto,

  /// Sobrecalentamiento: hay que bajar el nivel.
  riesgo;

  String get label => switch (this) {
    ThermalBand.bajo => 'Bajo',
    ThermalBand.optimo => 'Óptimo',
    ThermalBand.alto => 'Alto controlado',
    ThermalBand.riesgo => 'Riesgo',
  };

  String get range => switch (this) {
    ThermalBand.bajo => 'Menos de 30 ºC',
    ThermalBand.optimo => '30 – 35 ºC',
    ThermalBand.alto => '35.1 – 40 ºC',
    ThermalBand.riesgo => 'Más de 40 ºC',
  };

  /// Ícono acompañante: la banda nunca se codifica sólo por color.
  IconData get icon => switch (this) {
    ThermalBand.bajo => Icons.ac_unit_rounded,
    ThermalBand.optimo => Icons.check_circle_rounded,
    ThermalBand.alto => Icons.local_fire_department_rounded,
    ThermalBand.riesgo => Icons.warning_amber_rounded,
  };

  bool get isDangerous => this == ThermalBand.riesgo;
}

/// Escala térmica: umbrales y clasificación.
///
/// Es **lógica de dominio visual pura y sin color**: los grados a los que
/// empieza cada banda no dependen del tema. Por eso vive separada de
/// [ThermalPalette], que sí cambia entre claro y oscuro.
class ThermalRamp {
  const ThermalRamp._();

  /// Umbrales en ºC.
  static const double tempered = 20.0;
  static const double optimalMin = 30.0;
  static const double optimalMax = 35.0;
  static const double safetyMax = 40.0;

  /// Extremos de la escala visible del medidor.
  static const double displayMin = 10.0;
  static const double displayMax = 45.0;

  static ThermalBand bandOf(double celsius) {
    if (celsius > safetyMax) return ThermalBand.riesgo;
    if (celsius > optimalMax) return ThermalBand.alto;
    if (celsius >= optimalMin) return ThermalBand.optimo;
    return ThermalBand.bajo;
  }

  /// Progreso 0..1 dentro de la escala visible del medidor.
  static double progressAt(double celsius) =>
      ((celsius - displayMin) / (displayMax - displayMin)).clamp(0.0, 1.0);
}

/// Colores de la rampa térmica para un tema concreto.
///
/// Traduce grados centígrados a color: es el lenguaje visual central de la app.
/// Todo lo que depende de la temperatura (arco del medidor, glow, píldoras,
/// bandas del gráfico) saca su color de aquí, de modo que la app entera "sube
/// de temperatura" a la vez.
///
/// Existe una instancia por tema porque los mismos grados necesitan tonos
/// distintos según el fondo: sobre blanco, el cian y el ámbar claros del modo
/// oscuro pierden contraste, así que la variante clara usa versiones más
/// profundas y saturadas.
///
/// Se accede vía `context.colors.thermal`.
@immutable
class ThermalPalette {
  /// Gris del estado apagado (`heat.off`): la prenda no calienta.
  ///
  /// Forma parte de la rampa y no de los grises de texto porque es una lectura
  /// térmica más —"cero calor"— y tiene que teñir los mismos elementos que las
  /// otras cuatro: la píldora de nivel, el punto del selector, el arco del
  /// medidor en reposo.
  final Color off;

  final Color coldFrom;
  final Color coldTo;
  final Color warmFrom;
  final Color warmTo;
  final Color hotFrom;
  final Color hotTo;
  final Color riskFrom;
  final Color riskTo;

  const ThermalPalette({
    required this.off,
    required this.coldFrom,
    required this.coldTo,
    required this.warmFrom,
    required this.warmTo,
    required this.hotFrom,
    required this.hotTo,
    required this.riskFrom,
    required this.riskTo,
  });

  /// Paleta del modo oscuro, sobre el fondo azul-petróleo #0B1017.
  static const dark = ThermalPalette(
    off: Color(0xFF6B7688),
    coldFrom: Color(0xFF38BDF8),
    coldTo: Color(0xFF0EA5E9),
    warmFrom: Color(0xFFFBBF24),
    warmTo: Color(0xFFF59E0B),
    hotFrom: Color(0xFFFB7A3C),
    hotTo: Color(0xFFF97316),
    riskFrom: Color(0xFFF87171),
    riskTo: Color(0xFFDC2626),
  );

  /// Paleta del modo claro: cada parada baja uno o dos escalones de luminosidad
  /// para mantener el contraste contra el papel cálido #F5F7FA. La prueba de
  /// contraste lo verifica parada por parada; no es una impresión, es un
  /// requisito que falla el build si se rompe.
  static const light = ThermalPalette(
    // #94A3B8 (el del brief) da 2,39:1 sobre el papel: el estado "apagado"
    // desaparecería justo para quien peor ve. Baja hasta 3,07:1 contra el
    // fondo claro actual.
    off: Color(0xFF7689A4),
    coldFrom: Color(0xFF0284C7),
    coldTo: Color(0xFF0369A1),
    // #D97706 se queda en 2,97:1 sobre el papel; este tono lo sube a 3,08:1
    // contra el fondo claro actual, que es cumplir o no cumplir.
    warmFrom: Color(0xFFCB7006),
    warmTo: Color(0xFFB45309),
    hotFrom: Color(0xFFEA580C),
    hotTo: Color(0xFFC2410C),
    riskFrom: Color(0xFFDC2626),
    riskTo: Color(0xFFB91C1C),
  );

  /// Color continuo para una lectura concreta.
  ///
  /// Interpola tramo a tramo en lugar de devolver un color fijo por banda: a
  /// 32 ºC y a 34 ºC el arco no se ve igual, y ese matiz es lo que hace que la
  /// lectura se perciba viva en lugar de escalonada.
  Color colorAt(double celsius) {
    if (celsius <= ThermalRamp.tempered) {
      final t =
          ((celsius - ThermalRamp.displayMin) /
                  (ThermalRamp.tempered - ThermalRamp.displayMin))
              .clamp(0.0, 1.0);
      return Color.lerp(coldFrom, coldTo, t)!;
    }
    if (celsius < ThermalRamp.optimalMin) {
      // Tramo templado: transición frío → cálido.
      final t =
          (celsius - ThermalRamp.tempered) /
          (ThermalRamp.optimalMin - ThermalRamp.tempered);
      return Color.lerp(coldTo, warmFrom, t)!;
    }
    if (celsius <= ThermalRamp.optimalMax) {
      final t =
          (celsius - ThermalRamp.optimalMin) /
          (ThermalRamp.optimalMax - ThermalRamp.optimalMin);
      return Color.lerp(warmFrom, warmTo, t)!;
    }
    if (celsius <= ThermalRamp.safetyMax) {
      final t =
          (celsius - ThermalRamp.optimalMax) /
          (ThermalRamp.safetyMax - ThermalRamp.optimalMax);
      return Color.lerp(hotFrom, hotTo, t)!;
    }
    // Más allá del límite de seguridad se satura en rojo a los 45 ºC.
    final t = ((celsius - ThermalRamp.safetyMax) / 5).clamp(0.0, 1.0);
    return Color.lerp(riskFrom, riskTo, t)!;
  }

  /// Par de colores para degradados (arco del medidor, botones, glow).
  (Color, Color) pairAt(double celsius) {
    final base = colorAt(celsius);
    return switch (ThermalRamp.bandOf(celsius)) {
      ThermalBand.bajo => (base, coldTo),
      ThermalBand.optimo => (base, warmTo),
      ThermalBand.alto => (base, hotTo),
      ThermalBand.riesgo => (base, riskTo),
    };
  }

  LinearGradient gradientAt(double celsius) {
    final (from, to) = pairAt(celsius);
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [from, to],
    );
  }

  // --- Claves semánticas ----------------------------------------------------
  //
  // Los nombres `coldFrom`/`warmTo`… describen *paradas de un degradado*, que es
  // lo que necesita el arco del medidor. Estos cinco describen *estados*, que es
  // lo que necesitan una píldora, un punto de selección o una leyenda. Son la
  // misma paleta vista desde los dos lados, y existen los dos nombres para que
  // ningún widget tenga que saber que "óptimo" es la parada `warmFrom`.

  /// `heat.off` — apagado, sin demanda de calor.
  Color get heatOff => off;

  /// `heat.low` — por debajo del rango objetivo.
  Color get heatLow => coldFrom;

  /// `heat.optimal` — dentro de 30–35 ºC.
  Color get heatOptimal => warmFrom;

  /// `heat.high` — por encima del objetivo, aún dentro del límite.
  Color get heatHigh => hotFrom;

  /// `heat.risk` — por encima de 40 ºC.
  Color get heatRisk => riskFrom;

  /// Color representativo de una banda, para leyendas y selectores donde no hay
  /// una lectura concreta sino una categoría.
  Color colorOfBand(ThermalBand band) => switch (band) {
    ThermalBand.bajo => heatLow,
    ThermalBand.optimo => heatOptimal,
    ThermalBand.alto => heatHigh,
    ThermalBand.riesgo => heatRisk,
  };

  LinearGradient gradientOfBand(ThermalBand band) => switch (band) {
    ThermalBand.bajo => LinearGradient(colors: [coldFrom, coldTo]),
    ThermalBand.optimo => LinearGradient(colors: [warmFrom, warmTo]),
    ThermalBand.alto => LinearGradient(colors: [hotFrom, hotTo]),
    ThermalBand.riesgo => LinearGradient(colors: [riskFrom, riskTo]),
  };

  /// Interpolación entre paletas, para que el cambio de tema sea continuo.
  static ThermalPalette lerp(ThermalPalette a, ThermalPalette b, double t) =>
      ThermalPalette(
        off: Color.lerp(a.off, b.off, t)!,
        coldFrom: Color.lerp(a.coldFrom, b.coldFrom, t)!,
        coldTo: Color.lerp(a.coldTo, b.coldTo, t)!,
        warmFrom: Color.lerp(a.warmFrom, b.warmFrom, t)!,
        warmTo: Color.lerp(a.warmTo, b.warmTo, t)!,
        hotFrom: Color.lerp(a.hotFrom, b.hotFrom, t)!,
        hotTo: Color.lerp(a.hotTo, b.hotTo, t)!,
        riskFrom: Color.lerp(a.riskFrom, b.riskFrom, t)!,
        riskTo: Color.lerp(a.riskTo, b.riskTo, t)!,
      );
}
