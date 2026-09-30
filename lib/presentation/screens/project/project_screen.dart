import 'package:flutter/material.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../content/project_content.dart';
import '../../widgets/foundation/glass_card.dart';
import '../../widgets/foundation/ambient_backdrop.dart';
import '../../widgets/foundation/entrance.dart';
import '../../widgets/foundation/icon_tile.dart';
import '../../widgets/foundation/section_header.dart';
import '../../widgets/project/credibility_strip.dart';
import '../research/study_admin_screen.dart';
import 'about_project_screen.dart';
import 'how_it_works_screen.dart';
import 'project_credits_screen.dart';
import 'safety_screen.dart';
import 'tech_specs_screen.dart';

/// Índice de la sección Proyecto: cabecera del trabajo y tarjetas que abren la
/// documentación.
class ProjectScreen extends StatelessWidget {
  const ProjectScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: AppSizing.screenPadding,
        title: const Text('Proyecto'),
      ),
      // Sin halo: aquí no hay instrumento que iluminar. Esta pantalla es
      // institucional y se lee, no se vigila.
      body: AmbientBackdrop(
        accent: context.colors.brand,
        showHalo: false,
        child: SafeArea(
          top: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSizing.screenPadding,
              AppSizing.space8,
              AppSizing.screenPadding,
              AppSizing.space32,
            ),
            children: staggered([
              const _ProjectHeader(),
              const SizedBox(height: AppSizing.space24),
              const SectionHeader(title: 'Documentación'),

              _ProjectTile(
                icon: Icons.info_outline_rounded,
                accent: context.colors.info,
                title: 'Acerca del proyecto',
                subtitle: 'Problema, objetivos, autoría y ODS',
                destination: const AboutProjectScreen(),
              ),
              _ProjectTile(
                icon: Icons.settings_suggest_rounded,
                accent: context.colors.brand,
                title: '¿Cómo funciona?',
                subtitle: 'Cadena de calor y rangos de temperatura',
                destination: const HowItWorksScreen(),
              ),
              _ProjectTile(
                icon: Icons.memory_rounded,
                accent: context.colors.brandAlt,
                title: 'Especificaciones técnicas',
                subtitle: 'Electrónica, energía, textil y rangos',
                destination: const TechSpecsScreen(),
              ),
              _ProjectTile(
                icon: Icons.health_and_safety_rounded,
                accent: context.colors.success,
                title: 'Seguridad y uso',
                subtitle: 'Protocolo de jornada y límites del sistema',
                destination: const SafetyScreen(),
              ),
              _ProjectTile(
                icon: Icons.menu_book_rounded,
                accent: context.colors.textSecondary,
                title: 'Ficha del proyecto',
                subtitle: 'Título, autoría, dirección e institución',
                destination: const ProjectCreditsScreen(),
              ),
              _ProjectTile(
                icon: Icons.folder_shared_outlined,
                accent: context.colors.warning,
                title: 'Estudio de campo',
                subtitle: 'Sesiones registradas y exportación del reporte',
                destination: const StudyAdminScreen(),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _ProjectHeader extends StatelessWidget {
  const _ProjectHeader();

  @override
  Widget build(BuildContext context) {
    final identity = ProjectContent.identity;

    return GlassCard(
      glowColor: context.colors.brand,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppSizing.radiusSmall),
                  gradient: context.colors.brandGradient,
                  boxShadow: [
                    BoxShadow(
                      color: context.colors.brand.withValues(alpha: 0.4),
                      blurRadius: AppSizing.glowBlurSoft,
                    ),
                  ],
                ),
                child: Icon(
                  Icons.checkroom_rounded,
                  color: context.colors.onBrand,
                  size: 30,
                ),
              ),
              const SizedBox(width: AppSizing.space16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(AppStrings.appName, style: context.type.sectionTitle),
                    const SizedBox(height: 2),
                    Text(
                      'Trabajo de titulación',
                      style: context.type.bodySmall.copyWith(
                        color: context.colors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: AppSizing.space12),
          CredibilityStrip(text: identity.credibilityLine),

          const SizedBox(height: AppSizing.space16),
          Text(ProjectContent.whatItIs, style: context.type.body),

          const SizedBox(height: AppSizing.space16),
          const _QuickFacts(),

          const SizedBox(height: AppSizing.space16),
          Wrap(
            spacing: AppSizing.space8,
            runSpacing: AppSizing.space8,
            children: [
              for (final goal in ProjectContent.goals)
                _GoalChip(goal: goal),
            ],
          ),
        ],
      ),
    );
  }
}

/// Los cuatro datos del prototipo, en rejilla de dos columnas.
///
/// La portada tenía sólo prosa: una frase de qué es y los badges de ODS. Quien
/// abre esta pantalla para comprobar un dato —qué microcontrolador lleva, hasta
/// cuántos grados sube— tenía que entrar a la ficha técnica y desplazarse.
///
/// Cuatro pares etiqueta/valor no son una tabla: son lo mínimo que convierte la
/// portada en algo consultable. El resto sigue en la ficha, que es donde tiene
/// que estar.
class _QuickFacts extends StatelessWidget {
  const _QuickFacts();

  @override
  Widget build(BuildContext context) {
    final facts = ProjectContent.quickFacts;

    return Column(
      children: [
        for (var i = 0; i < facts.length; i += 2)
          Padding(
            padding: EdgeInsets.only(
              bottom: i + 2 < facts.length ? AppSizing.space8 : 0,
            ),
            // `IntrinsicHeight` para que las dos celdas de la fila midan lo
            // mismo aunque una lleve un valor de dos líneas. Sin él, `stretch`
            // pide altura infinita dentro de una columna sin alto acotado.
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _FactCell(fact: facts[i])),
                  const SizedBox(width: AppSizing.space8),
                  Expanded(
                    child: i + 1 < facts.length
                        ? _FactCell(fact: facts[i + 1])
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _FactCell extends StatelessWidget {
  const _FactCell({required this.fact});

  final (String, String) fact;

  @override
  Widget build(BuildContext context) {
    final (label, value) = fact;

    return Semantics(
      label: '$label: $value',
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSizing.space12,
            vertical: AppSizing.space8,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSizing.radiusCompact),
            // Superficie elevada, no un relleno de color: estos cuatro datos
            // son neutros y la única capa expresiva de color de la app es la
            // rampa térmica.
            color: context.colors.surfaceElevated.withValues(alpha: 0.5),
            border: Border.all(color: context.colors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label.toUpperCase(),
                style: context.type.overline,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: context.type.bodySmall.copyWith(
                  color: context.colors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 2,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Badge de ODS que abre su explicación al tocarlo.
///
/// Un número suelto no defiende nada ante un tribunal; al abrirse cuenta cómo
/// contribuye **este** proyecto al objetivo. Se mantiene el aspecto de píldora
/// del sistema de diseño y sólo se le añade el afordance táctil.
class _GoalChip extends StatelessWidget {
  const _GoalChip({required this.goal});

  final SustainableGoal goal;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'ODS ${goal.number}, ${goal.title}. Toca para ver la '
          'contribución del proyecto',
      child: ExcludeSemantics(
        child: Material(
          color: goal.color.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(AppSizing.radiusPill),
          child: InkWell(
            onTap: () => _showGoal(context, goal),
            borderRadius: BorderRadius.circular(AppSizing.radiusPill),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 5,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppSizing.radiusPill),
                border: Border.all(color: goal.color.withValues(alpha: 0.5)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'ODS ${goal.number}',
                    style: context.type.pill.copyWith(color: goal.color),
                  ),
                  const SizedBox(width: AppSizing.space4),
                  Icon(
                    Icons.expand_more_rounded,
                    size: 14,
                    color: goal.color,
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

/// Hoja con la contribución del proyecto a un ODS concreto.
Future<void> _showGoal(BuildContext context, SustainableGoal goal) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSizing.space20,
          AppSizing.space8,
          AppSizing.space20,
          AppSizing.space24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    color: goal.color,
                  ),
                  child: Center(
                    child: Text(
                      '${goal.number}',
                      style: sheetContext.type.metricSmall.copyWith(
                        // Color oficial de Naciones Unidas: no cambia con el
                        // tema, así que su primer plano tampoco.
                        color: sheetContext.colors.onSaturated,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSizing.space16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'OBJETIVO DE DESARROLLO SOSTENIBLE',
                        style: sheetContext.type.overline,
                      ),
                      const SizedBox(height: 3),
                      Text(goal.title, style: sheetContext.type.cardTitle),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSizing.space20),
            Text(goal.contribution, style: sheetContext.type.body),
          ],
        ),
      ),
    ),
  );
}

class _ProjectTile extends StatelessWidget {
  const _ProjectTile({
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    required this.destination,
  });

  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;
  final Widget destination;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSizing.space12),
      child: Semantics(
        button: true,
        label: '$title. $subtitle',
        child: ExcludeSemantics(
          child: GlassCard(
            padding: const EdgeInsets.all(AppSizing.space16),
            onTap: () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => destination)),
            child: Row(
              children: [
                IconTile(icon: icon, accent: accent),
                const SizedBox(width: AppSizing.space16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: context.type.cardTitle),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: context.type.bodySmall.copyWith(
                          color: context.colors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, size: 26),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
