import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../core/theme/app_theme.dart';

/// Bloque de esqueleto con brillo animado.
///
/// Sustituye a los spinners genéricos durante las cargas: preserva la forma del
/// contenido que va a aparecer, así la pantalla no da un salto de layout cuando
/// llegan los datos.
class ShimmerBox extends StatelessWidget {
  const ShimmerBox({
    super.key,
    required this.width,
    required this.height,
    this.borderRadius = AppSizing.radiusSmall,
  });

  const ShimmerBox.line({super.key, this.width = double.infinity})
    : height = 14,
      borderRadius = 7;

  final double width;
  final double height;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    return Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: context.colors.surfaceGlass,
            borderRadius: BorderRadius.circular(borderRadius),
          ),
        )
        .animate(onPlay: (c) => c.repeat())
        .shimmer(
          duration: 1400.ms,
          color: context.colors.textMuted.withValues(alpha: 0.18),
        );
  }
}
