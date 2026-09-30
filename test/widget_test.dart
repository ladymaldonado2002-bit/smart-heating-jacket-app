import 'package:chompa_app/core/theme/app_theme.dart';
import 'package:chompa_app/presentation/providers/alerts_provider.dart';
import 'package:chompa_app/presentation/providers/bluetooth_provider.dart';
import 'package:chompa_app/presentation/providers/heater_provider.dart';
import 'package:chompa_app/presentation/providers/research_provider.dart';
import 'package:chompa_app/presentation/providers/settings_provider.dart';
import 'package:chompa_app/presentation/screens/dashboard/dashboard_screen.dart';
import 'package:chompa_app/presentation/widgets/thermal/heater_power_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_chompa_repository.dart';
import 'support/fake_research_store.dart';

void main() {
  late FakeChompaRepository repository;
  late SharedPreferences preferences;

  setUp(() async {
    repository = FakeChompaRepository();
    SharedPreferences.setMockInitialValues({});
    preferences = await SharedPreferences.getInstance();
  });

  tearDown(() async => repository.dispose());

  /// Avanza un número acotado de frames.
  ///
  /// No se puede usar `pumpAndSettle`: el halo del medidor y el latido del
  /// interruptor son animaciones en bucle infinito por diseño, así que nunca
  /// convergen. Un avance fijo basta para resolver los futuros de entrada de
  /// flutter_animate y las transiciones finitas.
  Future<void> advance(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  /// El viewport por defecto de los tests (800x600) deja el interruptor gigante
  /// fuera de pantalla, así que se usa el tamaño de un teléfono real.
  Future<void> pumpDashboard(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) => SettingsProvider(preferences: preferences),
          ),
          ChangeNotifierProvider(
            create: (_) => BluetoothProvider(repository: repository),
          ),
          ChangeNotifierProvider(
            create: (_) => HeaterProvider(repository: repository),
          ),
          ChangeNotifierProvider(create: (_) => AlertsProvider()),
          // El Dashboard muestra la tarjeta del turno de prueba, que sin turno
          // abierto no ocupa espacio pero sí necesita su provider.
          ChangeNotifierProvider(
            create: (_) => ResearchProvider(
              chompa: repository,
              store: FakeResearchStore(),
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const DashboardScreen(),
        ),
      ),
    );
    await advance(tester);
  }

  HeaterPowerButton powerButton(WidgetTester tester) =>
      tester.widget<HeaterPowerButton>(find.byType(HeaterPowerButton));

  testWidgets('arranca desconectada y con el interruptor bloqueado', (
    tester,
  ) async {
    await pumpDashboard(tester);

    expect(find.text('Desconectado'), findsOneWidget);
    expect(find.text('BUSCAR CHOMPA'), findsOneWidget);
    expect(find.text('SIN CONEXIÓN'), findsOneWidget);
    expect(powerButton(tester).isEnabled, isFalse);
  });

  testWidgets('buscar conecta con la única chompa encontrada', (tester) async {
    await pumpDashboard(tester);

    await tester.tap(find.text('BUSCAR CHOMPA'));
    await advance(tester);

    expect(find.text('Conectado a Chompa_Guardia'), findsOneWidget);
    expect(find.text('DESCONECTAR'), findsOneWidget);
    expect(powerButton(tester).isEnabled, isTrue);
  });

  testWidgets('el interruptor envía encendido y apagado', (tester) async {
    await pumpDashboard(tester);

    await tester.tap(find.text('BUSCAR CHOMPA'));
    await advance(tester);

    await tester.tap(find.byType(HeaterPowerButton));
    await advance(tester);
    expect(repository.sentCommands, [true]);
    expect(find.text('ENCENDIDA'), findsOneWidget);

    await tester.tap(find.byType(HeaterPowerButton));
    await advance(tester);
    expect(repository.sentCommands, [true, false]);
    expect(find.text('APAGADA'), findsOneWidget);
  });

  testWidgets('avisa de sobretemperatura por encima del umbral', (
    tester,
  ) async {
    await pumpDashboard(tester);

    repository.emitTemperature(47.0);
    // El banner se dispara desde un post-frame callback, así que hace falta más
    // de un frame antes de comprobarlo.
    await advance(tester);

    expect(find.text('47'), findsOneWidget);
    expect(find.text('Temperatura alta'), findsOneWidget);
    expect(find.textContaining('superó los 40 ºC'), findsOneWidget);
  });
}
