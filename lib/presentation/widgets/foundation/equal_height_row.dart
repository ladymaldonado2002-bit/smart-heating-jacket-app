import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Fila de tarjetas con la misma altura, repartidas a partes iguales.
///
/// Dentro de un `ListView` la altura de una `Row` no está acotada, así que
/// `CrossAxisAlignment.stretch` pediría altura infinita y reventaría el layout.
/// `IntrinsicHeight` resuelve el conflicto midiendo primero la tarjeta más alta
/// y estirando el resto hasta ella, que es el efecto visual buscado.
class EqualHeightRow extends StatelessWidget {
  const EqualHeightRow({
    super.key,
    required this.children,
    this.spacing = AppSizing.space12,
  });

  final List<Widget> children;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) SizedBox(width: spacing),
            Expanded(child: children[i]),
          ],
        ],
      ),
    );
  }
}
