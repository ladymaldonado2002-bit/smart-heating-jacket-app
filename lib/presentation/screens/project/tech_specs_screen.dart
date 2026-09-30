import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../content/project_content.dart';
import '../../widgets/foundation/glass_card.dart';
import '../../widgets/foundation/section_header.dart';
import '../../widgets/project/spec_row.dart';
import 'info_scaffold.dart';

/// Ficha técnica del prototipo, presentada como una hoja de datos.
///
/// Las entradas se agrupan en bloques (Electrónica, Energía, Textil, Rangos
/// térmicos) y dentro de cada bloque cada componente muestra sus atributos como
/// filas etiqueta → valor. Ese es el formato en que se consulta el material de
/// un producto real, y es también el que espera un tribunal al pedir "las
/// especificaciones".
class TechSpecsScreen extends StatelessWidget {
  const TechSpecsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final groups = ProjectContent.specSheet;

    return InfoScaffold(
      title: 'Especificaciones',
      accent: context.colors.brandAlt,
      icon: Icons.memory_rounded,
      lead:
          'Componentes electrónicos, fuente de energía, materiales textiles y '
          'rangos de operación que integran el prototipo.',
      children: [
        for (var i = 0; i < groups.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSizing.space24),
          _GroupHeader(group: groups[i]),
          for (final entry in groups[i].entries)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSizing.space12),
              child: _SpecCard(spec: entry),
            ),
        ],
      ],
    );
  }
}

/// Encabezado de bloque de la ficha: ícono + nombre del grupo.
class _GroupHeader extends StatelessWidget {
  const _GroupHeader({required this.group});

  final SpecGroup group;

  @override
  Widget build(BuildContext context) {
    return SectionHeader(
      title: group.title,
      padding: const EdgeInsets.only(
        left: AppSizing.space4,
        bottom: AppSizing.space12,
      ),
      trailing: Icon(
        group.icon,
        size: 18,
        color: context.colors.textMuted,
      ),
    );
  }
}

/// Una entrada de la hoja de datos: componente, modelo y atributos.
class _SpecCard extends StatelessWidget {
  const _SpecCard({required this.spec});

  final SpecSheet spec;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  color: colors.brand.withValues(alpha: 0.12),
                  border: Border.all(
                    color: colors.brand.withValues(alpha: 0.28),
                  ),
                ),
                child: Icon(spec.icon, size: 22, color: colors.brandAlt),
              ),
              const SizedBox(width: AppSizing.space16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      spec.component.toUpperCase(),
                      style: context.type.overline,
                    ),
                    const SizedBox(height: 3),
                    Text(spec.model, style: context.type.cardTitle),
                  ],
                ),
              ),
            ],
          ),

          if (spec.fields.isNotEmpty) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSizing.space12),
              child: Divider(),
            ),
            for (var i = 0; i < spec.fields.length; i++) ...[
              SpecRow(
                label: spec.fields[i].$1,
                value: spec.fields[i].$2,
                valueColor: _bandColorFor(context, spec.fields[i].$1),
              ),
              // Divisor sutil entre filas: es lo que hace que la columna de
              // valores se lea como una tabla y no como texto suelto.
              if (i < spec.fields.length - 1)
                Divider(
                  height: AppSizing.space12,
                  color: colors.border.withValues(alpha: 0.5),
                ),
            ],
          ],
        ],
      ),
    );
  }

  /// Tiñe el valor cuando la fila nombra una banda térmica, para que la ficha
  /// hable el mismo lenguaje de color que el medidor. Devuelve `null` —y por
  /// tanto el color de texto normal— para cualquier otra fila.
  Color? _bandColorFor(BuildContext context, String label) {
    final band = ThermalBand.values
        .where((b) => label.toLowerCase().startsWith(b.label.toLowerCase()))
        .firstOrNull;
    return band == null ? null : context.colors.thermal.colorOfBand(band);
  }
}
