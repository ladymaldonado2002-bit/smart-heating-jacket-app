import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/motion.dart';
import '../foundation/status_pill.dart';

/// Medidor térmico circular. El instrumento principal de la app.
///
/// Es el mismo componente en Inicio y en Control —cambia el diámetro, no el
/// dibujo— para que el guardia no tenga que leer dos gráficos distintos que
/// dicen lo mismo.
///
/// ## Las cuatro capas de información
///
///  1. **Color** del arco, interpolado por [ThermalRamp] sobre la lectura.
///  2. **Longitud** del arco, que funciona igual sin percepción de color.
///  3. **Posición** de la punta respecto a las marcas de 30, 35 y 40 ºC.
///  4. **Cifra**, legible a distancia de brazo.
///
/// Nada depende sólo del color: a brillo mínimo y con filtro de luz azul, el
/// ámbar y el naranja se parecen, y la prenda se usa justo en esas condiciones.
///
/// ## El arco recorre la rampa, no un solo tono
///
/// El degradado del arco mapea cada ángulo a la temperatura que representa: la
/// parte baja arranca en el azul del frío y llega al ámbar del rango objetivo y
/// al naranja del tramo alto. Así la escala entera está a la vista aunque la
/// lectura actual sea una sola cifra, y la punta del arco *aterriza* en un
/// color que ya se veía venir en el carril.
///
/// ## Movimiento
///
/// * La lectura se asienta con [AppMotion.emphasized]: sobrepasa un poco y
///   vuelve, que es lo que hace una aguja real al detenerse. La cifra rueda con
///   el arco, no salta.
/// * Con sensor en vivo, el halo **respira** muy despacio. Es la señal de que
///   el dato está llegando ahora mismo, y se lee de reojo.
/// * Sin sensor, un barrido recorre el carril y el arco queda atenuado: el
///   instrumento se ve *esperando*, que es distinto de averiado.
///
/// Todo respeta el ajuste de movimiento reducido del sistema.
class ThermalGauge extends StatefulWidget {
  const ThermalGauge({
    super.key,
    required this.celsius,
    required this.isHeating,
    required this.isLiveData,
    this.diameter = AppSizing.gaugeDiameter,
    this.showBadge = true,
    this.showBandPill = true,
  });

  final double celsius;
  final bool isHeating;

  /// `false` mientras no haya llegado ninguna lectura del sensor.
  final bool isLiveData;

  final double diameter;
  final bool showBadge;
  final bool showBandPill;

  @override
  State<ThermalGauge> createState() => _ThermalGaugeState();
}

