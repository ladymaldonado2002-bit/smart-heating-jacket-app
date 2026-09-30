import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/motion.dart';

/// Jerarquía visual del botón.
enum GradientButtonVariant {
  /// Relleno con degradado. Una sola acción primaria por pantalla.
  filled,

  /// Contorno sobre vidrio. Acciones secundarias.
  outlined,
}

/// Botón primario del sistema de diseño.
///
/// Alto mínimo 72px, esquinas full-round, degradado de marca (o del color de
/// estado que se le pase) y háptico en cada pulsación. El háptico no es un
/// adorno: de noche, con guantes y sin mirar la pantalla, es la única
/// confirmación fiable de que el toque se registró.
///
/// ## Por qué además se hunde al pulsar
///
/// El háptico confirma al dedo, pero no al ojo. Con guantes gruesos —el
/// escenario de esta app— el tacto llega amortiguado, así que el botón baja a
/// 0,97 mientras está presionado: un gesto de 180 ms que dice "te oí" antes de
/// que la acción termine. Es la única animación de la app que ocurre *durante*
/// el toque y no después, y por eso usa la duración más corta del sistema.
class GradientButton extends StatefulWidget {
  const GradientButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.variant = GradientButtonVariant.filled,
    this.gradient,
    this.isLoading = false,
    this.expand = true,
    this.height = AppSizing.primaryButtonHeight,
  });

  final String label;

  /// `null` deshabilita el botón.
  final VoidCallback? onPressed;

  final IconData? icon;
  final GradientButtonVariant variant;

  /// Degradado propio. Por defecto, el de marca.
  final Gradient? gradient;

  final bool isLoading;
  final bool expand;
  final double height;

  /// Lado del ícono. Constante porque el hueco espejo de la derecha tiene que
  /// medir exactamente lo mismo; si los dos números se separan, la simetría se
  /// rompe sin que nada falle.
  static const double iconSize = 24;

  @override
  State<GradientButton> createState() => _GradientButtonState();
}

class _GradientButtonState extends State<GradientButton> {
  bool _pressed = false;

  bool get _enabled => widget.onPressed != null && !widget.isLoading;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.label;
    final icon = widget.icon;
    final isLoading = widget.isLoading;
    final expand = widget.expand;
    final height = widget.height;
    final effectiveGradient = widget.gradient ?? context.colors.brandGradient;
    final isFilled = widget.variant == GradientButtonVariant.filled;

    final accent = effectiveGradient.colors.first;
    final foreground = !_enabled
        ? context.colors.textMuted
        : (isFilled ? context.colors.onBrand : context.colors.textPrimary);

    return Semantics(
      button: true,
      enabled: _enabled,
      label: label,
      child: ExcludeSemantics(
        child: AnimatedScale(
          scale: _pressed && _enabled ? 0.97 : 1.0,
          duration: context.motion(AppMotion.fast),
          curve: AppMotion.standard,
          child: SizedBox(
            width: expand ? double.infinity : null,
            height: height,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppSizing.radiusPill),
                gradient: isFilled && _enabled ? effectiveGradient : null,
                color: isFilled
                    ? (_enabled ? null : context.colors.surfaceGlass)
                    : context.colors.surfaceGlass.withValues(alpha: 0.6),
                border: isFilled
                    // Filo del relleno de marca: en claro es lo que hace
                    // perceptible el borde del botón; en oscuro el token es
                    // transparente y no dibuja nada.
                    ? (context.colors.brandEdge.a == 0
                          ? null
                          : Border.all(color: context.colors.brandEdge))
                    : Border.all(
                        color: _enabled
                            ? accent.withValues(alpha: 0.55)
                            : context.colors.border,
                        width: 1.5,
                      ),
                boxShadow: isFilled && _enabled
                    ? [
                        BoxShadow(
                          color: accent.withValues(alpha: 0.38),
                          blurRadius: AppSizing.glowBlurSoft,
                          offset: const Offset(0, 8),
                        ),
                      ]
                    : null,
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppSizing.radiusPill),
                  onTap: _enabled
                      ? () {
                          HapticFeedback.mediumImpact();
                          widget.onPressed!();
                        }
                      : null,
                  // Los tres callbacks, no sólo `onTapDown`: sin `onTapCancel` el
                  // botón se queda hundido cuando el dedo se desliza fuera, que
                  // es lo que pasa cuando alguien se arrepiente a medio toque.
                  onTapDown: _enabled ? (_) => _setPressed(true) : null,
                  onTapUp: _enabled ? (_) => _setPressed(false) : null,
                  onTapCancel: _enabled ? () => _setPressed(false) : null,
                  child: Center(
                    child: isLoading
                        ? SizedBox(
                            width: 26,
                            height: 26,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.8,
                              color: foreground,
                            ),
                          )
                        : Padding(
                            // Aire propio del rótulo, por dentro del botón. Sin
                            // él, un texto de dos líneas se apoya contra la curva
                            // del borde redondeado, que es donde peor se lee.
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSizing.space20,
                              vertical: AppSizing.space12,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (icon != null) ...[
                                  Icon(
                                    icon,
                                    size: GradientButton.iconSize,
                                    color: foreground,
                                  ),
                                  const SizedBox(width: AppSizing.space12),
                                ],
                                // El rótulo se adapta en dos pasos antes de
                                // recortarse: primero parte en dos líneas dentro
                                // del ancho disponible, y sólo si aún no cabe
                                // (pantalla de 320 dp, o escala de texto al 130%)
                                // el FittedBox lo encoge. Truncar "FINALIZAR
                                // TURNO Y EVALUAR" a "FINALIZAR TURNO Y EVAL..."
                                // deja al guardia sin saber qué hace el botón,
                                // que es justo lo que no puede pasar en la última
                                // acción del protocolo.
                                Flexible(
                                  child: LayoutBuilder(
                                    builder: (context, constraints) => FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: ConstrainedBox(
                                        constraints: BoxConstraints(
                                          maxWidth: constraints.maxWidth,
                                        ),
                                        child: Text(
                                          label,
                                          maxLines: 2,
                                          textAlign: TextAlign.center,
                                          style: context.type.button.copyWith(
                                            color: foreground,
                                            // Interlineado sólo relevante cuando
                                            // el rótulo parte en dos: 1.15 del
                                            // tipo pega las líneas hasta que los
                                            // trazos altos de una rozan los bajos
                                            // de la otra.
                                            height: 1.3,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                // Hueco espejo del ícono.
                                //
                                // Es la corrección que faltaba: una fila centrada
                                // con ícono a la izquierda centra el *conjunto*,
                                // así que el texto queda desplazado a la derecha
                                // la mitad del ícono y el blanco sobrante se
                                // acumula a un solo lado. Reservando el mismo
                                // ancho a la derecha, el bloque vuelve a ser
                                // simétrico y el rótulo cae en el centro exacto
                                // del botón, con ícono o sin él.
                                if (icon != null)
                                  const SizedBox(
                                    width:
                                        GradientButton.iconSize +
                                        AppSizing.space12,
                                  ),
                              ],
                            ),
                          ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
