import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Cuadro de ícono teñido con el color de acento de su fila.
///
/// Es el afordance que identifica de un vistazo de qué trata una fila: el
/// mismo ícono sobre fondo neutro se pierde en una lista larga, y teñir la
/// fila entera sería ruido. Lo comparten las tarjetas de documentación de
/// Proyecto y las filas de Configuración, que antes lo tenían escrito dos
/// veces con dos tamaños distintos.
///
/// Las opacidades (0,14 de relleno y 0,30 de borde) están calibradas para que
/// el recuadro se lea en los dos temas sin llegar a competir con el texto.
class IconTile extends StatelessWidget {
  const IconTile({
    super.key,
    required this.icon,
    required this.accent,
    this.size = 48,
    this.iconSize,
  });

  final IconData icon;
  final Color accent;
  final double size;

  /// Por defecto, la mitad del lado: la proporción que mantiene el glifo
  /// centrado con aire a cualquier tamaño.
  final double? iconSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppSizing.radiusCompact),
        color: accent.withValues(alpha: 0.14),
        border: Border.all(color: accent.withValues(alpha: 0.3)),
      ),
      child: Icon(icon, color: accent, size: iconSize ?? size / 2),
    );
  }
}
