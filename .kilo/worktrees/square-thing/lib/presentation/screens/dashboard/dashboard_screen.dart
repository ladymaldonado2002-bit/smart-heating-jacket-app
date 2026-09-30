import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/motion.dart';
import '../../providers/alerts_provider.dart';
import '../../providers/bluetooth_provider.dart';
import '../../providers/heater_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/foundation/ambient_backdrop.dart';
import '../../widgets/foundation/metric_cell.dart';
import '../../widgets/foundation/entrance.dart';
import '../../widgets/foundation/failure_snackbar.dart';
import '../../widgets/connection/connection_card.dart';
import '../../widgets/connection/device_picker_sheet.dart';
import '../../widgets/foundation/alert_banner.dart';
import '../../widgets/foundation/glass_card.dart';
import '../../widgets/foundation/gradient_button.dart';
import '../../widgets/research/active_shift_card.dart';
import '../../widgets/thermal/heater_power_button.dart';
import '../../widgets/thermal/thermal_gauge.dart';
import '../settings/settings_screen.dart';

/// Pantalla principal.
///
/// Jerarquía de arriba abajo, siguiendo el orden en que un guardia necesita la
/// información: ¿está conectada? → ¿qué temperatura hace? → encender/apagar.
/// La acción principal queda al alcance del pulgar, en la mitad inferior.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  Future<void> _scanAndConnect(BuildContext context) async {
    final bluetooth = context.read<BluetoothProvider>();

    final devices = await bluetooth.scan();
    if (!context.mounted) return;

    if (devices.isEmpty) {
      showFailureSnackBar(context, bluetooth.failure, bluetooth.clearFailure);
      return;
    }

    // Una sola chompa: se conecta sin molestar al usuario con un selector.
    var target = devices.first;
    if (devices.length > 1) {
      final chosen = await DevicePickerSheet.show(context, devices);
      if (chosen == null || !context.mounted) return;
      target = chosen;
    }

    final connected = await bluetooth.connectTo(target);
    if (!context.mounted) return;

    if (connected) {
      _showMessage(context, 'Chompa conectada');
    } else {
      showFailureSnackBar(context, bluetooth.failure, bluetooth.clearFailure);
    }
  }

  Future<void> _disconnect(BuildContext context) async {
    await context.read<BluetoothProvider>().disconnect();
    if (!context.mounted) return;
    _showMessage(context, 'Chompa desconectada');
  }

  Future<void> _toggleHeating(BuildContext context) async {
    final heater = context.read<HeaterProvider>();
    await heater.toggle();
    if (!context.mounted) return;
    showFailureSnackBar(context, heater.failure, heater.clearFailure);
  }


  void _showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final heater = context.watch<HeaterProvider>();
    final bluetooth = context.watch<BluetoothProvider>();
    final accent = context.colors.thermal.colorAt(heater.temperature);

    // Las alertas se evalúan tras el frame para no llamar a notifyListeners()
    // durante el build de otro provider.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!context.mounted) return;
      context.read<AlertsProvider>().evaluateTemperature(heater.temperature);
    });

    return Scaffold(
      appBar: AppBar(
        titleSpacing: AppSizing.screenPadding,
        title: const Text(AppStrings.appName),
        actions: [
          IconButton(
            icon: const Icon(Icons.tune_rounded),
            tooltip: 'Configuración',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            ),
          ),
          const SizedBox(width: AppSizing.space8),
        ],
      ),
      // El fondo respira con la temperatura: veladura arriba y halo radial
      // detrás del medidor, los dos teñidos por la lectura actual.
      body: AmbientBackdrop(
        accent: accent,
        child: SafeArea(
          top: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSizing.screenPadding,
              AppSizing.space8,
              AppSizing.screenPadding,
              AppSizing.space32,
            ),
            // La cascada dicta el orden de lectura de la pantalla: primero
            // si hay enlace, después si hay turno abierto, luego la lectura y
            // sólo al final los controles. Ver `Entrance`.
            children: staggered([
              ConnectionCard(
                status: bluetooth.status,
                label: bluetooth.statusLabel,
                deviceId: bluetooth.connectedDevice?.id,
              ),

              const _OverheatAlert(),

              // Turno de prueba en curso. Va aquí arriba, no al final de la
              // pantalla: es el único sitio que el guardia mira sin desplazar,
              // y el botón de cerrar el turno no puede quedar bajo el pliegue.
              const ActiveShiftCard(),

              // El medidor es el héroe: entra un punto más tarde que el resto
              // y con escala, no con desplazamiento. La diferencia de
              // tratamiento es lo que lo separa de las tarjetas que lo rodean.
              Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: AppSizing.space24,
                ),
                child: Center(
                  child: ThermalGauge(
                    celsius: heater.temperature,
                    isHeating: heater.isHeating,
                    isLiveData: heater.isTelemetryLive,
                  ),
                ),
              ).animate().fadeIn(duration: AppMotion.drawIn).scale(
                begin: const Offset(0.92, 0.92),
                curve: AppMotion.emphasized,
              ),

              const _SupportStats(),

              const SizedBox(height: AppSizing.space16),

              GradientButton(
                label: bluetooth.isConnected
                    ? 'DESCONECTAR'
                    : 'BUSCAR CHOMPA',
                icon: bluetooth.isConnected
                    ? Icons.bluetooth_disabled_rounded
                    : Icons.bluetooth_searching_rounded,
                variant: GradientButtonVariant.outlined,
                isLoading: bluetooth.isBusy,
                onPressed: bluetooth.isBusy
                    ? null
                    : () => bluetooth.isConnected
                          ? _disconnect(context)
                          : _scanAndConnect(context),
              ),

              // 12 y no 16: los dos botones son un mismo grupo de controles,
              // y separarlos igual que del bloque de datos los desharía.
              const SizedBox(height: AppSizing.space12),

              HeaterPowerButton(
                isHeating: heater.isHeating,
                isEnabled: bluetooth.isConnected,
                isSending: heater.isSendingCommand,
                accent: accent,
                subtitle: bluetooth.isConnected
                    ? 'Consigna: ${heater.selectedLevel.label}'
                    : 'Conecta la chompa para activarla',
                onToggle: () => _toggleHeating(context),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Banner de sobrecalentamiento. Ocupa espacio sólo cuando aplica.
class _OverheatAlert extends StatelessWidget {
  const _OverheatAlert();

  @override
  Widget build(BuildContext context) {
    final isVisible = context.select<AlertsProvider, bool>(
      (alerts) => alerts.isVisible(ChompaAlert.sobrecalentamiento),
    );

    if (!isVisible) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: AppSizing.space12),
      child: AlertBanner(
        severity: AlertSeverity.danger,
        title: 'Temperatura alta',
        message:
            'La prenda superó los 40 ºC. Baja el nivel de calor o apágala unos '
            'minutos.',
        onDismiss: () => context.read<AlertsProvider>().dismiss(
          ChompaAlert.sobrecalentamiento,
        ),
      ),
    );
  }
}

