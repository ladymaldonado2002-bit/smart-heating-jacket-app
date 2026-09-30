import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../content/project_content.dart';
import '../../widgets/foundation/glass_card.dart';
import '../../widgets/foundation/section_header.dart';
import '../../widgets/project/spec_row.dart';
import 'info_scaffold.dart';

/// Acerca del proyecto: problema, solución, objetivos, autoría, marco de
/// evaluación y contribución a los ODS.
///
/// El orden reproduce el de una memoria de titulación —planteamiento, propuesta,
/// objetivos, responsables, criterios de evaluación, impacto— para que el
/// lector reconozca la estructura sin que haya que explicársela.
class AboutProjectScreen extends StatelessWidget {
  const AboutProjectScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final identity = ProjectContent.identity;
    final specific = ProjectContent.objectives
        .where((objective) => !objective.isGeneral)
        .toList();

    return InfoScaffold(
      title: 'Acerca del proyecto',
      accent: context.colors.info,
      icon: Icons.info_outline_rounded,
      lead: ProjectContent.whatItIs,
      children: [
        InfoBlock(
          title: 'El problema',
          body: ProjectContent.problem,
          icon: Icons.ac_unit_rounded,
          // El frío es el problema: se tiñe con el extremo frío de la rampa.
          accent: context.colors.thermal.coldFrom,
        ),
        InfoBlock(
          title: 'La solución',
          body: ProjectContent.solution,
          icon: Icons.local_fire_department_rounded,
          accent: context.colors.brand,
        ),

        const SectionHeader(title: 'Objetivos'),

        // El general se presenta destacado y los específicos numerados debajo:
        // la jerarquía del documento se ve antes de leer.
        GlassCard(
          glowColor: context.colors.brand,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'OBJETIVO GENERAL',
                style: context.type.overline.copyWith(
                  color: context.colors.brand,
                ),
              ),
              const SizedBox(height: AppSizing.space8),
              Text(
                ProjectContent.objectives
                    .firstWhere((objective) => objective.isGeneral)
                    .text,
                style: context.type.bodyLarge,
              ),
            ],
          ),
        ),

        const SizedBox(height: AppSizing.space12),

        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('OBJETIVOS ESPECÍFICOS', style: context.type.overline),
              const SizedBox(height: AppSizing.space16),
              for (var i = 0; i < specific.length; i++)
                Padding(
                  padding: EdgeInsets.only(
                    bottom: i == specific.length - 1 ? 0 : AppSizing.space16,
                  ),
                  child: _NumberedItem(index: i + 1, text: specific[i].text),
                ),
            ],
          ),
        ),

        const SizedBox(height: AppSizing.space24),
        const SectionHeader(title: 'Autoría e institución'),

        GlassCard(
          child: Column(
            children: [
              _PersonRow(
                icon: Icons.school_rounded,
                name: identity.author,
                role: 'Autora · Carrera de ${identity.career}',
                accent: context.colors.brand,
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSizing.space16),
                child: Divider(),
              ),
              _PersonRow(
                icon: Icons.supervisor_account_rounded,
                name: identity.advisor,
                role: identity.advisorRole,
                accent: context.colors.info,
              ),
            ],
          ),
        ),

        const SizedBox(height: AppSizing.space24),
        const SectionHeader(title: 'Ficha del trabajo'),

        // Los datos formales, como ficha y no como párrafo.
        //
        // Antes esta información viajaba en una línea corrida —"Universidad
        // Técnica del Norte · Ingeniería Textil · 2025"— y el título de la
        // tesis no aparecía en ningún sitio de la app. Quien abre esta pantalla
        // busca *un* dato concreto (el año, la norma, el título exacto para
        // citarlo), y una línea corrida obliga a leerla entera para extraerlo.
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('TÍTULO DEL TRABAJO', style: context.type.overline),
              const SizedBox(height: AppSizing.space8),
              // El título va en bloque y no en fila etiqueta/valor: mide tres
              // líneas y alineado a la derecha sería ilegible.
              Text(identity.thesisTitle, style: context.type.bodyLarge),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSizing.space16),
                child: Divider(),
              ),
              SpecRow(label: 'Institución', value: identity.institution),
              SpecRow(label: 'Carrera', value: identity.career),
              SpecRow(label: 'Año', value: identity.year),
              SpecRow(
                label: 'Norma de evaluación',
                value: identity.standard,
                valueColor: context.colors.success,
              ),
            ],
          ),
        ),

        const SizedBox(height: AppSizing.space24),
        const SectionHeader(title: 'Marco de evaluación'),

        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.verified_outlined,
                    size: 20,
                    color: context.colors.success,
                  ),
                  const SizedBox(width: AppSizing.space12),
                  Expanded(
                    child: Text(
                      identity.standard,
                      style: context.type.cardTitle.copyWith(
                        color: context.colors.success,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSizing.space12),
              Text(ProjectContent.qualityStandard, style: context.type.body),
            ],
          ),
        ),

        const SizedBox(height: AppSizing.space24),
        const SectionHeader(title: 'Contribución a los ODS'),

        for (final goal in ProjectContent.goals)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSizing.space12),
            child: GlassCard(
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
                          color: goal.color,
                        ),
                        child: Center(
                          child: Text(
                            '${goal.number}',
                            style: context.type.metricSmall.copyWith(
                              // Los colores ODS son marcas oficiales de
                              // Naciones Unidas: no cambian con el tema, así
                              // que su primer plano tampoco.
                              color: context.colors.onSaturated,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSizing.space16),
                      Expanded(
                        child: Text(goal.title, style: context.type.cardTitle),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSizing.space12),
                  Text(goal.contribution, style: context.type.body),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Punto numerado de una lista ordenada (objetivos específicos).
class _NumberedItem extends StatelessWidget {
  const _NumberedItem({required this.index, required this.text});

  final int index;
  final String text;

  @override
  Widget build(BuildContext context) {
    final accent = context.colors.brandAlt;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: accent.withValues(alpha: 0.14),
            border: Border.all(color: accent.withValues(alpha: 0.32)),
          ),
          child: Center(
            child: Text(
              '$index',
              style: context.type.overline.copyWith(color: accent),
            ),
          ),
        ),
        const SizedBox(width: AppSizing.space12),
        Expanded(child: Text(text, style: context.type.body)),
      ],
    );
  }
}

class _PersonRow extends StatelessWidget {
  const _PersonRow({
    required this.icon,
    required this.name,
    required this.role,
    required this.accent,
  });

  final IconData icon;
  final String name;
  final String role;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: accent.withValues(alpha: 0.14),
            border: Border.all(color: accent.withValues(alpha: 0.3)),
          ),
          child: Icon(icon, color: accent, size: 22),
        ),
        const SizedBox(width: AppSizing.space16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: context.type.cardTitle),
              const SizedBox(height: 3),
              Text(role, style: context.type.bodySmall),
            ],
          ),
        ),
      ],
    );
  }
}
