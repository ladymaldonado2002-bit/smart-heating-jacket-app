import 'package:flutter/material.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../content/project_content.dart';
import '../../widgets/foundation/glass_card.dart';
import '../../widgets/foundation/section_header.dart';
import '../../widgets/project/credibility_strip.dart';
import '../../widgets/project/spec_row.dart';
import 'info_scaffold.dart';

/// Portada académica del trabajo: título, autoría, dirección e institución.
///
/// Es la pantalla que se enseña primero ante un tribunal, así que reproduce la
/// jerarquía de una portada de tesis —naturaleza del trabajo, título, quién lo
/// firma, dónde y cuándo— en lugar de la de una pantalla de créditos de app.
class ProjectCreditsScreen extends StatelessWidget {
  const ProjectCreditsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final identity = ProjectContent.identity;
    final colors = context.colors;

    return InfoScaffold(
      title: 'Ficha del proyecto',
      accent: colors.brandAlt,
      icon: Icons.menu_book_rounded,
      lead:
          'Datos del trabajo de titulación al que corresponde este prototipo y '
          'la aplicación que lo controla.',
      children: [
        // --- Portada ---------------------------------------------------------
        GlassCard(
          glowColor: colors.brand,
          padding: const EdgeInsets.all(AppSizing.space24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'TRABAJO DE TITULACIÓN',
                style: context.type.overline.copyWith(color: colors.brand),
              ),
              const SizedBox(height: AppSizing.space16),
              Text(identity.thesisTitle, style: context.type.sectionTitle),
              const SizedBox(height: AppSizing.space20),
              const Divider(),
              const SizedBox(height: AppSizing.space20),
              CredibilityStrip(text: identity.credibilityLine),
            ],
          ),
        ),

        const SizedBox(height: AppSizing.space24),
        const SectionHeader(title: 'Datos del trabajo'),

        // Se reutiliza la fila de la ficha técnica: la portada y la hoja de
        // datos se leen igual, y eso es justo lo que hace que la sección
        // completa se perciba como un mismo documento.
        GlassCard(
          child: Column(
            children: [
              SpecRow(label: 'Autora', value: identity.author),
              _divider(context),
              SpecRow(label: 'Carrera', value: identity.career),
              _divider(context),
              SpecRow(label: 'Director', value: identity.advisor),
              _divider(context),
              SpecRow(label: 'Institución', value: identity.institution),
              _divider(context),
              SpecRow(label: 'Año', value: identity.year),
              _divider(context),
              SpecRow(
                label: 'Norma de evaluación',
                value: identity.standard,
                valueColor: colors.success,
              ),
            ],
          ),
        ),

        const SizedBox(height: AppSizing.space24),
        const SectionHeader(title: 'Sobre esta aplicación'),

        GlassCard(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  gradient: colors.brandGradient,
                ),
                child: Icon(
                  Icons.local_fire_department_rounded,
                  color: colors.onBrand,
                  size: 22,
                ),
              ),
              const SizedBox(width: AppSizing.space16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(AppStrings.appName, style: context.type.cardTitle),
                    const SizedBox(height: 3),
                    Text(
                      // La distinción de marca que atraviesa todo el proyecto,
                      // dicha explícitamente donde el tribunal la va a leer.
                      '${AppStrings.appName} es la aplicación de control; la '
                      'chompa es la prenda calefactable. Ambas se evalúan como '
                      'un único sistema.',
                      style: context.type.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Divisor tenue entre filas de la ficha.
  Widget _divider(BuildContext context) => Divider(
    height: AppSizing.space16,
    color: context.colors.border.withValues(alpha: 0.5),
  );
}
