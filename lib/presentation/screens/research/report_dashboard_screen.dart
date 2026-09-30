import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/research_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../domain/entities/research/study_statistics.dart';
import '../../providers/research_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/foundation/empty_state.dart';
import '../../widgets/foundation/entrance.dart';
import '../../widgets/foundation/metric_cell.dart';
import '../../widgets/foundation/glass_card.dart';
import '../../widgets/foundation/section_header.dart';
import '../../widgets/research/report_skeleton.dart';
import '../../widgets/research/satisfaction_heatmap.dart';
import '../../widgets/foundation/ambient_backdrop.dart';

/// Panel de resultados del estudio.
///
/// Es la pantalla que contesta "¿funcionó el prototipo?" sin abrir Excel. No
/// sustituye al reporte —los datos se siguen tabulando fuera— sino que permite
/// mirar el avance a mitad del trabajo de campo, cuando todavía se puede
/// corregir algo.
///
/// ## Orden de lectura
///
/// De lo general a lo detallado, que es como se defiende un resultado: primero
/// la cifra global con su `n`, después el reparto de respuestas en el mapa de
/// calor, y sólo entonces la tabla con media, desviación y top-two-box por ítem.
/// Al final las métricas térmicas, que son el contrapeso objetivo de lo que la
/// encuesta mide por percepción.
///
/// ## Por qué se puede recargar tirando hacia abajo
///
/// Los agregados se calculan sobre la memoria del provider, no sobre el
/// fichero. Eso basta mientras la app sea la única que escribe, pero el panel
/// es justo la pantalla donde deja de serlo: se borran sesiones, se exporta, y
/// en trabajo de campo el `estudio_campo/` se toca por `adb`. Tirar hacia abajo
/// vuelve a leer el disco, que es la manera de comprobar que lo que se está
/// mirando es lo que hay guardado —y lo que se va a tabular después—.
class ReportDashboardScreen extends StatelessWidget {
  const ReportDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final research = context.watch<ResearchProvider>();
    final stats = research.statistics;

    final Widget content;
    if (research.isReloading) {
      // Esqueleto en lugar de las cifras viejas atenuadas: durante la relectura
      // los números de pantalla pueden ser ya falsos —la sesión que se acaba de
      // borrar sigue contando— y un panel de resultados que enseña una cifra
      // caduca es peor que uno que no enseña ninguna.
      content = const ReportSkeleton();
    } else if (stats.hasData) {
      content = _Results(stats: stats);
    } else {
      // El estado vacío no desplaza por sí mismo, y es justo donde alguien va a
      // querer tirar hacia abajo: "no hay resultados" es la pantalla que uno no
      // se cree. Se le da altura de pantalla completa dentro de un scroll
      // siempre arrastrable para que el gesto llegue al indicador sin que el
      // contenido deje de estar centrado.
      content = LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: const EmptyState(
              icon: Icons.insights_outlined,
              title: 'Todavía no hay resultados',
              message:
                  'Los promedios y el mapa de calor aparecen en cuanto se '
                  'complete el primer turno con su encuesta.',
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: const Text('Resultados del estudio'),
      ),
      body: AmbientBackdrop(
        accent: context.colors.brand,
        showHalo: false,
        child: SafeArea(
          top: false,
          child: RefreshIndicator(
            onRefresh: () => context.read<ResearchProvider>().reload(),
            color: context.colors.brand,
            backgroundColor: context.colors.surface,
            child: content,
          ),
        ),
      ),
    );
  }
}

class _Results extends StatelessWidget {
  const _Results({required this.stats});

  final StudyStatistics stats;

