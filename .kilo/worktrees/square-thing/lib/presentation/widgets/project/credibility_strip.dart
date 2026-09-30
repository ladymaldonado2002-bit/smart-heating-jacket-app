import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Franja institución · carrera · año.
///
/// Es una línea corta, pero es la que sitúa la app como trabajo académico y no
/// como una demo: aparece en la cabecera de Proyecto y en la portada de
/// créditos. Va en `overline` para que se lea como un pie de documento y no
/// compita con el nombre de la app.
class CredibilityStrip extends StatelessWidget {
  const CredibilityStrip({
    super.key,
    required this.text,
    this.icon = Icons.school_rounded,
  });

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final color = context.colors.textMuted;

    return Semantics(
      label: text,
      child: ExcludeSemantics(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              // Alinea el ícono con la primera línea de un texto que puede
              // ocupar dos en pantallas estrechas.
              padding: const EdgeInsets.only(top: 1),
              child: Icon(icon, size: 14, color: color),
            ),
            const SizedBox(width: AppSizing.space8),
            Expanded(
              child: Text(
                text,
                style: context.type.overline.copyWith(color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
