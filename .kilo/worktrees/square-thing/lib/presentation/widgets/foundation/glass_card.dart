import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/motion.dart';

/// Tarjeta de vidrio esmerilado: la superficie base de toda la app.
///
/// Combina desenfoque de fondo, relleno semitransparente y un borde de 1px muy
/// tenue.
///
/// La profundidad se consigue de forma distinta en cada tema, y por eso los dos
/// valores salen de tokens en lugar de estar escritos aquí:
///   - **Oscuro**: borde luminoso, sin sombra (`shadow` transparente).
///   - **Claro**: sombra difusa neutra bajo la tarjeta, borde apenas visible.
///
/// Cuando se le pasa [glowColor] añade un halo del color del estado actual,
/// atenuado por `colors.glowStrength` — muy reducido en claro, donde un
/// resplandor fuerte se lee como una mancha sucia.
///
/// ## Respuesta al toque
///
/// Con [onTap], la tarjeta se hunde a 0,98 mientras el dedo está encima y
/// emite un háptico de selección al soltar. Vive aquí y no en cada pantalla
/// porque es la superficie tocable de toda la app: la ficha de un guardia, el
/// selector de fecha, las tarjetas de documentación. Repartir ese detalle por
/// los widgets garantizaba que unos lo tuvieran y otros no, que es justo lo que
/// hace que una interfaz se sienta desigual sin que se sepa señalar por qué.
class GlassCard extends StatefulWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSizing.space20),
    this.borderRadius = AppSizing.radiusCard,
    this.glowColor,
    this.borderColor,
    this.onTap,
    this.width,
    this.hapticOnTap = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;

  /// Color del halo. `null` = tarjeta en reposo, sin halo.
  final Color? glowColor;

  final Color? borderColor;
  final VoidCallback? onTap;
  final double? width;

  /// Háptico al soltar. Se desactiva en las tarjetas cuyo toque abre algo que
  /// ya vibra por su cuenta, para no encadenar dos avisos seguidos.
  final bool hapticOnTap;

  @override
  State<GlassCard> createState() => _GlassCardState();
}

class _GlassCardState extends State<GlassCard> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final padding = widget.padding;
    final borderRadius = widget.borderRadius;
    final borderColor = widget.borderColor;
    final width = widget.width;
    final onTap = widget.onTap;
    final radius = BorderRadius.circular(borderRadius);
    final glow = widget.glowColor;

    Widget content = ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: AppSizing.glassBlur,
          sigmaY: AppSizing.glassBlur,
        ),
        child: Container(
          width: width,
          padding: padding,
          decoration: BoxDecoration(
            color: colors.surfaceGlass.withValues(alpha: colors.glassOpacity),
            borderRadius: radius,
            border: Border.all(
              color:
                  borderColor ??
                  (glow != null ? glow.withValues(alpha: 0.32) : colors.border),
            ),
          ),
          child: widget.child,
        ),
      ),
    );

    if (onTap != null) {
      content = Stack(
        children: [
          content,
          Positioned.fill(
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  if (widget.hapticOnTap) HapticFeedback.selectionClick();
                  onTap();
                },
                // `onTapCancel` incluido: sin él la tarjeta se queda hundida
                // cuando el dedo se desliza fuera antes de soltar.
                onTapDown: (_) => _setPressed(true),
                onTapUp: (_) => _setPressed(false),
                onTapCancel: () => _setPressed(false),
                borderRadius: radius,
                splashColor: (glow ?? colors.brand).withValues(alpha: 0.10),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ],
      );
    }

    return AnimatedScale(
      // 0,98 y no 0,97 como el botón: una tarjeta ocupa mucha más superficie,
      // y el mismo porcentaje de reducción se percibe como un salto mayor.
      scale: _pressed ? 0.98 : 1.0,
      duration: context.motion(AppMotion.fast),
      curve: AppMotion.standard,
      child: AnimatedContainer(
        duration: AppMotion.slow,
        curve: AppMotion.standard,
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: glow == null
              ? colors.cardShadow
              : [
                  ...colors.cardShadow,
                  ...colors.glow(
                    glow,
                    alpha: 0.22,
                    blurRadius: AppSizing.glowBlurStrong,
                    spreadRadius: -6,
                    offset: const Offset(0, 8),
                  ),
                ],
        ),
        child: content,
      ),
    );
  }
}