class _ThermalGaugeState extends State<ThermalGauge>
    with TickerProviderStateMixin {
  /// Respiración del halo mientras hay lectura en vivo.
  late final AnimationController _breath = AnimationController(
    vsync: this,
    duration: AppMotion.breath,
  );

  /// Barrido del estado sin datos.
  late final AnimationController _sweep = AnimationController(
    vsync: this,
    duration: AppMotion.sweep,
  );

  // Sin `initState`: arrancar los bucles allí exigiría leer el ajuste de
  // movimiento reducido del `MediaQuery`, y las dependencias heredadas todavía
  // no están resueltas en ese punto. `didChangeDependencies` se ejecuta justo
  // después del primer `initState` y además cada vez que ese ajuste cambia, así
  // que cubre el arranque y el cambio en caliente con un solo camino.

  @override
  void didUpdateWidget(ThermalGauge old) {
    super.didUpdateWidget(old);
    if (old.isLiveData != widget.isLiveData ||
        old.isHeating != widget.isHeating) {
      _syncControllers();
    }
  }

  /// Arranca y para los bucles según el estado.
  ///
  /// Un controlador animando toda la noche cuesta batería y un frame por
  /// vsync; aquí sólo corre el que tiene algo que comunicar, y nunca los dos a
  /// la vez porque los dos estados son excluyentes.
  void _syncControllers() {
    if (context.reduceMotion) {
      _breath.stop();
      _sweep.stop();
      return;
    }

    if (widget.isLiveData) {
      _sweep.stop();
      if (!_breath.isAnimating) _breath.repeat(reverse: true);
    } else {
      _breath.stop();
      if (!_sweep.isAnimating) _sweep.repeat();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // El ajuste de movimiento reducido puede cambiar con la app abierta.
    _syncControllers();
  }

  @override
  void dispose() {
    _breath.dispose();
    _sweep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final scale = widget.diameter / AppSizing.gaugeDiameter;

    return Semantics(
      container: true,
      label: 'Temperatura de la chompa',
      value:
          '${widget.celsius.round()} grados centígrados, '
          'rango ${ThermalRamp.bandOf(widget.celsius).label}'
          '${widget.isLiveData ? '' : ', sin lectura del sensor'}',
      child: ExcludeSemantics(
        // El medidor es lo único que se repinta en cada frame de la
        // respiración; aislarlo evita arrastrar a la pantalla entera.
        child: RepaintBoundary(
          child: SizedBox(
            width: widget.diameter,
            height: widget.diameter,
            child: TweenAnimationBuilder<double>(
              // Sin `begin`: al cambiar `end`, el widget interpola desde el
              // valor anterior. Con `begin` fijado —como estaba— el tween
              // arrancaba y terminaba en el mismo número y la lectura saltaba
              // de golpe: la animación existía en el código y no en pantalla.
              tween: Tween<double>(end: widget.celsius),
              duration: context.motion(AppMotion.slow),
              curve: context.motionCurve(AppMotion.emphasized),
              builder: (context, celsius, _) {
                // La lectura llega sin acotar, a propósito. El rebote de
                // `easeOutBack` puede sobrepasar los extremos de la escala y
                // eso no es problema: `colorAt` satura en rojo por encima del
                // límite de seguridad y `progressAt` acota el arco a 0..1.
                //
                // Acotar aquí el número sería el error caro: a 47 ºC la cifra
                // marcaría 45 y el aviso de sobrecalentamiento perdería
                // justamente el dato que lo justifica.
                final color = colors.thermal.colorAt(celsius);

                return AnimatedBuilder(
                  animation: Listenable.merge([_breath, _sweep]),
                  builder: (context, __) => Stack(
                    alignment: Alignment.center,
                    children: [
                      _Halo(
                        diameter: widget.diameter,
                        color: color,
                        intensity: _haloIntensity,
                        scale: scale,
                      ),
                      CustomPaint(
                        size: Size.square(widget.diameter),
                        painter: _GaugePainter(
                          celsius: celsius,
                          palette: colors.thermal,
                          trackColor: colors.gaugeTrack,
                          headColor: colors.surface,
                          strokeWidth: AppSizing.gaugeStroke * scale,
                          // Sin sensor el arco se apaga a un tercio: sigue
                          // diciendo qué se leyó por última vez, pero deja de
                          // afirmar que eso es lo que pasa ahora.
                          valueOpacity: widget.isLiveData ? 1.0 : 0.34,
                          sweepPhase: widget.isLiveData ? null : _sweep.value,
                        ),
                      ),
                      _GaugeCenter(
                        celsius: celsius,
                        band: ThermalRamp.bandOf(celsius),
                        color: color,
                        scale: scale,
                        isLiveData: widget.isLiveData,
                        showBadge: widget.showBadge,
                        showBandPill: widget.showBandPill,
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  /// Intensidad del halo, 0..1.
  ///
  /// Tres niveles: apagado sin datos, respiración suave con sensor en vivo, y
  /// respiración amplia mientras la resistencia calienta. El salto entre los
  /// dos últimos es lo que distingue "estoy midiendo" de "estoy calentando".
  double get _haloIntensity {
    if (!widget.isLiveData) return 0;
    final breath = _breath.value;
    return widget.isHeating ? 0.45 + breath * 0.40 : 0.18 + breath * 0.12;
  }
}

/// Halo de calor detrás del arco.
class _Halo extends StatelessWidget {
  const _Halo({
    required this.diameter,
    required this.color,
    required this.intensity,
    required this.scale,
  });

  final double diameter;
  final Color color;
  final double intensity;
  final double scale;

  @override
  Widget build(BuildContext context) {
    if (intensity <= 0) return const SizedBox.shrink();

    return IgnorePointer(
      child: Container(
        width: diameter * 0.82,
        height: diameter * 0.82,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: context.colors.glow(
            color,
            alpha: intensity * 0.55,
            blurRadius: 60 * scale,
            spreadRadius: 6 * scale,
          ),
        ),
      ),
    );
  }
}

/// Contenido central: cifra, unidad, banda y origen del dato.
class _GaugeCenter extends StatelessWidget {
  const _GaugeCenter({
    required this.celsius,
    required this.band,
    required this.color,
    required this.scale,
    required this.isLiveData,
    required this.showBadge,
    required this.showBandPill,
  });

  final double celsius;
  final ThermalBand band;
  final Color color;
  final double scale;
  final bool isLiveData;
  final bool showBadge;
  final bool showBandPill;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showBadge) ...[
          AnimatedSwitcher(
            duration: context.motion(AppMotion.base),
            switchInCurve: AppMotion.enter,
            switchOutCurve: AppMotion.exit,
            child: StatusPill(
              // La clave hace que el cambio de estado sea una transición y no
              // un reemplazo instantáneo del texto dentro de la misma píldora.
              key: ValueKey(isLiveData),
              label: isLiveData ? 'EN VIVO' : 'SIN DATOS',
              color: isLiveData
                  ? context.colors.success
                  : context.colors.textMuted,
              icon: isLiveData
                  ? Icons.sensors_rounded
                  : Icons.sensors_off_rounded,
              dense: true,
            ),
          ),
          SizedBox(height: AppSizing.space12 * scale),
        ],

        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${celsius.round()}',
              style: context.type.gaugeReading.copyWith(
                fontSize: context.type.gaugeReading.fontSize! * scale,
                // Cifras tabulares: sin esto, al rodar de 19 a 20 el número
                // cambia de ancho y el bloque entero se desplaza. En un
                // instrumento, que la lectura "baile" lo hace parecer impreciso.
                fontFeatures: const [FontFeature.tabularFigures()],
                color: isLiveData
                    ? context.colors.textPrimary
                    : context.colors.textSecondary,
              ),
            ),
            Padding(
              padding: EdgeInsets.only(top: 14 * scale, left: 3),
              child: Text(
                'ºC',
                style: context.type.sectionTitle.copyWith(
                  color: context.colors.textSecondary,
                  fontSize: context.type.sectionTitle.fontSize! * scale,
                ),
              ),
            ),
          ],
        ),

        if (showBandPill) ...[
          SizedBox(height: AppSizing.space8 * scale),
          AnimatedOpacity(
            opacity: isLiveData ? 1 : 0.55,
            duration: context.motion(AppMotion.base),
            child: StatusPill(
              label: band.label.toUpperCase(),
              color: color,
              icon: band.icon,
              dense: scale < 0.8,
            ),
          ),
        ],
      ],
    );
  }
}

class _GaugePainter extends CustomPainter {
  const _GaugePainter({
    required this.celsius,
    required this.palette,
    required this.trackColor,
    required this.headColor,
    required this.strokeWidth,
    required this.valueOpacity,
    required this.sweepPhase,
  });

  final double celsius;

  /// Los painters no tienen `BuildContext`, así que la paleta del tema entra
  /// por constructor y se compara en [shouldRepaint] para que el medidor se
  /// repinte al cambiar de tema.
  final ThermalPalette palette;

  final Color trackColor;

  /// Relleno del punto de la punta del arco: la superficie del tema, para que
  /// sobre fondo claro no desaparezca.
  final Color headColor;

  final double strokeWidth;

  /// Opacidad del arco de valor. Menor a 1 cuando no hay sensor.
  final double valueOpacity;

  /// Fase 0..1 del barrido de "sin datos", o `null` si hay sensor.
  final double? sweepPhase;

  /// Grados a los que se dibuja una marca sobre el carril.
  static const List<double> bandMarks = [
    ThermalRamp.optimalMin,
    ThermalRamp.optimalMax,
    ThermalRamp.safetyMax,
  ];

  /// Arco abierto por abajo: de las 7 a las 5 en punto.
  static const double _startAngle = math.pi * 0.75;
  static const double _sweepAngle = math.pi * 1.5;

  /// Muestras del degradado del carril.
  ///
  /// Doce tramos bastan para que la transición se lea continua; más paradas no
  /// se distinguen y encarecen el shader en cada frame de la respiración.
  static const int _rampSteps = 12;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(strokeWidth / 2 + 6);
    final progress = ThermalRamp.progressAt(celsius);

    _paintTrack(canvas, rect);
    _paintBandTicks(canvas, rect);

    if (progress > 0) {
      _paintValueArc(canvas, rect, progress);
      _paintHead(canvas, rect, progress);
    }

    final phase = sweepPhase;
    if (phase != null) _paintScanning(canvas, rect, phase);
  }

  /// Carril de fondo.
  void _paintTrack(Canvas canvas, Rect rect) {
    canvas.drawArc(
      rect,
      _startAngle,
      _sweepAngle,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..color = trackColor,
    );
  }

  /// Arco de valor, teñido por la rampa a lo largo de su recorrido.
  void _paintValueArc(Canvas canvas, Rect rect, double progress) {
    final colors = <Color>[];
    final stops = <double>[];

    for (var i = 0; i <= _rampSteps; i++) {
      final t = i / _rampSteps;
      final degrees =
          ThermalRamp.displayMin +
          t * (ThermalRamp.displayMax - ThermalRamp.displayMin);

      // La opacidad crece a lo largo del arco: el arranque se funde con el
      // carril y la punta es el punto más sólido, que es donde debe ir el ojo.
      colors.add(
        palette
            .colorAt(degrees)
            .withValues(alpha: (0.45 + 0.55 * t) * valueOpacity),
      );
      stops.add(t);
    }

    canvas.drawArc(
      rect,
      _startAngle,
      _sweepAngle * progress,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..shader = SweepGradient(
          // El degradado cubre el arco completo, no sólo la parte pintada: así
          // el color de cada ángulo es siempre el de su temperatura, y la punta
          // no cambia de tono al crecer el arco.
          endAngle: _sweepAngle,
          colors: colors,
          stops: stops,
          transform: const GradientRotation(_startAngle),
        ).createShader(rect),
    );
  }

  /// Punto luminoso en la punta del arco: la aguja del instrumento.
  void _paintHead(Canvas canvas, Rect rect, double progress) {
    final angle = _startAngle + _sweepAngle * progress;
    final center = rect.center;
    final radius = rect.width / 2;
    final head = Offset(
      center.dx + radius * math.cos(angle),
      center.dy + radius * math.sin(angle),
    );
    final color = palette.colorAt(celsius);

    canvas
      ..drawCircle(
        head,
        strokeWidth * 0.9,
        Paint()
          ..color = color.withValues(alpha: 0.30 * valueOpacity)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
      )
      ..drawCircle(
        head,
        strokeWidth * 0.26,
        Paint()..color = headColor.withValues(alpha: valueOpacity),
      );
  }

  /// Barrido del estado "sin datos".
  ///
  /// Un segmento corto recorre el carril en bucle. Comunica "esperando lectura"
  /// sin usar un spinner, que en una pantalla de instrumento se lee como *la
  /// app está cargando* en lugar de *el sensor todavía no habla*.
  void _paintScanning(Canvas canvas, Rect rect, double phase) {
    const segment = 0.18;
    // El barrido entra y sale por los extremos en lugar de aparecer a medias.
    final start = _sweepAngle * (phase * (1 + segment) - segment);
    final clippedStart = math.max(start, 0.0);
    final end = math.min(start + _sweepAngle * segment, _sweepAngle);
    if (end <= clippedStart) return;

    final color = palette.colorAt(celsius);

    canvas.drawArc(
      rect,
      _startAngle + clippedStart,
      end - clippedStart,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..shader = SweepGradient(
          endAngle: end - clippedStart,
          colors: [
            color.withValues(alpha: 0.0),
            color.withValues(alpha: 0.22),
            color.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.5, 1.0],
          transform: GradientRotation(_startAngle + clippedStart),
        ).createShader(rect),
    );
  }

  void _paintBandTicks(Canvas canvas, Rect rect) {
    for (final mark in bandMarks) {
      final angle = _startAngle + _sweepAngle * ThermalRamp.progressAt(mark);
      final center = rect.center;
      final outer = rect.width / 2 + strokeWidth / 2 + 4;
      final inner = outer + 7;

      canvas.drawLine(
        Offset(
          center.dx + outer * math.cos(angle),
          center.dy + outer * math.sin(angle),
        ),
        Offset(
          center.dx + inner * math.cos(angle),
          center.dy + inner * math.sin(angle),
        ),
        Paint()
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round
          ..color = palette.colorAt(mark).withValues(alpha: 0.55),
      );
    }
  }

  @override
  bool shouldRepaint(_GaugePainter old) =>
      old.celsius != celsius ||
      old.palette != palette ||
      old.trackColor != trackColor ||
      old.headColor != headColor ||
      old.strokeWidth != strokeWidth ||
      old.valueOpacity != valueOpacity ||
      old.sweepPhase != sweepPhase;
}
