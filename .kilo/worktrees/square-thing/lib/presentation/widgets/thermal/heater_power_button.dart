import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/motion.dart';

/// Interruptor gigante de calefacción del Dashboard.
///
/// Accesibilidad para uso nocturno con guantes:
///   - 184dp de alto a ancho completo: imposible fallar el objetivo.
///   - Háptico pesado en cada pulsación (única confirmación fiable sin mirar).
///   - Estado codificado por color, ícono y texto a la vez.
///   - Deshabilitado explícito con el motivo escrito, no un botón muerto.
///
/// Encendido, respira: una animación de escala muy lenta (2.2 s) sobre el halo
/// que hace que el botón parezca tener temperatura propia.
class HeaterPowerButton extends StatelessWidget {
  const HeaterPowerButton({
    super.key,
    required this.isHeating,
    required this.isEnabled,
    required this.isSending,
    required this.accent,
    required this.onToggle,
    this.subtitle,
  });

  final bool isHeating;
  final bool isEnabled;

  /// Comando en vuelo hacia el ESP32.
  final bool isSending;

  /// Color de la rampa térmica en la lectura actual.
  final Color accent;

  final VoidCallback onToggle;

  /// Línea secundaria: nivel de consigna o motivo del bloqueo.
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final active = isEnabled && isHeating;

    final foreground = !isEnabled
        ? context.colors.textMuted
        : (isHeating ? context.colors.onBrand : context.colors.textPrimary);

    final label = !isEnabled
        ? 'SIN CONEXIÓN'
        : (isHeating ? 'ENCENDIDA' : 'APAGADA');

    Widget button = AnimatedContainer(
      duration: AppMotion.confirm,
      curve: AppMotion.standard,
      height: AppSizing.giantToggleHeight,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppSizing.radiusCardLarge),
        gradient: active
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [accent, Color.lerp(accent, context.colors.brandAlt, 0.55)!],
              )
            : null,
        color: active ? null : context.colors.surfaceGlass.withValues(alpha: 0.75),
        border: Border.all(
          color: active
              ? context.colors.onSaturated.withValues(alpha: 0.22)
              : context.colors.border,
          width: 1.5,
        ),
        boxShadow: active
            ? [
                BoxShadow(
                  color: accent.withValues(alpha: 0.45),
                  blurRadius: AppSizing.glowBlurStrong,
                  spreadRadius: -4,
                  offset: const Offset(0, 12),
                ),
              ]
            : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: isEnabled && !isSending
              ? () {
                  HapticFeedback.heavyImpact();
                  onToggle();
                }
              : null,
          child: Center(
            child: isSending
                ? SizedBox(
                    width: 44,
                    height: 44,
                    child: CircularProgressIndicator(
                      strokeWidth: 4,
                      color: foreground,
                    ),
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isHeating
                            ? Icons.local_fire_department_rounded
                            : Icons.power_settings_new_rounded,
                        size: 60,
                        color: foreground,
                      ),
                      const SizedBox(height: AppSizing.space8),
                      Text(
                        label,
                        style: context.type.metricMedium.copyWith(
                          color: foreground,
                          letterSpacing: 1.5,
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle!,
                          style: context.type.bodySmall.copyWith(
                            color: foreground.withValues(alpha: 0.75),
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
        ),
      ),
    );

    if (active && !isSending) {
      button = button
          .animate(onPlay: (c) => c.repeat(reverse: true))
          .scaleXY(
            begin: 1.0,
            end: 1.012,
            duration: AppMotion.breath,
            curve: AppMotion.loop,
          );
    }

    return Semantics(
      button: true,
      enabled: isEnabled,
      toggled: isHeating,
      label: 'Calefacción',
      hint: isEnabled
          ? (isHeating ? 'Toca para apagar' : 'Toca para encender')
          : 'Conecta la chompa para activarla',
      child: ExcludeSemantics(child: button),
    );
  }
}
