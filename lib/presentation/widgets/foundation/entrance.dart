import 'package:flutter/material.dart';

import '../../../core/theme/motion.dart';

/// Entrada escalonada de una lista de tarjetas.
///
/// Cada elemento aparece con un desvanecido y un desplazamiento vertical corto,
/// desfasado respecto al anterior. El efecto no es decorativo: una pantalla
/// entera que aparece de golpe obliga al ojo a elegir por dónde empezar, y una
/// cascada de arriba abajo **dicta el orden de lectura** —conexión, turno,
/// medidor, métricas— sin necesidad de números ni flechas.
///
/// ## Por qué 12 px y 50 ms
///
/// El desplazamiento es corto a propósito: lo justo para que el ojo detecte
/// dirección, no para recorrer la pantalla. Y con 50 ms de desfase, seis
/// tarjetas terminan de entrar en 300 ms, por debajo del cuarto de segundo a
/// partir del cual una interfaz empieza a sentirse lenta.
///
/// ## Una sola vez
///
/// La animación corre al montar y no vuelve a ocurrir: al desplazar la lista o
/// al cambiar un dato, las tarjetas ya están donde estaban. Una entrada que se
/// repite cada vez que un valor cambia convertiría el Dashboard en un cartel
/// parpadeante durante una jornada de doce horas.
class Entrance extends StatelessWidget {
  const Entrance({
    super.key,
    required this.index,
    required this.child,
    this.offset = AppMotion.enterOffset,
  });

  /// Posición del elemento en la secuencia. Determina su desfase.
  final int index;

  /// Desplazamiento vertical inicial, en píxeles lógicos.
  final double offset;

  final Widget child;

  /// Tope del escalonado.
  ///
  /// A partir del octavo elemento el desfase deja de crecer: si no, el último
  /// de una lista de treinta entraría segundo y medio después del primero, y
  /// para entonces el usuario ya está tocando la pantalla.
  static const int maxStaggered = 8;

  @override
  Widget build(BuildContext context) {
    if (context.reduceMotion) return child;

    final delay = AppMotion.stagger * index.clamp(0, maxStaggered);

    return _EntranceAnimation(
      // La clave por índice evita que al reordenarse la lista un elemento
      // herede la animación a medias del que ocupaba su sitio.
      key: ValueKey(index),
      delay: delay,
      offset: offset,
      child: child,
    );
  }
}

class _EntranceAnimation extends StatefulWidget {
  const _EntranceAnimation({
    super.key,
    required this.delay,
    required this.offset,
    required this.child,
  });

  final Duration delay;
  final double offset;
  final Widget child;

  @override
  State<_EntranceAnimation> createState() => _EntranceAnimationState();
}

class _EntranceAnimationState extends State<_EntranceAnimation>
    with SingleTickerProviderStateMixin {
  /// El controlador cubre desfase **y** animación, y el `Interval` decide
  /// dónde empieza realmente el movimiento.
  ///
  /// La versión anterior usaba `Future.delayed` para arrancar más tarde, con la
  /// idea de que el controlador no girara durante la espera. Costaba un timer
  /// suelto por elemento, y al desplazar una lista larga —treinta y cinco
  /// guardias— esos timers sobrevivían al widget que los creó: la prueba de
  /// estrés lo detectó como "A Timer is still pending after the widget tree was
  /// disposed".
  ///
  /// Un `AnimationController` no tiene ese problema: se cancela solo al
  /// liberarse, porque el propio `State` es su dueño. Lo que cuesta es tener el
  /// ticker girando durante el desfase, y eso son como mucho 400 ms al entrar
  /// en la pantalla.
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.delay + AppMotion.base,
  );

  late final Animation<double> _animation = CurvedAnimation(
    parent: _controller,
    curve: Interval(
      widget.delay.inMicroseconds /
          (widget.delay + AppMotion.base).inMicroseconds,
      1,
      curve: AppMotion.enter,
    ),
  );

  @override
  void initState() {
    super.initState();
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      // El hijo se construye una vez y se reutiliza en cada frame: lo que
      // cambia es la opacidad y la traslación, no el árbol.
      child: widget.child,
      builder: (context, child) => Opacity(
        opacity: _animation.value,
        child: Transform.translate(
          offset: Offset(0, widget.offset * (1 - _animation.value)),
          child: child,
        ),
      ),
    );
  }
}

/// Aplica [Entrance] a una lista de hijos, numerándolos por su posición.
///
/// Evita tener que escribir el índice a mano en cada tarjeta, que es la forma
/// segura de que dos elementos acaben con el mismo desfase tras una
/// reordenación.
List<Widget> staggered(List<Widget> children, {int from = 0}) => [
  for (var i = 0; i < children.length; i++)
    Entrance(index: from + i, child: children[i]),
];
