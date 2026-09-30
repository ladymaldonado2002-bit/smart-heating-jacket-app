import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/motion.dart';

/// Selector segmentado genérico de Configuración.
///
/// Sustituye a los `RadioListTile`: un objetivo alto es mucho más fácil de
/// acertar con guantes que un radio de 20 dp, y el control encaja con el
/// lenguaje de píldoras del resto de la app.
///
/// Lo comparten Apariencia y Unidades para que Configuración no tenga dos
/// patrones de interacción distintos para la misma clase de decisión. Vive
/// fuera de la pantalla porque ahora se monta dentro de un
/// `SettingsTile.control`, y cualquier grupo futuro con una opción de tres
/// valores debería usar exactamente este.
class SettingsSegmentedControl<T> extends StatelessWidget {
  const SettingsSegmentedControl({
    super.key,
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onSelected,
    this.iconOf,
  });

  final List<T> values;
  final T selected;
  final String Function(T) labelOf;
  final IconData Function(T)? iconOf;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Container(
      padding: const EdgeInsets.all(AppSizing.space4),
      decoration: BoxDecoration(
        // Carril hundido en lugar de tarjeta: el segmentado ya vive dentro de
        // la tarjeta de la sección, y anidar dos vidrios ensucia el borde.
        color: colors.surfaceElevated.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(AppSizing.radiusSmall),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          for (final value in values)
            Expanded(
              child: _Segment(
                label: labelOf(value),
                icon: iconOf?.call(value),
                isSelected: value == selected,
                onTap: () {
                  HapticFeedback.selectionClick();
                  onSelected(value);
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.isSelected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final IconData? icon;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final foreground = isSelected ? colors.onBrand : colors.textSecondary;

    return Semantics(
      button: true,
      selected: isSelected,
      label: label,
      child: ExcludeSemantics(
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(AppSizing.radiusCompact),
            child: AnimatedContainer(
              duration: AppMotion.base,
              curve: AppMotion.standard,
              height: 52,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppSizing.radiusCompact),
                gradient: isSelected ? colors.brandGradient : null,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 18, color: foreground),
                    const SizedBox(height: 2),
                  ],
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        (icon == null
                                ? context.type.buttonSmall
                                : context.type.buttonDense)
                            .copyWith(color: foreground),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
