import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/constants/app_version.dart';
import '../../../core/constants/ble_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/theme_provider.dart';
import '../../content/project_content.dart';
import '../../providers/alerts_provider.dart';
import '../../providers/bluetooth_provider.dart';
import '../../providers/research_provider.dart';
import '../../providers/session_history_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/foundation/ambient_backdrop.dart';
import '../../widgets/foundation/confirm_dialog.dart';
import '../../widgets/foundation/entrance.dart';
import '../../widgets/foundation/failure_snackbar.dart';
import '../../widgets/settings/settings_section.dart';
import '../../widgets/settings/settings_segmented_control.dart';
import '../../widgets/settings/settings_tile.dart';
import '../project/project_credits_screen.dart';

/// Configuración de la app.
///
/// Un único sistema de filas y secciones ([SettingsSection] + [SettingsTile])
/// en lugar de una tarjeta a medida por bloque. La pantalla se limita a
/// declarar qué ajustes hay y en qué orden; la presentación es del sistema.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final theme = context.watch<ThemeProvider>();
    final colors = context.colors;

    return Scaffold(
      appBar: AppBar(titleSpacing: 0, title: const Text('Configuración')),
      body: AmbientBackdrop(
        accent: colors.brand,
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
              SettingsSection(
                title: 'Apariencia',
                footnote:
                    'Se recomienda el modo oscuro en turnos nocturnos para no '
                    'deslumbrar. "Sistema" sigue el ajuste del teléfono.',
                children: [
                  SettingsTile.control(
                    icon: Icons.palette_outlined,
                    accent: colors.info,
                    title: 'Tema',
                    subtitle: 'Cómo se ve la app de día y de noche',
                    control: SettingsSegmentedControl<ThemeMode>(
                      // Orden explícito y no `ThemeMode.values`: la enumeración
                      // de Flutter empieza por `system`, y la opción que el
                      // usuario busca primero es la que decide él.
                      values: const [
                        ThemeMode.light,
                        ThemeMode.dark,
                        ThemeMode.system,
                      ],
                      selected: theme.mode,
                      labelOf: (mode) => mode.label,
                      iconOf: (mode) => mode.icon,
                      onSelected: theme.setThemeMode,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: AppSizing.space24),
              SettingsSection(
                title: 'Unidades',
                footnote:
                    'El sensor siempre mide en grados Celsius; esto sólo '
                    'cambia cómo se muestran las lecturas.',
                children: [
                  SettingsTile.control(
                    icon: Icons.thermostat_rounded,
                    accent: colors.warning,
                    title: 'Temperatura',
                    subtitle: 'Unidad de las lecturas en toda la app',
                    control: SettingsSegmentedControl<TemperatureUnit>(
                      values: TemperatureUnit.values,
                      selected: settings.unit,
                      labelOf: (unit) => unit.label,
                      onSelected: settings.setUnit,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: AppSizing.space24),
              const _ConnectionSection(),

              const SizedBox(height: AppSizing.space24),
              SettingsSection(
                title: 'Alertas',
                children: [
                  SettingsTile.toggle(
                    icon: Icons.warning_amber_rounded,
                    accent: colors.danger,
                    title: 'Sobrecalentamiento',
                    subtitle: 'Avisa al superar los 40 ºC',
                    value: settings.overheatAlertsEnabled,
                    onChanged: (value) {
                      settings.setOverheatAlerts(value);
                      context.read<AlertsProvider>().setOverheatEnabled(value);
                    },
                  ),
                  SettingsTile.toggle(
                    icon: Icons.battery_alert_rounded,
                    accent: colors.warning,
                    title: 'Batería baja',
                    subtitle:
                        'Requiere que la prenda reporte su nivel por Bluetooth',
                    value: settings.batteryAlertsEnabled,
                    onChanged: settings.setBatteryAlerts,
                  ),
                ],
              ),

              const SizedBox(height: AppSizing.space24),
              const _DataSection(),

              const SizedBox(height: AppSizing.space24),
              const _AboutSection(),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Conexión: el estado del enlace con la chompa y las dos acciones que lo
/// gobiernan.
///
/// No hay lógica de radio aquí. La sección se limita a leer
/// [BluetoothProvider] y a llamar a los métodos que ya usa el Dashboard
/// (`autoConnect`, `disconnect`), de modo que Configuración no puede dejar el
/// enlace en un estado que el resto de la app no sepa interpretar.
///
/// Está en Configuración porque el guardia no debería tener que entender el
/// Bluetooth para trabajar: en Inicio hay un botón y ya. Esto es para cuando
/// algo va mal y alguien quiere ver qué está pasando.
class _ConnectionSection extends StatelessWidget {
  const _ConnectionSection();

  Future<void> _search(BuildContext context) async {
    final bluetooth = context.read<BluetoothProvider>();

    final connected = await bluetooth.autoConnect();
    if (!context.mounted) return;

    if (connected) {
      _showMessage(context, 'Chompa conectada');
      return;
    }
    showFailureSnackBar(context, bluetooth.failure, bluetooth.clearFailure);
  }

  /// Desconectar se confirma aunque se pueda deshacer en un toque: el enlace
  /// es lo que mantiene viva la telemetría, y cortarlo a media jornada abre
  /// un hueco en los datos del estudio que ya no se recupera.
  Future<void> _confirmDisconnect(BuildContext context) async {
    final bluetooth = context.read<BluetoothProvider>();

    final confirmed = await confirmAction(
      context,
      title: '¿Desconectar la chompa?',
      message:
          'La prenda dejará de reportar temperatura y el registro del turno '
          'se interrumpe hasta que se vuelva a enlazar.',
      confirmLabel: 'Desconectar',
    );
    if (!confirmed || !context.mounted) return;

    await bluetooth.disconnect();
    if (!context.mounted) return;
    _showMessage(context, 'Chompa desconectada');
  }

  @override
  Widget build(BuildContext context) {
    final bluetooth = context.watch<BluetoothProvider>();
    final colors = context.colors;

    final isConnected = bluetooth.isConnected;
    final isBusy = bluetooth.isBusy;

    return SettingsSection(
      title: 'Conexión',
      children: [
        SettingsTile.value(
          icon: switch ((isConnected, isBusy)) {
            (true, _) => Icons.bluetooth_connected_rounded,
            (false, true) => Icons.bluetooth_searching_rounded,
            (false, false) => Icons.bluetooth_disabled_rounded,
          },
          accent: switch ((isConnected, isBusy)) {
            (true, _) => colors.success,
            (false, true) => colors.info,
            (false, false) => colors.neutral,
          },
          title: 'Estado',
          // `status.label` y no `statusLabel`: este último añade "a
          // Chompa_Guardia", que es justo lo que muestra la fila de debajo.
          value: bluetooth.status.label,
        ),
        SettingsTile.value(
          icon: Icons.checkroom_rounded,
          accent: colors.brand,
          title: 'Dispositivo',
          subtitle: isConnected
              ? 'Enlazado ahora mismo'
              : 'Prenda que la app busca',
          value:
              bluetooth.connectedDevice?.name ?? BleConstants.targetDeviceName,
        ),
        SettingsTile.action(
          icon: Icons.bluetooth_searching_rounded,
          accent: colors.brandAlt,
          title: 'Buscar chompa',
          subtitle: switch ((isConnected, isBusy)) {
            (true, _) => 'Ya hay una chompa enlazada',
            (false, true) => bluetooth.status.label,
            (false, false) => 'Enlaza la prenda sin tener que elegirla',
          },
          onTap: isConnected || isBusy ? null : () => _search(context),
        ),
        // Sólo cuando hay algo que cortar: una fila permanentemente
        // deshabilitada sería ruido en la sección que más se consulta cuando
        // algo va mal.
        if (isConnected)
          SettingsTile.action(
            icon: Icons.link_off_rounded,
            accent: colors.danger,
            title: 'Desconectar',
            subtitle: 'Corta el enlace hasta la próxima búsqueda',
            isDestructive: true,
            onTap: () => _confirmDisconnect(context),
          ),
      ],
    );
  }
}

/// Datos: sacar lo registrado del teléfono y vaciar lo que ya no hace falta.
///
/// Son las dos operaciones de la investigadora, no del guardia, y por eso
/// viven aquí y no en Inicio. Borrar una sesión concreta no está en esta
/// sección a propósito: eso se hace en Historial, mirando cuál se borra.
class _DataSection extends StatelessWidget {
  const _DataSection();

  /// `exportReport` ya escribe los CSV y abre la hoja de compartición del
  /// sistema por dentro; aquí sólo se informa del resultado. Devuelve `null`
  /// tanto si no había sesiones como si falló, y en ambos casos el motivo
  /// queda en `research.error`.
  Future<void> _export(BuildContext context) async {
    final research = context.read<ResearchProvider>();

    final report = await research.exportReport();
    if (!context.mounted) return;

    final error = research.error;
    if (error != null) {
      research.clearError();
      _showMessage(context, error);
      return;
    }
    if (report == null) return;

    _showMessage(
      context,
      'Reporte generado: ${report.sessionCount} sesiones y '
      '${report.sampleCount} muestras.',
    );
  }

  Future<void> _confirmClear(BuildContext context) async {
    final history = context.read<SessionHistoryProvider>();

    final confirmed = await confirmAction(
      context,
      title: '¿Borrar el historial?',
      message:
          'Se eliminarán todas las muestras registradas. Esta acción no se '
          'puede deshacer.',
      confirmLabel: 'Borrar',
    );
    if (!confirmed || !context.mounted) return;

    await history.clear();
    if (!context.mounted) return;
    _showMessage(context, 'Historial borrado');
  }

  @override
  Widget build(BuildContext context) {
    final history = context.watch<SessionHistoryProvider>();
    final research = context.watch<ResearchProvider>();
    final colors = context.colors;

    final sampleCount = history.samples.length;
    final sessionCount = research.sessions.length;
    final hasSessions = sessionCount > 0;

    final sessionLabel = sessionCount == 1
        ? 'sesión registrada'
        : 'sesiones registradas';
    final sampleLabel = sampleCount == 1
        ? 'muestra guardada'
        : 'muestras guardadas';

    return SettingsSection(
      title: 'Datos',
      footnote:
          'Exportar escribe tres CSV —guardias, sesiones y muestras— y abre '
          'la hoja de compartición del teléfono para enviarlos.',
      children: [
        SettingsTile.action(
          icon: Icons.ios_share_rounded,
          accent: colors.info,
          title: 'Exportar datos',
          subtitle: hasSessions
              ? '$sessionCount $sessionLabel en el estudio de campo'
              : 'Todavía no hay sesiones del estudio de campo',
          onTap: !hasSessions || research.isBusy
              ? null
              : () => _export(context),
        ),
        // La destructiva, la última: se llega a ella después de haber leído
        // las demás, no de camino.
        SettingsTile.action(
          icon: Icons.delete_outline_rounded,
          accent: colors.danger,
          title: 'Limpiar historial',
          subtitle: history.isEmpty
              ? 'No hay muestras de temperatura guardadas'
              : '$sampleCount $sampleLabel en el teléfono',
          isDestructive: true,
          onTap: history.isEmpty ? null : () => _confirmClear(context),
        ),
      ],
    );
  }
}

void _showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Acerca de: identidad de la app arriba, créditos abajo, ficha aparte.
///
/// La tarjeta anterior repetía media portada académica. Los datos completos
/// (título del trabajo, dirección, norma) ya viven en la ficha del proyecto,
/// así que aquí se muestra sólo lo que identifica a **esta app** —nombre,
/// descriptor y versión real— más una línea de crédito por persona e
/// institución, y un enlace a la ficha para el resto.
class _AboutSection extends StatefulWidget {
  const _AboutSection();

  @override
  State<_AboutSection> createState() => _AboutSectionState();
}

class _AboutSectionState extends State<_AboutSection> {
  /// Se resuelve una vez en `initState` y no en `build`: un `Future` creado
  /// dentro de `build` se relanza en cada repintado del tema.
  late final Future<String> _version = AppVersion.label();

  @override
  Widget build(BuildContext context) {
    final identity = ProjectContent.identity;
    final colors = context.colors;

    return SettingsSection(
      title: 'Acerca de',
      header: _AppIdentityHeader(version: _version),
      children: [
        SettingsTile.value(
          icon: Icons.person_outline_rounded,
          accent: colors.brandAlt,
          title: identity.author,
          subtitle: 'Autora · ${identity.career}',
        ),
        SettingsTile.value(
          icon: Icons.school_outlined,
          accent: colors.info,
          title: identity.institution,
          subtitle: 'Trabajo de titulación · ${identity.year}',
        ),
        SettingsTile.navigation(
          icon: Icons.menu_book_rounded,
          accent: colors.textSecondary,
          title: 'Ver ficha del proyecto',
          subtitle: 'Título del trabajo, dirección y norma de evaluación',
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const ProjectCreditsScreen(),
            ),
          ),
        ),
        SettingsTile.action(
          icon: Icons.replay_rounded,
          accent: colors.neutral,
          title: 'Ver la introducción',
          subtitle: 'Se volverá a mostrar en el próximo arranque',
          onTap: () async {
            await context.read<SettingsProvider>().resetOnboarding();
            if (!context.mounted) return;
            ScaffoldMessenger.of(context)
              ..clearSnackBars()
              ..showSnackBar(
                const SnackBar(
                  content: Text(
                    'La introducción se mostrará al reiniciar la app.',
                  ),
                ),
              );
          },
        ),
      ],
    );
  }
}

/// Cabecera de identidad: ícono de la app, nombre, descriptor y versión.
///
/// La versión no se escribe a mano: llega de [AppVersion.label], que la lee
/// del paquete instalado. Mientras se resuelve el canal nativo la línea queda
/// sin número en vez de parpadear con uno provisional.
class _AppIdentityHeader extends StatelessWidget {
  const _AppIdentityHeader({required this.version});

  final Future<String> version;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Semantics(
      label: '${AppStrings.appName}. ${AppStrings.descriptor}',
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.all(AppSizing.space16),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppSizing.radiusCompact),
                  gradient: colors.brandGradient,
                  boxShadow: colors.glow(
                    colors.brand,
                    alpha: 0.35,
                    blurRadius: AppSizing.glowBlurSoft,
                  ),
                ),
                child: Icon(
                  Icons.checkroom_rounded,
                  color: colors.onBrand,
                  size: 28,
                ),
              ),
              const SizedBox(width: AppSizing.space16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppStrings.appName,
                      style: context.type.sectionTitle,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      AppStrings.descriptor,
                      style: context.type.bodySmall.copyWith(
                        color: colors.textMuted,
                      ),
                    ),
                    const SizedBox(height: AppSizing.space8),
                    FutureBuilder<String>(
                      future: version,
                      builder: (context, snapshot) => Text(
                        snapshot.hasData
                            ? 'Versión ${snapshot.data}'
                            : 'Versión…',
                        style: context.type.overline,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
