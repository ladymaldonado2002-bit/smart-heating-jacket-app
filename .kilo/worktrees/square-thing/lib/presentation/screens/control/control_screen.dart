import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/motion.dart';
import '../../providers/bluetooth_provider.dart';
import '../../providers/heat_level.dart';
import '../../providers/heater_provider.dart';
import '../../widgets/foundation/ambient_backdrop.dart';
import '../../widgets/foundation/entrance.dart';
import '../../widgets/foundation/alert_banner.dart';
import '../../widgets/foundation/glass_card.dart';
import '../../widgets/foundation/section_header.dart';
import '../../widgets/foundation/status_pill.dart';
import '../../widgets/research/active_shift_card.dart';
import '../../widgets/thermal/heat_level_selector.dart';
import '../../widgets/thermal/thermal_gauge.dart';

/// Control de temperatura.
///
/// El medidor compacto arriba hace de vista previa: al tocar un nivel, el color
/// de toda la pantalla se desplaza hacia el rango objetivo, así el usuario ve
/// a qué se parecerá la app cuando la prenda llegue ahí.
class ControlScreen extends StatefulWidget {
  const ControlScreen({super.key});

  @override
  State<ControlScreen> createState() => _ControlScreenState();
}

class _ControlScreenState extends State<ControlScreen> {
  /// Nivel bajo el dedo, para la vista previa antes de confirmar.
  HeatLevel? _previewing;

  Future<void> _select(HeatLevel level) async {
    setState(() => _previewing = level);

    final heater = context.read<HeaterProvider>();
    await heater.setLevel(level);
    if (!mounted) return;

    setState(() => _previewing = null);

    final failure = heater.failure;
    if (failure != null) {
      heater.clearFailure();
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(failure.message)));
      return;
    }

    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(
            level == HeatLevel.apagado
                ? 'Calefacción apagada'
                : 'Consigna: ${level.label} · ${level.targetRange}',
          ),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final heater = context.watch<HeaterProvider>();
    final isConnected = context.select<BluetoothProvider, bool>(
      (b) => b.isConnected,
    );

    final previewLevel = _previewing ?? heater.selectedLevel;
    final previewCelsius = previewLevel == HeatLevel.apagado
        ? heater.temperature
        : previewLevel.previewCelsius;
    final accent = context.colors.thermal.colorAt(previewCelsius);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: AppSizing.screenPadding,
        title: const Text('Control'),
      ),
      body: AmbientBackdrop(
        accent: accent,
        // El medidor de Control es compacto y va más abajo en la lista, así
        // que el halo baja con él en lugar de quedarse sobre la cabecera.
        haloAlignment: const Alignment(0, -0.15),
        haloScale: 1.1,
        child: SafeArea(
          top: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSizing.screenPadding,
              AppSizing.space8,
              AppSizing.screenPadding,
              AppSizing.space32,
            ),
            // Misma cascada que en Inicio: el orden en que entran las
            // tarjetas es el orden en que hay que leerlas.
            children: staggered([
              // Sin botón: la acción de finalizar vive en Inicio, para que no
              // haya dos botones de cerrar turno compitiendo. Aquí la tarjeta
              // sólo recuerda que se está registrando y para quién.
              const ActiveShiftCard(showFinishButton: false),

              if (!isConnected) ...[
                const AlertBanner(
                  severity: AlertSeverity.info,
                  title: 'Sin conexión',
                  // Una frase, no dos: esta pantalla se consulta de un vistazo
                  // y el aviso sólo tiene que decir qué hacer y dónde.
                  message: 'Conecta la chompa desde Inicio.',
                ),
                const SizedBox(height: AppSizing.space20),
              ],

              Center(
                child: ThermalGauge(
                  celsius: heater.temperature,
                  isHeating: heater.isHeating,
                  isLiveData: heater.isTelemetryLive,
                  diameter: AppSizing.gaugeDiameterCompact,
                  showBadge: false,
                ),
              ),

              const SizedBox(height: AppSizing.space24),

              const SectionHeader(title: 'Nivel de calor'),
              HeatLevelSelector(
                selected: heater.selectedLevel,
                isEnabled: isConnected && !heater.isSendingCommand,
                onSelected: _select,
              ),

              const SizedBox(height: AppSizing.space8),
              const HeatLevelDisclaimer(),

              const SizedBox(height: AppSizing.space24),

              const SectionHeader(title: 'Límite de seguridad'),
              _SafetyLimitCard(current: heater.temperature),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Tarjeta del tope de seguridad, con la posición actual sobre la escala.
class _SafetyLimitCard extends StatelessWidget {
  const _SafetyLimitCard({required this.current});

  final double current;

  @override
  Widget build(BuildContext context) {
    final progress = (current / ThermalRamp.safetyMax).clamp(0.0, 1.0);
    final color = context.colors.thermal.colorAt(current);

    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.shield_rounded,
                color: context.colors.info,
                size: 22,
              ),
              const SizedBox(width: AppSizing.space12),
              Expanded(
                child: Text('Tope del sistema', style: context.type.cardTitle),
              ),
              StatusPill(
                label: '${ThermalRamp.safetyMax.round()} ºC',
                color: context.colors.danger,
                dense: true,
              ),
            ],
          ),
          const SizedBox(height: AppSizing.space16),

          ClipRRect(
            borderRadius: BorderRadius.circular(AppSizing.radiusPill),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: progress),
              duration: AppMotion.drawIn,
              curve: AppMotion.standard,
              builder: (context, value, _) => LinearProgressIndicator(
                value: value,
                minHeight: 10,
                backgroundColor: context.colors.surfaceGlass,
                valueColor: AlwaysStoppedAnimation(color),
              ),
            ),
          ),

          const SizedBox(height: AppSizing.space12),
          Text(
            'El ESP32 corta la energía de los hilos al alcanzar el límite, '
            'aunque la app pida más calor. Esta protección vive en el firmware '
            'de la prenda, no en el teléfono.',
            style: context.type.bodySmall,
          ),
        ],
      ),
    );
  }
}
