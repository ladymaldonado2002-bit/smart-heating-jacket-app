import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/motion.dart';

/// Estado vacío ilustrado.
///
/// Nunca una pantalla en blanco: el ícono va dentro de un halo circular del
/// color de acento, con el mensaje explicando qué falta y, si procede, qué
/// hacer para llenarlo.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.accent,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  /// Tiñe **sólo el ícono**, nunca el fondo del círculo.
  ///
  /// `null` —el caso normal— lo deja en el gris de apoyo. Se pasa un color
  /// cuando la ausencia tiene una lectura propia: un buscador sin resultados
  /// no es lo mismo que un estudio que aún no empezó.
  final Color? accent;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSizing.space32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Círculo neutro, no un halo de marca.
            //
            // Antes este disco se pintaba con el naranja del producto al 22%,
            // mientras que los otros estados sin dato de la app —"SIN DATOS"
            // en el medidor, "No disponible" en la batería, "Sin lectura"—
            // iban en gris apagado. Eran dos lenguajes para el mismo hecho, y
            // el más llamativo era justo el que anuncia que **no hay nada**.
            //
            // Ahora la ausencia se dice siempre igual: superficie elevada,
            // filo de 1 px e ícono tenue. El color queda libre para lo que sí
            // tiene dato, que es la rampa térmica.
            Container(
              width: 104,
              height: 104,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.surfaceElevated.withValues(alpha: 0.6),
                border: Border.all(color: colors.border),
              ),
              child: Icon(icon, size: 44, color: accent ?? colors.textMuted),
            ).animate().fadeIn(duration: AppMotion.slow).scale(begin: const Offset(0.85, 0.85)),
            const SizedBox(height: AppSizing.space24),
            Text(
              title,
              textAlign: TextAlign.center,
              style: context.type.sectionTitle,
            ),
            const SizedBox(height: AppSizing.space8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: context.type.body,
            ),
            if (action != null) ...[
              const SizedBox(height: AppSizing.space24),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}
