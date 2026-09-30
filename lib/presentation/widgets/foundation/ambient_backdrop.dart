import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/motion.dart';

/// Fondo de pantalla con profundidad, teñido por el estado térmico.
///
/// Sustituye al `Container` con degradado lineal que llevaba cada pantalla. La
/// diferencia no es decorativa: un relleno plano —aunque sea un degradado de
/// arriba abajo— deja el medidor *pegado encima* del fondo. Con un halo radial
/// detrás del instrumento, la pantalla gana un centro óptico y la lectura
/// parece iluminar lo que tiene alrededor, que es como se comporta un
/// instrumento encendido en la oscuridad.
///
/// ## Dos capas, no una
///
///  1. **Veladura superior** ([AppColors.ambientBackdrop]): el acento tiñe el
///     borde alto de la pantalla, bajo la barra de estado.
///  2. **Halo radial** ([AppColors.ambientHalo]): un volumen suave centrado
///     donde está el medidor.
///
/// El halo se **anima** con el color: al subir la temperatura, el fondo entero
/// migra del azul al ámbar junto con el arco. Es el gesto que hace que la app
/// "suba de temperatura" en bloque en lugar de tener un widget de color y el
/// resto neutro.
///
/// ## Coste
///
/// Son dos degradados en el fondo, sin desenfoque ni capa de composición
/// adicional, y el widget está bajo un [RepaintBoundary] propio: el repintado
/// del fondo al cambiar de color no arrastra a la lista que va encima.
class AmbientBackdrop extends StatelessWidget {
  const AmbientBackdrop({
    super.key,
    required this.accent,
    required this.child,
    this.haloAlignment = const Alignment(0, -0.45),
    this.haloScale = 1.3,
    this.showHalo = true,
  });

  /// Color del estado actual. Normalmente la lectura térmica.
  final Color accent;

  /// Dónde se centra el halo. Por defecto, algo por encima del centro: es
  /// donde cae el medidor en Inicio y en Control.
  final Alignment haloAlignment;

  /// Tamaño del halo respecto al ancho de la pantalla.
  final double haloScale;

  /// Las pantallas sin instrumento (formularios, listas) llevan sólo la
  /// veladura: un halo sin nada que iluminar es una mancha.
  final bool showHalo;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return DecoratedBox(
      decoration: BoxDecoration(gradient: colors.ambientBackdrop(accent)),
      child: Stack(
        children: [
          if (showHalo)
            Positioned.fill(
              child: RepaintBoundary(
                child: IgnorePointer(
                  child: Align(
                    alignment: haloAlignment,
                    child: FractionallySizedBox(
                      widthFactor: haloScale,
                      heightFactor: haloScale * 0.75,
                      child: AnimatedContainer(
                        // El fondo sigue al color térmico con la misma curva
                        // que el arco, para que los dos lleguen a la vez.
                        duration: context.motion(AppMotion.slow),
                        curve: AppMotion.standard,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: colors.ambientHalo(accent),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          child,
        ],
      ),
    );
  }
}
