import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/motion.dart';
import '../../providers/heat_level.dart';
import '../foundation/status_pill.dart';

/// Selector de consigna objetivo.
///
/// Cada nivel es una tarjeta de 88dp con el color de su banda térmica. La
/// seleccionada se rellena con su degradado y proyecta halo; las demás quedan
/// en vidrio con un punto de color.
///
/// La nota al pie sobre el alcance real del prototipo no es opcional: sin ella
/// el selector sugeriría cuatro potencias distintas que el hardware todavía no
/// implementa. Ver [HeatLevel].
class HeatLevelSelector extends StatelessWidget {
  const HeatLevelSelector({
    super.key,
    required this.selected,
    required this.isEnabled,
    required this.onSelected,
  });

  final HeatLevel selected;
  final bool isEnabled;
  final ValueChanged<HeatLevel> onSelected;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final level in HeatLevel.values)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSizing.space12),
            child: _LevelCard(
              level: level,
              isSelected: level == selected,
              isEnabled: isEnabled,
              onTap: () {
                HapticFeedback.mediumImpact();
                onSelected(level);
              },
            ),
          ),
      ],
    );
  }
}

class _LevelCard extends StatelessWidget {
  const _LevelCard({
    required this.level,
    required this.isSelected,
    required this.isEnabled,
    required this.onTap,
  });

  final HeatLevel level;
  final bool isSelected;
  final bool isEnabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final band = level.band;
    final accent = band == null
        ? context.colors.neutral
        : context.colors.thermal.colorOfBand(band);

    final active = isSelected && isEnabled;
    final foreground = active
        ? context.colors.onBrand
        : (isEnabled ? context.colors.textPrimary : context.colors.textMuted);

    return Semantics(
      button: true,
      selected: isSelected,
      enabled: isEnabled,
      label: '${level.label}, objetivo ${level.targetRange}',
      child: ExcludeSemantics(
        child: AnimatedContainer(
          duration: context.motion(AppMotion.base),
          curve: AppMotion.standard,
          height: AppSizing.levelCardHeight,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSizing.radiusCard),
            gradient: active
                ? LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      accent,
                      Color.lerp(accent, context.colors.onSaturated, 0.18)!,
                    ],
                  )
                : null,
            color: active ? null : context.colors.surfaceGlass.withValues(alpha: 0.7),
            border: Border.all(
              color: active
                  ? context.colors.onSaturated.withValues(alpha: 0.25)
                  : context.colors.border,
              width: 1.5,
            ),
            boxShadow: active
                ? [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.38),
                      blurRadius: AppSizing.glowBlurSoft,
                      spreadRadius: -4,
                      offset: const Offset(0, 8),
                    ),
                  ]
                : null,
          ),
          clipBehavior: Clip.antiAlias,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: isEnabled
                  ? () {
                      // Selección con confirmación táctil: con guantes, el
                      // cambio de color no siempre se registra a la primera y
                      // el guardia acaba tocando dos veces.
                      HapticFeedback.selectionClick();
                      onTap();
                    }
                  : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSizing.space20,
                ),
                child: Row(
                  children: [
                    // Muestra de color del nivel: previsualiza a qué se parecerá
                    // la interfaz al alcanzar ese rango.
                    AnimatedContainer(
                      duration: context.motion(AppMotion.base),
                      curve: AppMotion.emphasized,
                      // El punto crece al seleccionarse: es el elemento más
                      // pequeño de la fila y el que primero mira el ojo, así
                      // que un cambio de tamaño ahí se percibe antes que el
                      // cambio de relleno de la tarjeta entera.
                      width: active ? 18 : 14,
                      height: active ? 18 : 14,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: active ? foreground : accent,
                        boxShadow: active
                            ? null
                            : [
                                BoxShadow(
                                  color: accent.withValues(alpha: 0.6),
                                  blurRadius: 10,
                                ),
                              ],
                      ),
                    ),
                    const SizedBox(width: AppSizing.space16),

                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            level.label,
                            style: context.type.cardTitle.copyWith(
                              color: foreground,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            level.targetRange,
                            style: context.type.bodySmall.copyWith(
                              color: active
                                  ? foreground.withValues(alpha: 0.72)
                                  : context.colors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // El check no reemplaza al círculo vacío de golpe: gira y
                    // se funde con él. Es la micro-confirmación de que la orden
                    // salió, y ocurre en el mismo sitio donde estaba el dedo.
                    AnimatedSwitcher(
                      duration: context.motion(AppMotion.base),
                      switchInCurve: AppMotion.emphasized,
                      switchOutCurve: AppMotion.exit,
                      transitionBuilder: (child, animation) => ScaleTransition(
                        scale: animation,
                        child: FadeTransition(opacity: animation, child: child),
                      ),
                      child: active
                          ? Icon(
                              Icons.check_circle_rounded,
                              key: const ValueKey(true),
                              color: foreground,
                              size: 26,
                            )
                          : Icon(
                              Icons.radio_button_unchecked_rounded,
                              key: const ValueKey(false),
                              color: context.colors.textMuted,
                              size: 24,
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Nota que explica el alcance real de los niveles en el prototipo actual.
class HeatLevelDisclaimer extends StatelessWidget {
  const HeatLevelDisclaimer({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSizing.space16),
      decoration: BoxDecoration(
        color: context.colors.info.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppSizing.radiusSmall),
        border: Border.all(color: context.colors.info.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            size: 20,
            color: context.colors.info,
          ),
          const SizedBox(width: AppSizing.space12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                StatusPill(
                  label: 'CONSIGNA OBJETIVO',
                  color: context.colors.info,
                  dense: true,
                ),
                const SizedBox(height: AppSizing.space8),
                // Cuatro líneas reducidas a la afirmación que evita el
                // malentendido: que el nivel no es potencia. El detalle de que
                // la resistencia se regula por encendido y apagado pertenece a
                // la ficha técnica, no a la pantalla de control.
                Text(
                  'El nivel fija el rango objetivo y las alertas, no la '
                  'potencia que recibe la prenda.',
                  style: context.type.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
