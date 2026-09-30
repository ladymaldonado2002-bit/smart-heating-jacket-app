import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/motion.dart';
import '../../../domain/entities/research/survey.dart';

/// Escala Likert de 5 puntos para un ítem de la encuesta.
///
/// ## Por qué en vertical y no en fila
///
/// Cinco botones en fila sobre una pantalla de 360 dp dan ~64 dp por opción
/// menos los huecos: por debajo del mínimo táctil del sistema de diseño, y eso
/// antes de sumar el guante. En vertical cada opción ocupa el ancho completo, el
/// rótulo entra sin abreviar y el pulgar acierta sin mirar.
///
/// ## Redundancia de la codificación
///
/// Cada opción se distingue por cuatro señales a la vez: posición, número,
/// ícono de carita y texto. El color es la quinta y es la única que se puede
/// perder — de noche, con brillo al mínimo y en un teléfono con filtro de luz
/// azul, el rojo y el ámbar se parecen bastante. Nada depende sólo del color.
class LikertSelector extends StatelessWidget {
  const LikertSelector({
    super.key,
    required this.question,
    required this.value,
    required this.onChanged,
  });

  final SurveyQuestion question;

  /// Valor elegido, 1..5. `null` = sin contestar.
  final int? value;

  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var option = SurveyCatalog.scalePoints; option >= 1; option--)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSizing.space8),
            child: _LikertOption(
              value: option,
              label: question.anchorFor(option),
              isSelected: value == option,
              onTap: () {
                // Háptico en cada toque: es la única confirmación que le llega
                // al guardia si está contestando sin mirar de frente.
                HapticFeedback.selectionClick();
                onChanged(option);
              },
            ),
          ),
      ],
    );
  }
}

/// Una opción de la escala.
///
/// Se dibuja de mejor (arriba) a peor (abajo). El orden descendente es
/// deliberado: la lista se lee de arriba abajo, y poner "Muy bueno" primero
/// evita que el participante tenga que recorrer las cinco opciones para
/// descubrir hacia dónde crece la escala.
class _LikertOption extends StatelessWidget {
  const _LikertOption({
    required this.value,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final int value;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  /// Carita correspondiente al punto de la escala.
  static const _icons = <int, IconData>{
    1: Icons.sentiment_very_dissatisfied_rounded,
    2: Icons.sentiment_dissatisfied_rounded,
    3: Icons.sentiment_neutral_rounded,
    4: Icons.sentiment_satisfied_rounded,
    5: Icons.sentiment_very_satisfied_rounded,
  };

  Color _accent(BuildContext context) {
    final colors = context.colors;
    return switch (value) {
      1 => colors.danger,
      2 => colors.warning,
      3 => colors.neutral,
      4 => colors.info,
      _ => colors.success,
    };
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final accent = _accent(context);
    final radius = BorderRadius.circular(AppSizing.radiusSmall);

    return Semantics(
      inMutuallyExclusiveGroup: true,
      selected: isSelected,
      button: true,
      label: '$label, opción $value de ${SurveyCatalog.scalePoints}',
      child: ExcludeSemantics(
        child: AnimatedContainer(
          duration: AppMotion.base,
          curve: AppMotion.standard,
          constraints: const BoxConstraints(minHeight: AppSizing.touchMin),
          decoration: BoxDecoration(
            borderRadius: radius,
            color: isSelected
                ? accent.withValues(alpha: 0.18)
                : colors.surfaceGlass.withValues(alpha: 0.5),
            border: Border.all(
              color: isSelected ? accent : colors.border,
              width: isSelected ? 2 : 1,
            ),
            boxShadow: isSelected
                ? colors.glow(accent, alpha: 0.2, blurRadius: 18)
                : null,
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              borderRadius: radius,
              splashColor: accent.withValues(alpha: 0.12),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSizing.space16,
                  vertical: AppSizing.space12,
                ),
                child: Row(
                  children: [
                    Icon(
                      _icons[value],
                      size: 30,
                      color: isSelected ? accent : colors.textSecondary,
                    ),
                    const SizedBox(width: AppSizing.space16),
                    Expanded(
                      child: Text(
                        label,
                        style: context.type.bodyLarge.copyWith(
                          color: isSelected
                              ? colors.textPrimary
                              : colors.textSecondary,
                          fontWeight: isSelected
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSizing.space12),
                    _ValueBadge(
                      value: value,
                      accent: accent,
                      isSelected: isSelected,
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

/// Número de la opción. Es lo que aparece en el CSV, así que mostrarlo hace que
/// el participante y la planilla hablen el mismo idioma si hay que aclarar una
/// respuesta después.
class _ValueBadge extends StatelessWidget {
  const _ValueBadge({
    required this.value,
    required this.accent,
    required this.isSelected,
  });

  final int value;
  final Color accent;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 32,
      height: 32,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isSelected ? accent : Colors.transparent,
        border: Border.all(
          color: isSelected ? accent : context.colors.border,
        ),
      ),
      child: Text(
        '$value',
        style: context.type.pill.copyWith(
          color: isSelected
              ? context.colors.onSaturated
              : context.colors.textMuted,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
