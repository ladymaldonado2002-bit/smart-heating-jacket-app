import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/motion.dart';

enum AlertSeverity { info, warning, danger }

/// Banner de alerta contextual.
///
/// Ocupa espacio sólo cuando hay algo que decir. El nivel `danger`
/// (sobrecalentamiento) entra con un temblor corto para captar la atención
/// periférica sin bloquear la pantalla con un diálogo modal — un guardia puede
/// estar caminando y no querer descartar un modal para seguir viendo la app.
class AlertBanner extends StatelessWidget {
  const AlertBanner({
    super.key,
    required this.message,
    this.title,
    this.severity = AlertSeverity.warning,
    this.onDismiss,
    this.action,
  });

  final String message;
  final String? title;
  final AlertSeverity severity;
  final VoidCallback? onDismiss;
  final Widget? action;

  /// Toma `context` porque el color de severidad sale de los tokens del tema:
  /// el ambar y el verde del modo oscuro son ilegibles sobre fondo claro.
  Color _color(BuildContext context) => switch (severity) {
    AlertSeverity.info => context.colors.info,
    AlertSeverity.warning => context.colors.warning,
    AlertSeverity.danger => context.colors.danger,
  };

  IconData get _icon => switch (severity) {
    AlertSeverity.info => Icons.info_outline_rounded,
    AlertSeverity.warning => Icons.error_outline_rounded,
    AlertSeverity.danger => Icons.warning_amber_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final color = _color(context);

    final banner = Container(
      padding: const EdgeInsets.all(AppSizing.space16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppSizing.radiusSmall),
        border: Border.all(color: color.withValues(alpha: 0.45), width: 1.5),
        boxShadow: severity == AlertSeverity.danger
            ? colors.glow(
                color,
                alpha: 0.25,
                blurRadius: AppSizing.glowBlurSoft,
              )
            : null,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(_icon, color: color, size: 26),
          const SizedBox(width: AppSizing.space12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null) ...[
                  Text(
                    title!,
                    style: context.type.cardTitle.copyWith(color: color),
                  ),
                  const SizedBox(height: 2),
                ],
                Text(
                  message,
                  style: context.type.bodySmall.copyWith(
                    color: context.colors.textPrimary,
                  ),
                ),
                if (action != null) ...[
                  const SizedBox(height: AppSizing.space12),
                  action!,
                ],
              ],
            ),
          ),
          if (onDismiss != null)
            IconButton(
              onPressed: onDismiss,
              icon: const Icon(Icons.close_rounded, size: 20),
              color: colors.textMuted,
              tooltip: 'Descartar',
              visualDensity: VisualDensity.compact,
            ),
        ],
      ),
    );

    return Semantics(
      liveRegion: true,
      label: '${title ?? ''} $message',
      child: ExcludeSemantics(
        child: severity == AlertSeverity.danger
            ? banner
                  .animate()
                  .fadeIn(duration: AppMotion.base)
                  .shake(hz: 3, offset: const Offset(2, 0), duration: AppMotion.slow)
            : banner.animate().fadeIn(duration: AppMotion.base).slideY(begin: -0.15),
      ),
    );
  }
}
