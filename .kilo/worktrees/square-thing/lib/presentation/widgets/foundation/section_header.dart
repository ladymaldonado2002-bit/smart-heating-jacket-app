import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Encabezado de sección: etiqueta en mayúsculas con tracking, opcionalmente
/// con una acción a la derecha.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.trailing,
    this.padding = const EdgeInsets.only(
      left: AppSizing.space4,
      bottom: AppSizing.space12,
    ),
  });

  final String title;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        children: [
          Expanded(
            child: Text(title.toUpperCase(), style: context.type.overline),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}
