import 'dart:convert';

import 'package:chompa_app/core/constants/ble_constants.dart';
import 'package:chompa_app/core/theme/app_theme.dart';
import 'package:chompa_app/core/theme/theme_provider.dart';
import 'package:chompa_app/domain/repositories/chompa_repository.dart';
import 'package:chompa_app/presentation/providers/alerts_provider.dart';
import 'package:chompa_app/presentation/providers/bluetooth_provider.dart';
import 'package:chompa_app/presentation/providers/heater_provider.dart';
import 'package:chompa_app/presentation/providers/research_provider.dart';
import 'package:chompa_app/presentation/providers/session_history_provider.dart';
import 'package:chompa_app/presentation/providers/settings_provider.dart';
import 'package:chompa_app/presentation/screens/project/project_credits_screen.dart';
import 'package:chompa_app/presentation/screens/settings/settings_screen.dart';
import 'package:chompa_app/presentation/widgets/settings/settings_section.dart';
import 'package:chompa_app/presentation/widgets/settings/settings_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_chompa_repository.dart';
import 'support/fake_research_store.dart';

/// Pruebas del sistema de ajustes de Configuración.
///
/// Cubren las tres promesas del rediseño: que **todas** las opciones usan la
/// misma fila ([SettingsTile]), que lo que se marca sobrevive al cierre de la
/// app, y que lo irreversible pasa por un diálogo. Lo segundo se comprueba
/// levantando un [SettingsProvider] nuevo sobre las mismas preferencias, que
/// es lo que hace el arranque en frío.
void main() {
  late FakeChompaRepository repository;
  late FakeResearchStore store;
  late SharedPreferences preferences;

  /// Semilla del historial: el provider lee esta clave al restaurar, así que
  /// escribirla equivale a abrir la app con muestras ya registradas.
  Map<String, Object> historyWith(int samples) => {
    'session_samples': jsonEncode([
      for (var i = 0; i < samples; i++)
        {'t': DateTime(2025, 6, 1, 20, i).millisecondsSinceEpoch,
         'c': 30.0 + i, 'l': true},
    ]),
  };

  Future<void> boot([Map<String, Object> seed = const {}]) async {
    SharedPreferences.setMockInitialValues(seed);
    preferences = await SharedPreferences.getInstance();
  }

  setUp(() async {
    repository = FakeChompaRepository();
    store = FakeResearchStore();
    await boot();
    PackageInfo.setMockInitialValues(
      appName: 'ThermoJacket',
      packageName: 'com.example.chompa_app',
      version: '1.2.3',
      buildNumber: '7',
      buildSignature: '',
    );
  });

  tearDown(() async => repository.dispose());

  Future<void> pumpSettings(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 2200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<ChompaRepository>.value(value: repository),
          ChangeNotifierProvider(
            create: (_) => ThemeProvider(preferences: preferences),
          ),
          ChangeNotifierProvider(
            create: (_) => SettingsProvider(preferences: preferences),
          ),
          ChangeNotifierProvider(
            create: (_) => BluetoothProvider(repository: repository),
          ),
          ChangeNotifierProvider(
            create: (_) => HeaterProvider(repository: repository),
          ),
          ChangeNotifierProvider(
            create: (_) => SessionHistoryProvider(
              repository: repository,
              preferences: preferences,
            ),
          ),
          ChangeNotifierProvider(create: (_) => AlertsProvider()),
          ChangeNotifierProvider(
            create: (_) => ResearchProvider(chompa: repository, store: store),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: ThemeMode.dark,
          home: const SettingsScreen(),
        ),
      ),
    );
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  group('sistema de filas', () {
    testWidgets('cada opción es una fila del mismo sistema', (tester) async {
      await pumpSettings(tester);

      // Apariencia, Unidades, Conexión, Alertas, Datos y Acerca de.
      expect(find.byType(SettingsSection), findsNWidgets(6));
      // Tema, Temperatura, tres de Conexión (sin "Desconectar", que sólo
      // aparece enlazado), dos alertas, dos de Datos y cuatro de Acerca de.
      expect(find.byType(SettingsTile), findsNWidgets(13));
    });
  });

  group('preferencias persistidas', () {
    testWidgets('la alerta de sobrecalentamiento persiste en disco', (
      tester,
    ) async {
      await pumpSettings(tester);

      // La fila entera es el objetivo, no el interruptor: se toca el título.
      await tester.tap(find.text('Sobrecalentamiento'));
      await tester.pump();

      expect(preferences.getBool('alerts_overheat'), isFalse);
      // Arranque en frío: un provider nuevo sobre las mismas preferencias.
      expect(
        SettingsProvider(preferences: preferences).overheatAlertsEnabled,
        isFalse,
      );
    });

    testWidgets('la unidad elegida persiste en disco', (tester) async {
      await pumpSettings(tester);

      await tester.tap(find.text('Fahrenheit (ºF)'));
      await tester.pump();

      expect(
        SettingsProvider(preferences: preferences).unit,
        TemperatureUnit.fahrenheit,
      );
    });

    testWidgets('el tema elegido persiste en disco', (tester) async {
      await pumpSettings(tester);

      await tester.tap(find.text('Claro'));
      await tester.pump();

      expect(ThemeProvider(preferences: preferences).mode, ThemeMode.light);
    });
  });

  group('Conexión', () {
    testWidgets('sin enlace muestra el dispositivo objetivo y no ofrece '
        'desconectar', (tester) async {
      await pumpSettings(tester);

      expect(find.text('Desconectado'), findsOneWidget);
      expect(find.text(BleConstants.targetDeviceName), findsOneWidget);
      expect(find.text('Desconectar'), findsNothing);
    });

    testWidgets('buscar chompa enlaza con la acción existente', (
      tester,
    ) async {
      await pumpSettings(tester);

      await tester.tap(find.text('Buscar chompa'));
      await tester.pumpAndSettle();

      expect(find.text('Conectado'), findsOneWidget);
      expect(find.text('Chompa conectada'), findsOneWidget);
      // Con enlace abierto aparece la fila destructiva y se retira la búsqueda.
      expect(find.text('Desconectar'), findsOneWidget);
    });

    testWidgets('desconectar pide confirmación y respeta el cancelar', (
      tester,
    ) async {
      await pumpSettings(tester);
      await tester.tap(find.text('Buscar chompa'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Desconectar'));
      await tester.pumpAndSettle();
      expect(find.text('¿Desconectar la chompa?'), findsOneWidget);

      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(find.text('Conectado'), findsOneWidget);

      await tester.tap(find.text('Desconectar'));
      await tester.pumpAndSettle();
      // El botón del diálogo comparte etiqueta con la fila: el del diálogo es
      // el último en el árbol.
      await tester.tap(find.text('Desconectar').last);
      await tester.pumpAndSettle();

      expect(find.text('Desconectado'), findsOneWidget);
      expect(find.text(BleConstants.targetDeviceName), findsOneWidget);
    });
  });

  group('Datos', () {
    testWidgets('sin historial ni sesiones las dos acciones están '
        'deshabilitadas', (tester) async {
      await pumpSettings(tester);

      expect(
        find.text('No hay muestras de temperatura guardadas'),
        findsOneWidget,
      );
      expect(
        find.text('Todavía no hay sesiones del estudio de campo'),
        findsOneWidget,
      );

      // Deshabilitada: tocarla no abre nada.
      await tester.tap(find.text('Limpiar historial'));
      await tester.pumpAndSettle();
      expect(find.text('¿Borrar el historial?'), findsNothing);
    });

    testWidgets('limpiar historial confirma y vacía las muestras', (
      tester,
    ) async {
      await boot(historyWith(3));
      await pumpSettings(tester);

      expect(find.text('3 muestras guardadas en el teléfono'), findsOneWidget);

      await tester.tap(find.text('Limpiar historial'));
      await tester.pumpAndSettle();
      expect(find.text('¿Borrar el historial?'), findsOneWidget);

      await tester.tap(find.text('Borrar'));
      await tester.pumpAndSettle();

      expect(find.text('Historial borrado'), findsOneWidget);
      expect(
        find.text('No hay muestras de temperatura guardadas'),
        findsOneWidget,
      );
      // Y en disco, no sólo en memoria.
      expect(preferences.getString('session_samples'), isNull);
    });

    testWidgets('cancelar deja el historial intacto', (tester) async {
      await boot(historyWith(2));
      await pumpSettings(tester);

      await tester.tap(find.text('Limpiar historial'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();

      expect(find.text('2 muestras guardadas en el teléfono'), findsOneWidget);
      expect(preferences.getString('session_samples'), isNotNull);
    });
  });

  group('Acerca de', () {
    testWidgets('muestra la versión real del paquete', (tester) async {
      await pumpSettings(tester);
      // El plugin resuelve de forma asíncrona; un frame más y ya está.
      await tester.pump();

      expect(find.text('Versión 1.2.3 (7)'), findsOneWidget);
    });

    testWidgets('enlaza a la ficha en vez de repetirla', (tester) async {
      await pumpSettings(tester);

      // El título del trabajo vive sólo en la ficha, no duplicado aquí.
      expect(find.textContaining('Desarrollo de un prototipo'), findsNothing);

      await tester.tap(find.text('Ver ficha del proyecto'));
      await tester.pumpAndSettle();

      expect(find.byType(ProjectCreditsScreen), findsOneWidget);
    });
  });
}