/// Fila de indicadores rápidos: batería y origen del dato.
/// Datos de apoyo del medidor: batería y origen de la lectura.
///
/// ## Por qué dejaron de ser dos tarjetas
///
/// Antes eran dos `GlassCard` con un anillo de batería de 54 px y una cifra de
/// 22 pt. El problema no era que estuvieran mal hechas, sino que competían: en
/// una pantalla cuyo héroe es una cifra de 88 pt dentro de un arco, cualquier
/// otro gráfico circular a media altura se disputa la primera mirada.
///
/// Ahora son **una sola tira** de dos celdas con un filo de 1 px entre ellas.
/// Cada celda es un par etiqueta/valor, sin gráfico propio y con el valor en el
/// cuerpo de una tarjeta corriente. Siguen estando a la vista, y ahora se leen
/// *después* del medidor en lugar de antes.
///
/// La batería va en gris apagado a propósito: el prototipo todavía no la
/// reporta, y un dato ausente no debe pesar lo mismo que uno presente.
class _SupportStats extends StatelessWidget {
  const _SupportStats();

  @override
  Widget build(BuildContext context) {
    final heater = context.watch<HeaterProvider>();
    final settings = context.watch<SettingsProvider>();
    final isLive = heater.isTelemetryLive;

    return GlassCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSizing.space16,
        vertical: AppSizing.space12,
      ),
      borderRadius: AppSizing.radiusSmall,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Expanded(
              child: MetricCell(
                icon: Icons.battery_unknown_rounded,
                label: 'Batería',
                value: 'No disponible',
                // Estado neutral, no error: el prototipo no publica el nivel
                // por Bluetooth. Ver la nota del Historial.
                isMuted: true,
                emphasis: MetricEmphasis.support,
              ),
            ),
            VerticalDivider(
              width: AppSizing.space20,
              thickness: 1,
              color: context.colors.border,
            ),
            Expanded(
              child: MetricCell(
                icon: isLive
                    ? Icons.sensors_rounded
                    : Icons.sensors_off_rounded,
                label: 'Lectura',
                value: settings.format(heater.temperature),
                caption: isLive ? 'Sensor DS18B20' : 'Sin lectura',
                isMuted: !isLive,
                accent: isLive ? context.colors.success : null,
                emphasis: MetricEmphasis.support,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