  @override
  Widget build(BuildContext context) {
    return ListView(
      // Con un solo turno completado la lista no llena la pantalla, y en
      // Android sin overscroll el gesto de recargar no llegaría a dispararse.
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppSizing.screenPadding,
        AppSizing.space8,
        AppSizing.screenPadding,
        AppSizing.space32,
      ),
      // Misma cascada que el resto de la app: de lo general a lo detallado,
      // que es además el orden en que se defiende un resultado.
      children: staggered([
        _HeadlineCard(stats: stats),

        const SizedBox(height: AppSizing.space24),
        const SectionHeader(title: 'Distribución de respuestas'),

        GlassCard(
          padding: const EdgeInsets.all(AppSizing.space16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SatisfactionHeatmap(stats: stats),
              const SizedBox(height: AppSizing.space12),
              Text(
                'Cada celda es el número de veces que se marcó ese punto de la '
                'escala. 1 es el peor resultado y 5 el mejor en los cuatro '
                'ítems.',
                style: context.type.bodySmall.copyWith(
                  color: context.colors.textMuted,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: AppSizing.space24),
        const SectionHeader(title: 'Resumen estadístico'),

        GlassCard(
          padding: const EdgeInsets.all(AppSizing.space16),
          child: Column(
            children: [
              for (final item in stats.items) ...[
                if (item != stats.items.first) ...[
                  const SizedBox(height: AppSizing.space12),
                  Divider(color: context.colors.border, height: 1),
                  const SizedBox(height: AppSizing.space12),
                ],
                _ItemSummary(item: item),
              ],
            ],
          ),
        ),

        const SizedBox(height: AppSizing.space12),
        Text(
          'Media ± desviación estándar muestral (n − 1), calculada sobre una '
          'media por guardia para que quien haya hecho dos turnos no pese el '
          'doble. "≥ 4" es la proporción de respuestas en los dos puntos altos '
          'de la escala.',
          style: context.type.bodySmall.copyWith(
            color: context.colors.textMuted,
          ),
        ),

        const SizedBox(height: AppSizing.space24),
        const SectionHeader(title: 'Comportamiento térmico'),

        _ThermalCard(stats: stats),
      ]),
    );
  }
}

/// Cifra de cabecera: la media global del prototipo.
class _HeadlineCard extends StatelessWidget {
  const _HeadlineCard({required this.stats});

  final StudyStatistics stats;

  @override
  Widget build(BuildContext context) {
    final mean = stats.overallMean;

    return GlassCard(
      glowColor: context.colors.brand,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('SATISFACCIÓN GLOBAL', style: context.type.overline),
          const SizedBox(height: AppSizing.space12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                mean == null ? '—' : formatDecimal(mean, 2),
                style: context.type.metricLarge,
              ),
              const SizedBox(width: AppSizing.space8),
              Text(
                'de 5',
                style: context.type.body.copyWith(
                  color: context.colors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSizing.space12),
          Text(
            '${stats.respondentCount} de ${ResearchConfig.participantTarget} '
            'guardias · ${stats.completedSessionCount} turnos completados',
            style: context.type.bodySmall.copyWith(
              color: context.colors.textSecondary,
            ),
          ),
          if (stats.pendingSurveyCount > 0) ...[
            const SizedBox(height: AppSizing.space12),
            Row(
              children: [
                Icon(
                  Icons.assignment_late_outlined,
                  size: 18,
                  color: context.colors.warning,
                ),
                const SizedBox(width: AppSizing.space8),
                Expanded(
                  child: Text(
                    '${stats.pendingSurveyCount} turno(s) sin encuesta. No '
                    'entran en estas cifras.',
                    style: context.type.bodySmall.copyWith(
                      color: context.colors.warning,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Una fila de la tabla de resumen: media, dispersión y top-two-box.
class _ItemSummary extends StatelessWidget {
  const _ItemSummary({required this.item});

  final ItemStatistics item;

  @override
  Widget build(BuildContext context) {
    final mean = item.mean;
    final sd = item.standardDeviation;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.question.dimension, style: context.type.cardTitle),
                  const SizedBox(height: 2),
                  Text(
                    item.question.isoCharacteristic,
                    style: context.type.caption,
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSizing.space12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  mean == null ? '—' : formatDecimal(mean, 2),
                  style: context.type.metricMedium,
                ),
                Text(
                  // Con un solo guardia la desviación no está definida: se dice,
                  // en lugar de escribir un 0 que se leería como "todos
                  // coinciden".
                  sd == null
                      ? 'n = ${item.guardCount}'
                      : '± ${formatDecimal(sd, 2)} · n = ${item.guardCount}',
                  style: context.type.bodySmall.copyWith(
                    color: context.colors.textSecondary,
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: AppSizing.space8),
        _TopTwoBoxBar(item: item),
      ],
    );
  }
}

/// Proporción de respuestas en los dos puntos altos de la escala.
///
/// Se dibuja como barra y no sólo como porcentaje porque es una proporción, y
/// una proporción se compara mucho más rápido por longitud que leyendo cuatro
/// números con coma.
class _TopTwoBoxBar extends StatelessWidget {
  const _TopTwoBoxBar({required this.item});

  final ItemStatistics item;

  @override
  Widget build(BuildContext context) {
    final ratio = item.topTwoBoxRatio;

    return Row(
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppSizing.radiusPill),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 6,
              backgroundColor: context.colors.gaugeTrack,
              // Verde de estado, no el naranja del mapa: aquí la magnitud ya no
              // es "cuántos" sino "qué tan bien", y mezclar los dos colores
              // haría creer que la barra y las celdas miden lo mismo.
              valueColor: AlwaysStoppedAnimation(context.colors.success),
            ),
          ),
        ),
        const SizedBox(width: AppSizing.space12),
        SizedBox(
          width: 72,
          child: Text(
            item.hasData ? '${(ratio * 100).round()} % ≥ 4' : 'sin datos',
            textAlign: TextAlign.end,
            style: context.type.bodySmall.copyWith(
              color: context.colors.textSecondary,
            ),
          ),
        ),
      ],
    );
  }
}

class _ThermalCard extends StatelessWidget {
  const _ThermalCard({required this.stats});

  final StudyStatistics stats;

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final celsius = stats.meanCelsius;
    final optimal = stats.meanOptimalRatio;

    // La misma celda que Inicio e Historial: dos cifras del estudio no tienen
    // por qué mirarse distinto que dos cifras de una sesión.
    return GlassCard(
      padding: const EdgeInsets.all(AppSizing.space16),
      child: MetricBoard(
        cells: [
          MetricCell(
            icon: Icons.thermostat_rounded,
            label: 'Temperatura media',
            value: celsius == null ? '—' : settings.format(celsius),
            // Sin dato todavía: gris, como cualquier otra ausencia de la app.
            isMuted: celsius == null,
            accent: celsius == null
                ? null
                : context.colors.thermal.colorAt(celsius),
          ),
          MetricCell(
            icon: Icons.check_circle_rounded,
            label: 'Tiempo en rango',
            value: optimal == null ? '—' : '${(optimal * 100).round()} %',
            isMuted: optimal == null,
            accent: optimal == null
                ? null
                : context.colors.thermal.colorOfBand(ThermalBand.optimo),
          ),
        ],
      ),
    );
  }
}
/// Número con coma decimal.
///
/// La app está en español y el reporte se abre en un Excel configurado en
/// español: un 4.25 en pantalla y un 4,25 en la hoja invitan a pensar que son
/// cifras distintas.
String formatDecimal(double value, int decimals) =>
    value.toStringAsFixed(decimals).replaceAll('.', ',');
