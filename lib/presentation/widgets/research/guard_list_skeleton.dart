import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../foundation/glass_card.dart';
import '../foundation/shimmer_box.dart';

/// Silueta de la lista de guardias, para mostrarla mientras los nombres no
/// están.
///
/// Vive aquí y no dentro de la pantalla de arranque a propósito: un esqueleto
/// sólo sirve si **coincide con el contenido que lo sustituye**, y la única
/// manera de que siga coincidiendo es que esté al lado de la ficha que imita
/// (`_GuardTile`, en `guard_picker_screen.dart`). Cuando esa ficha cambie de
/// alto o de composición, este fichero es el vecino que hay que tocar.
///
/// Las medidas están calcadas de la ficha real: avatar de 44, `GlassCard` con
/// `radiusSmall` y `space16` de padding, separación de `space12` entre filas.
class GuardListSkeleton extends StatelessWidget {
  const GuardListSkeleton({super.key, this.rows = 3});

  /// Filas fantasma. Tres bastan para que se lea como una lista; más sería
  /// dibujar una pantalla completa que nadie va a mirar.
  final int rows;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < rows; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSizing.space12),
            child: GlassCard(
              padding: const EdgeInsets.all(AppSizing.space16),
              borderRadius: AppSizing.radiusSmall,
              child: Row(
                children: [
                  // Avatar circular, como el de la ficha de guardia.
                  const ShimmerBox(width: 44, height: 44, borderRadius: 22),
                  const SizedBox(width: AppSizing.space16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Anchos desiguales: una lista de nombres reales no
                        // tiene todas las líneas iguales, y un esqueleto
                        // perfectamente regular se lee como una tabla vacía en
                        // lugar de como contenido en camino.
                        ShimmerBox.line(width: i.isEven ? 150 : 120),
                        const SizedBox(height: AppSizing.space8),
                        ShimmerBox.line(width: i.isEven ? 90 : 110),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
