import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/motion.dart';

/// Ondas concéntricas que salen del ícono mientras se busca la chompa.
///
/// Sustituye al latido de escala que tenía la tarjeta de conexión. La
/// diferencia es de significado, no de estilo: un ícono que late dice *estoy
/// ocupado*; unas ondas que salen hacia fuera dicen *estoy buscando ahí
/// afuera*, que es exactamente lo que hace la radio. En una app que enlaza con
/// un objeto físico, esa distinción evita la pregunta "¿se colgó?".
///
/// ## Dos ondas, desfasadas
///
/// Con una sola, el gesto se lee como un parpadeo. Con dos separadas media
/// vuelta hay siempre una onda en pantalla y la señal se percibe continua, que
/// es lo que transmite "sigue buscando" durante los segundos que tarda un
/// escaneo BLE.
///
/// Las ondas se dibujan **detrás** del ícono y sin afectar al tamaño del
/// widget: la fila de la tarjeta no se mueve al empezar o terminar la búsqueda.
class ScanPulse extends StatefulWidget {
  const ScanPulse({
    super.key,
    required this.child,
    required this.color,
    this.isScanning = true,
    this.maxRadius = 34,
  });

  /// El ícono sobre el que se centran las ondas.
  final Widget child;

  final Color color;

  /// Cuando es `false`, el hijo se dibuja tal cual y no queda ningún
  /// controlador vivo.
  final bool isScanning;

  /// Radio al que se desvanece la onda.
  final double maxRadius;

  @override
  State<ScanPulse> createState() => _ScanPulseState();
}

class _ScanPulseState extends State<ScanPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppMotion.sweep,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(ScanPulse old) {
    super.didUpdateWidget(old);
    if (old.isScanning != widget.isScanning) _sync();
  }

  void _sync() {
    if (widget.isScanning && !context.reduceMotion) {
      if (!_controller.isAnimating) _controller.repeat();
    } else {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isScanning || context.reduceMotion) return widget.child;

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        child: widget.child,
        builder: (context, child) => CustomPaint(
          painter: _RipplePainter(
            phase: _controller.value,
            color: widget.color,
            maxRadius: widget.maxRadius,
            // El resplandor del tema claro es una fracción del oscuro; las
            // ondas siguen esa misma regla en lugar de tener su propio ajuste.
            strength: context.colors.glowStrength,
          ),
          child: child,
        ),
      ),
    );
  }
}

class _RipplePainter extends CustomPainter {
  const _RipplePainter({
    required this.phase,
    required this.color,
    required this.maxRadius,
    required this.strength,
  });

  final double phase;
  final Color color;
  final double maxRadius;
  final double strength;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final start = size.shortestSide / 2;

    for (final offset in const [0.0, 0.5]) {
      final t = (phase + offset) % 1.0;
      final radius = start + (maxRadius - start) * t;
      // La onda nace opaca y se apaga al expandirse: la energía se reparte en
      // una circunferencia cada vez mayor, igual que una señal real.
      final alpha = (1 - t) * 0.45 * strength;
      if (alpha <= 0.01) continue;

      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = color.withValues(alpha: alpha),
      );
    }
  }

  @override
  bool shouldRepaint(_RipplePainter old) =>
      old.phase != phase ||
      old.color != color ||
      old.maxRadius != maxRadius ||
      old.strength != strength;
}
