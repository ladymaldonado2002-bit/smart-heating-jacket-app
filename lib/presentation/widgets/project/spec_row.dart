import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Fila etiqueta → valor de la ficha técnica.
///
/// La etiqueta va atenuada a la izquierda y el valor destacado a la derecha:
/// así la columna de valores se lee en vertical de un vistazo, que es como se
/// consulta una hoja de datos. El reparto 2:3 deja sitio a valores largos
/// («Regula la energía entregada a los hilos») sin partir la etiqueta.
class SpecRow extends StatelessWidget {
  const SpecRow({
    super.key,
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;

  /// Tiñe el valor cuando la fila representa una banda térmica.
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$label: $value',
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSizing.space4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 2,
                child: Text(label, style: context.type.bodySmall),
              ),
              const SizedBox(width: AppSizing.space12),
              Expanded(
                flex: 3,
                child: Text(
                  value,
                  textAlign: TextAlign.right,
                  style: context.type.bodySmall.copyWith(
                    color: valueColor ?? context.colors.textPrimary,
                    fontWeight: FontWeight.w600,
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
