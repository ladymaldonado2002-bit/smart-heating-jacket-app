import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/motion.dart';
import '../../providers/research_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/foundation/glass_card.dart';
import '../../widgets/foundation/gradient_button.dart';
import 'study_admin_screen.dart';
import '../../widgets/foundation/ambient_backdrop.dart';

/// Cierre del turno: acuse de recibo y resumen de la noche.
///
/// Cumple dos funciones distintas y por eso no se salta directamente al
/// formulario del siguiente guardia:
///
///   * al participante le devuelve algo por su noche de trabajo — ver la
///     temperatura media que aguantó es lo que hace que la prueba no se sienta
///     como rellenar un formulario para otro;
///   * a la investigadora le confirma, con cifras a la vista, que la sesión
///     quedó guardada antes de pasarle el teléfono al siguiente.
class SessionSavedScreen extends StatelessWidget {
  const SessionSavedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final research = context.watch<ResearchProvider>();
    final settings = context.watch<SettingsProvider>();
    final session = research.session;
    final metrics = session?.metrics;
    final survey = session?.survey;
    final accent = context.colors.success;

    return Scaffold(
      body: AmbientBackdrop(
        accent: accent,
        showHalo: false,
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSizing.screenPadding,
              AppSizing.space32,
              AppSizing.screenPadding,
              AppSizing.space32,
            ),
            children: [
              Center(
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: accent.withValues(alpha: 0.16),
                    border: Border.all(
                      color: accent.withValues(alpha: 0.45),
                      width: 2,
                    ),
                  ),
                  child: Icon(
                    Icons.check_rounded,
                    size: 52,
                    color: accent,
                  ),
                ),
              ).animate().scale(
                duration: AppMotion.slow,
                curve: AppMotion.emphasized,
                begin: const Offset(0.6, 0.6),
              ),

              const SizedBox(height: AppSizing.space24),

              Text(
                'Turno registrado',
                textAlign: TextAlign.center,
                style: context.type.screenTitle,
              ),
              const SizedBox(height: AppSizing.space8),
              Text(
                session == null
                    ? 'Los datos quedaron guardados en el teléfono.'
                    : 'Gracias, ${session.participant.fullName.split(' ').first}. '
                          'Tus datos quedaron guardados en el teléfono.',
                textAlign: TextAlign.center,
                style: context.type.body.copyWith(
                  color: context.colors.textSecondary,
                ),
              ),

              const SizedBox(height: AppSizing.space32),

              if (metrics != null)
                GlassCard(
                  glowColor: accent,
                  child: Column(
                    children: [
                      Text(
                        'RESUMEN DE LA NOCHE',
                        style: context.type.overline,
                      ),
                      const SizedBox(height: AppSizing.space16),
                      _SummaryRow(
                        label: 'Duración registrada',
                        value: _formatDuration(metrics.totalDuration),
                      ),
                      _SummaryRow(
                        label: 'Temperatura promedio',
                        value: metrics.sampleCount == 0
                            ? 'Sin muestras'
                            : settings.format(metrics.averageCelsius),
                      ),
                      _SummaryRow(
                        label: 'Rango alcanzado',
                        value: metrics.sampleCount == 0
                            ? '—'
                            : '${settings.format(metrics.minCelsius)} – '
                                  '${settings.format(metrics.maxCelsius)}',
                      ),
                      _SummaryRow(
                        label: 'Tiempo en rango óptimo',
                        value: '${metrics.timeInOptimalPercent} %',
                      ),
                      _SummaryRow(
                        label: 'Muestras guardadas',
                        value: '${metrics.sampleCount}',
                      ),
                      if (survey != null)
                        _SummaryRow(
                          label: 'Satisfacción promedio',
                          value:
                              '${survey.averageScore.toStringAsFixed(1)} / 5',
                          isLast: true,
                        ),
                    ],
                  ),
                ),

              if (metrics != null && !metrics.hasLiveData) ...[
                const SizedBox(height: AppSizing.space16),
                Row(
                  children: [
                    Icon(
                      Icons.sensors_off_rounded,
                      size: 18,
                      color: context.colors.warning,
                    ),
                    const SizedBox(width: AppSizing.space8),
                    Expanded(
                      child: Text(
                        'Esta sesión no recibió lecturas del sensor. Queda '
                        'marcada como tal en el reporte.',
                        style: context.type.bodySmall.copyWith(
                          color: context.colors.warning,
                        ),
                      ),
                    ),
                  ],
                ),
              ],

              const SizedBox(height: AppSizing.space32),

              GradientButton(
                label: 'REGISTRAR SIGUIENTE TURNO',
                icon: Icons.person_add_alt_rounded,
                onPressed: research.finishAndReset,
              ),

              const SizedBox(height: AppSizing.space12),

              GradientButton(
                label: 'PANEL DE LA INVESTIGADORA',
                icon: Icons.folder_shared_outlined,
                variant: GradientButtonVariant.outlined,
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const StudyAdminScreen()),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _formatDuration(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes % 60;
    return hours == 0 ? '$minutes min' : '$hours h $minutes min';
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.isLast = false,
  });

  final String label;
  final String value;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : AppSizing.space12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: context.type.body.copyWith(
                color: context.colors.textSecondary,
              ),
            ),
          ),
          Text(value, style: context.type.cardTitle),
        ],
      ),
    );
  }
}
