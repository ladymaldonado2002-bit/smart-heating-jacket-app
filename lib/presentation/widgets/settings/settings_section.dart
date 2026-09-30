import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../foundation/glass_card.dart';
import '../foundation/section_header.dart';

/// Grupo de ajustes: encabezado, tarjeta con las filas y divisores sutiles.
///
/// Es la mitad estructural del sistema de Configuración (la otra es
/// [SettingsTile]). Antes cada bloque decidía por su cuenta si envolverse en
/// una tarjeta, con cuánto relleno y con qué separación: un mismo listado se
/// leía como cuatro componentes distintos. Aquí el envoltorio es siempre el
/// mismo y las pantallas sólo aportan el contenido.
///
/// La tarjeta va sin relleno propio porque lo pone cada fila: así el divisor
/// puede llegar al borde del texto y el área tocable de la fila cubre todo el
/// ancho de la tarjeta, no un rectángulo interior.
class SettingsSection extends StatelessWidget {
  const SettingsSection({
    super.key,
    required this.title,
    required this.children,
    this.footnote,
    this.trailing,
    this.header,
  });

  final String title;
  final List<Widget> children;

  /// Texto de ayuda bajo la tarjeta, en el tono atenuado. Para lo que explica
  /// el grupo entero y no cabe en el subtítulo de una fila.
  final String? footnote;

  /// Acción a la derecha del encabezado de sección.
  final Widget? trailing;

  /// Bloque libre dentro de la tarjeta, por encima de las filas. Lo usa
  /// "Acerca de" para la cabecera de identidad de la app.
  final Widget? header;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    final rows = <Widget>[];
    if (header != null) {
      rows.add(header!);
      if (children.isNotEmpty) rows.add(_divider(colors));
    }
    for (var i = 0; i < children.length; i++) {
      if (i > 0) rows.add(_divider(colors));
      rows.add(children[i]);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(title: title, trailing: trailing),
        GlassCard(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: rows,
          ),
        ),
        if (footnote != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSizing.space4,
              AppSizing.space8,
              AppSizing.space4,
              0,
            ),
            child: Text(
              footnote!,
              style: context.type.bodySmall.copyWith(color: colors.textMuted),
            ),
          ),
      ],
    );
  }

  /// Divisor sangrado hasta donde empieza el texto: alineado con los títulos,
  /// separa las filas sin cortar la columna de íconos.
  Widget _divider(AppColors colors) => Padding(
    // 16 de relleno de la fila + 44 del tile + 16 de separación.
    padding: const EdgeInsets.only(left: 76),
    child: Divider(height: 1, thickness: 1, color: colors.border),
  );
}
