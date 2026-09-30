import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Paso numerado de un flujo vertical.
///
/// El número va en un disco con el degradado de marca y una línea de
/// continuidad lo une con el siguiente: la cadena se entiende como proceso
/// antes de leer una sola palabra. El último paso no dibuja línea, que es lo
/// que cierra visualmente la secuencia.
class StepItem extends StatelessWidget {
  const StepItem({
    super.key,
    required this.index,
    required this.icon,
    required this.title,
    required this.description,
    required this.isLast,
    this.formula,
  });

  /// Ordinal mostrado en el disco, empezando en 1.
  final int index;

  final IconData icon;
  final String title;
  final String description;

  /// Expresión formal del paso, si la tiene (`P = I²R`).
  final String? formula;

  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Semantics(
      label: 'Paso $index. $title. $description'
          '${formula == null ? '' : '. Expresión: $formula'}',
      child: ExcludeSemantics(
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Columna del indicador: número + línea de continuidad.
              Column(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: colors.brandGradient,
                      boxShadow: [
                        BoxShadow(
                          color: colors.brand.withValues(alpha: 0.3),
                          blurRadius: 14,
                        ),
                      ],
                    ),
                    child: Center(
                      child: Text(
                        '$index',
                        style: context.type.buttonSmall.copyWith(
                          color: colors.onBrand,
                        ),
                      ),
                    ),
                  ),
                  if (!isLast)
                    Expanded(
                      child: Container(
                        width: 2,
                        margin: const EdgeInsets.symmetric(vertical: 6),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              colors.brand.withValues(alpha: 0.5),
                              colors.brand.withValues(alpha: 0.08),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),

              const SizedBox(width: AppSizing.space16),

              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                    bottom: isLast ? 0 : AppSizing.space24,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(icon, size: 18, color: colors.brandAlt),
                          const SizedBox(width: AppSizing.space8),
                          Expanded(
                            child: Text(title, style: context.type.cardTitle),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSizing.space8),
                      Text(description, style: context.type.body),
                      if (formula != null) ...[
                        const SizedBox(height: AppSizing.space12),
                        _FormulaChip(formula: formula!),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Expresión matemática presentada como en un documento técnico: encuadrada,
/// centrada en su propia línea y teñida con el acento de marca.
class _FormulaChip extends StatelessWidget {
  const _FormulaChip({required this.formula});

  final String formula;

  @override
  Widget build(BuildContext context) {
    final accent = context.colors.brandAlt;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSizing.space16,
        vertical: AppSizing.space8,
      ),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(AppSizing.radiusSmall),
        border: Border.all(color: accent.withValues(alpha: 0.28)),
      ),
      child: Text(
        formula,
        style: context.type.cardTitle.copyWith(
          color: accent,
          letterSpacing: 1.2,
        ),
      ),
    );
  }
}
