import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/motion.dart';
import '../../providers/research_provider.dart';
import '../../providers/settings_provider.dart';
import '../foundation/glass_card.dart';
import '../foundation/gradient_button.dart';

/// Tarjeta del turno en curso, con el botón de cierre del protocolo.
///
/// Aparece en Inicio y en Control — las dos pantallas donde el guardia pasa la
/// noche — porque el botón de finalizar no puede estar escondido en un menú: es
/// la última acción del protocolo y la que dispara la recolección del dato.
///
/// Cuando no hay turno abierto no ocupa espacio: el módulo de estudio no debe
/// estorbar a quien sólo está usando la prenda.
class ActiveShiftCard extends StatefulWidget {
  const ActiveShiftCard({super.key, this.showFinishButton = true});

  /// En Control la tarjeta va sin botón: la acción vive en Inicio para que no
  /// haya dos botones de finalizar compitiendo en la misma sesión.
  final bool showFinishButton;

  @override
  State<ActiveShiftCard> createState() => _ActiveShiftCardState();
}

class _ActiveShiftCardState extends State<ActiveShiftCard> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    // El reloj se muestra con resolución de minutos, así que refrescar cada 20 s
    // basta y evita repintar la tarjeta sesenta veces por minuto durante doce
    // horas.
    _ticker = Timer.periodic(
      const Duration(seconds: 20),
      (_) => setState(() {}),
    );
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _confirmFinish() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('¿Finalizar el turno?'),
        content: const Text(
          'Se apagará la calefacción, se guardarán los datos de temperatura de '
          'la noche y pasarás a cuatro preguntas rápidas.\n\n'
          'Esta acción no se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Seguir usando'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Finalizar y evaluar'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    await context.read<ResearchProvider>().endShift();
  }

  @override
  Widget build(BuildContext context) {
    final research = context.watch<ResearchProvider>();
    final session = research.session;

    if (research.stage != ResearchStage.registrando || session == null) {
      return const SizedBox.shrink();
    }

    final metrics = research.liveMetrics;
    final settings = context.watch<SettingsProvider>();
    final accent = context.colors.info;

    return Padding(
      padding: const EdgeInsets.only(top: AppSizing.space12),
      child: GlassCard(
        glowColor: accent,
        padding: const EdgeInsets.all(AppSizing.space16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _RecordingDot(color: accent),
                const SizedBox(width: AppSizing.space8),
                Expanded(
                  child: Text(
                    'TURNO EN CURSO · PRUEBA DE CAMPO',
                    style: context.type.overline.copyWith(color: accent),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSizing.space12),
            Text(
              session.participant.shortLabel,
              style: context.type.cardTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: AppSizing.space4),
            Text(
              'Inicio declarado ${session.participant.shiftStart.format()} · '
              '${session.participant.shiftDateIso}',
              style: context.type.bodySmall.copyWith(
                color: context.colors.textMuted,
              ),
            ),
            const SizedBox(height: AppSizing.space16),
            Row(
              children: [
                _ShiftStat(
                  label: 'REGISTRANDO',
                  value: _formatElapsed(session.elapsed),
                ),
                _ShiftStat(
                  label: 'PROMEDIO',
                  value: metrics.sampleCount == 0
                      ? '—'
                      : settings.format(metrics.averageCelsius),
                ),
                _ShiftStat(
                  label: 'MUESTRAS',
                  value: '${metrics.sampleCount}',
                ),
              ],
            ),
            if (widget.showFinishButton) ...[
              const SizedBox(height: AppSizing.space16),
              // Sin ícono a propósito: es el rótulo más largo de la app y el
              // ícono le robaba 36 dp justo donde hacen falta. Un botón de
              // ancho completo, solo en su tarjeta y con el texto centrado no
              // necesita un símbolo que lo explique.
              GradientButton(
                label: 'FINALIZAR TURNO Y EVALUAR',
                isLoading: research.isBusy,
                onPressed: research.isBusy ? null : _confirmFinish,
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// `4 h 12 min`, o `38 min` en la primera hora.
  static String _formatElapsed(Duration elapsed) {
    final hours = elapsed.inHours;
    final minutes = elapsed.inMinutes % 60;
    return hours == 0 ? '$minutes min' : '$hours h $minutes min';
  }
}

/// Punto rojo que late mientras se registra. Es la convención universal de
/// "esto está grabando" y ahorra explicar el estado con texto.
class _RecordingDot extends StatefulWidget {
  const _RecordingDot({required this.color});

  final Color color;

  @override
  State<_RecordingDot> createState() => _RecordingDotState();
}

class _RecordingDotState extends State<_RecordingDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppMotion.pulse,
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: 0.35, end: 1).animate(
        CurvedAnimation(parent: _controller, curve: AppMotion.loop),
      ),
      child: Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(shape: BoxShape.circle, color: widget.color),
      ),
    );
  }
}

class _ShiftStat extends StatelessWidget {
  const _ShiftStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: context.type.overline),
          const SizedBox(height: AppSizing.space4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.type.cardTitle,
          ),
        ],
      ),
    );
  }
}
