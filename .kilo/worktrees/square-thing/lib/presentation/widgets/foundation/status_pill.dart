import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Píldora de estado: ícono + texto sobre un fondo teñido del color del estado.
///
/// Se usa para la banda térmica, el estado de la telemetría y el estado de
/// conexión. Siempre lleva ícono **y** texto: el color por sí solo no
/// comunicaría nada a un usuario con daltonismo, ni bajo la luz ámbar de una
/// farola.
class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    required this.color,
    this.icon,
    this.dense = false,
    this.pulsing = false,
  });

  final String label;
  final Color color;
  final IconData? icon;

  /// Versión reducida para colocar dentro de otras tarjetas.
  final bool dense;

  /// Añade un punto luminoso en vez de ícono (estado en curso).
  final bool pulsing;

  @override
  Widget build(BuildContext context) {
    final verticalPadding = dense ? 5.0 : 8.0;
    final horizontalPadding = dense ? 10.0 : 14.0;

    return Semantics(
      label: label,
      child: ExcludeSemantics(
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: horizontalPadding,
            vertical: verticalPadding,
          ),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(AppSizing.radiusPill),
            border: Border.all(color: color.withValues(alpha: 0.42)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (pulsing)
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(color: color, blurRadius: 8, spreadRadius: 1),
                    ],
                  ),
                )
              else if (icon != null)
                Icon(icon, size: dense ? 14 : 16, color: color),
              if (pulsing || icon != null)
                SizedBox(width: dense ? 6 : AppSizing.space8),
              Text(
                label,
                style: (dense ? context.type.pillDense : context.type.pill)
                    .copyWith(color: color),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
