import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/research_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/research/csv_report.dart';
import '../../../domain/entities/research/survey.dart';
import '../../../domain/entities/research/test_session.dart';
import '../../providers/research_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/foundation/empty_state.dart';
import '../../widgets/foundation/glass_card.dart';
import '../../widgets/foundation/gradient_button.dart';
import '../../widgets/foundation/section_header.dart';
import 'report_dashboard_screen.dart';
import '../../widgets/foundation/ambient_backdrop.dart';

/// Panel de la investigadora: estado del estudio y exportación del reporte.
///
/// No está en la barra de navegación a propósito. Los cuatro destinos de abajo
/// son del guardia, y una pestaña con los datos de los ocho participantes
/// invitaría a curiosear durante el turno. Se llega desde el formulario de
/// registro y desde el cierre de sesión, que son los dos momentos en que el
/// teléfono está en manos de la investigadora.
class StudyAdminScreen extends StatelessWidget {
  const StudyAdminScreen({super.key});

  Future<void> _export(BuildContext context, CsvDialect dialect) async {
    final research = context.read<ResearchProvider>();
    final report = await research.exportReport(dialect: dialect);
    if (!context.mounted) return;

    final error = research.error;
    if (error != null) {
      research.clearError();
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(error)));
      return;
    }

    if (report == null) return;

    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Reporte generado: ${report.sessionCount} sesiones y '
            '${report.sampleCount} muestras.',
          ),
        ),
      );
  }

  /// Hoja para elegir el dialecto antes de exportar.
  ///
  /// Se pregunta en lugar de asumir porque el mismo reporte tiene dos destinos
  /// con requisitos opuestos: la hoja de cálculo de la investigadora y el
  /// paquete estadístico con que se procesen los datos.
  Future<void> _chooseDialect(BuildContext context) async {
    final dialect = await showModalBottomSheet<CsvDialect>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSizing.space20,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'FORMATO DEL CSV',
                      style: sheetContext.type.overline,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSizing.space8),
            ListTile(
              leading: const Icon(Icons.table_view_rounded),
              title: const Text('Excel en español'),
              subtitle: const Text(
                'Separador ";" y decimales con coma. Abre directo con doble '
                'clic.',
              ),
              onTap: () =>
                  Navigator.of(sheetContext).pop(CsvDialect.spanishExcel),
            ),
            ListTile(
              leading: const Icon(Icons.functions_rounded),
              title: const Text('Internacional'),
              subtitle: const Text(
                'Separador "," y decimales con punto. Para SPSS, R o Python.',
              ),
              onTap: () =>
                  Navigator.of(sheetContext).pop(CsvDialect.international),
            ),
            const SizedBox(height: AppSizing.space12),
          ],
        ),
      ),
    );

    if (dialect == null || !context.mounted) return;
    await _export(context, dialect);
  }

  @override
  Widget build(BuildContext context) {
    final research = context.watch<ResearchProvider>();
    final sessions = research.sessions;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: const Text('Estudio de campo'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Recargar',
            onPressed: research.reload,
          ),
          const SizedBox(width: AppSizing.space8),
        ],
      ),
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
            children: [
              _StudyOverview(research: research),

              const SizedBox(height: AppSizing.space16),

              GradientButton(
                label: 'VER RESULTADOS',
                icon: Icons.insights_rounded,
                variant: GradientButtonVariant.outlined,
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const ReportDashboardScreen(),
                  ),
                ),
              ),

              const SizedBox(height: AppSizing.space12),

              GradientButton(
                label: 'EXPORTAR REPORTE',
                icon: Icons.ios_share_rounded,
                isLoading: research.isBusy,
                onPressed: sessions.isEmpty || research.isBusy
                    ? null
                    : () => _chooseDialect(context),
              ),

              const SizedBox(height: AppSizing.space12),
              Text(
                'Genera dos ficheros: uno con una fila por guardia (perfil, '
                'métricas y encuesta) y otro con una fila por lectura del '
                'sensor, para graficar la noche.',
                style: context.type.bodySmall.copyWith(
                  color: context.colors.textMuted,
                ),
              ),

              const SizedBox(height: AppSizing.space24),
              SectionHeader(title: 'Sesiones (${sessions.length})'),

              if (sessions.isEmpty)
                const EmptyState(
                  icon: Icons.science_outlined,
                  title: 'Sin sesiones todavía',
                  message:
                      'Registra el turno de un guardia para empezar a '
                      'recolectar datos.',
                )
              else
                for (final session in sessions)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSizing.space12),
                    child: _SessionCard(session: session),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StudyOverview extends StatelessWidget {
  const _StudyOverview({required this.research});

  final ResearchProvider research;

  @override
  Widget build(BuildContext context) {
    final completed = research.completedCount;
    const target = ResearchConfig.participantTarget;

    return GlassCard(
      glowColor: context.colors.brand,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('AVANCE DE LA MUESTRA', style: context.type.overline),
          const SizedBox(height: AppSizing.space12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text('$completed', style: context.type.metricLarge),
              const SizedBox(width: AppSizing.space8),
              Text(
                'de $target turnos completados',
                style: context.type.body.copyWith(
                  color: context.colors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSizing.space16),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppSizing.radiusPill),
            child: LinearProgressIndicator(
              value: research.studyProgress,
              minHeight: 10,
              backgroundColor: context.colors.gaugeTrack,
            ),
          ),
          if (research.pendingSurveyCount > 0) ...[
            const SizedBox(height: AppSizing.space16),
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
                    '${research.pendingSurveyCount} sesión(es) con datos '
                    'térmicos pero sin encuesta. Se exportan igual, con las '
                    'columnas de la encuesta vacías.',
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

class _SessionCard extends StatelessWidget {
  const _SessionCard({required this.session});

  final TestSession session;

  Future<void> _confirmDelete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('¿Borrar la sesión de ${session.participant.code}?'),
        content: const Text(
          'Se eliminan el perfil, las muestras de temperatura y la encuesta. '
          'No se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: context.colors.danger,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Borrar'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;
    await context.read<ResearchProvider>().deleteSession(session.id);
  }

  Color _statusColor(BuildContext context) => switch (session.status) {
    SessionStatus.registrando => context.colors.info,
    SessionStatus.pendienteEncuesta => context.colors.warning,
    SessionStatus.completada => context.colors.success,
  };

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final metrics = session.metrics;
    final survey = session.survey;
    final statusColor = _statusColor(context);

    return GlassCard(
      padding: const EdgeInsets.all(AppSizing.space16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      session.participant.shortLabel,
                      style: context.type.cardTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${session.participant.shiftDateIso} · inicio '
                      '${session.participant.shiftStart.format()}',
                      style: context.type.bodySmall.copyWith(
                        color: context.colors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppSizing.radiusPill),
                  color: statusColor.withValues(alpha: 0.16),
                  border: Border.all(
                    color: statusColor.withValues(alpha: 0.45),
                  ),
                ),
                child: Text(
                  session.status.label,
                  style: context.type.pill.copyWith(color: statusColor),
                ),
              ),
            ],
          ),

          const SizedBox(height: AppSizing.space16),

          Wrap(
            spacing: AppSizing.space16,
            runSpacing: AppSizing.space8,
            children: [
              _Metric(
                label: 'Promedio',
                value: metrics.sampleCount == 0
                    ? '—'
                    : settings.format(metrics.averageCelsius),
              ),
              _Metric(
                label: 'En óptimo',
                value: '${metrics.timeInOptimalPercent} %',
              ),
              _Metric(
                label: 'Duración',
                value: '${metrics.totalDuration.inMinutes} min',
              ),
              _Metric(label: 'Muestras', value: '${metrics.sampleCount}'),
              if (!metrics.hasLiveData && metrics.sampleCount > 0)
                _Metric(
                  label: 'Sensor',
                  value: 'sin lecturas',
                  isWarning: true,
                ),
            ],
          ),

          if (survey != null) ...[
            const SizedBox(height: AppSizing.space16),
            Divider(color: context.colors.border, height: 1),
            const SizedBox(height: AppSizing.space12),
            Row(
              children: [
                for (final question in SurveyCatalog.questions)
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          '${survey.valueOf(question) ?? '—'}',
                          style: context.type.cardTitle,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _shortLabel(question),
                          textAlign: TextAlign.center,
                          style: context.type.caption,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            if (survey.comment != null) ...[
              const SizedBox(height: AppSizing.space12),
              Text(
                '"${survey.comment}"',
                style: context.type.bodySmall.copyWith(
                  fontStyle: FontStyle.italic,
                  color: context.colors.textSecondary,
                ),
              ),
            ],
          ],

          const SizedBox(height: AppSizing.space8),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: context.colors.textMuted,
              ),
              onPressed: () => _confirmDelete(context),
              icon: const Icon(Icons.delete_outline_rounded, size: 20),
              label: const Text('Borrar'),
            ),
          ),
        ],
      ),
    );
  }

  /// Primera palabra de la dimensión, para que las cuatro columnas quepan.
  static String _shortLabel(SurveyQuestion question) =>
      question.dimension.split(' ').first;
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.value,
    this.isWarning = false,
  });

  final String label;
  final String value;
  final bool isWarning;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label.toUpperCase(), style: context.type.overline),
        const SizedBox(height: 2),
        Text(
          value,
          style: context.type.body.copyWith(
            fontWeight: FontWeight.w600,
            color: isWarning ? context.colors.warning : null,
          ),
        ),
      ],
    );
  }
}
