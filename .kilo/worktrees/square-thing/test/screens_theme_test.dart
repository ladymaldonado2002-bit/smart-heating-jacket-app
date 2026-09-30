import 'package:chompa_app/core/theme/app_theme.dart';
import 'package:chompa_app/core/theme/theme_provider.dart';
import 'package:chompa_app/domain/repositories/chompa_repository.dart';
import 'package:chompa_app/presentation/app/root_shell.dart';
import 'package:chompa_app/presentation/providers/alerts_provider.dart';
import 'package:chompa_app/presentation/providers/bluetooth_provider.dart';
import 'package:chompa_app/presentation/providers/heater_provider.dart';
import 'package:chompa_app/presentation/providers/research_provider.dart';
import 'package:chompa_app/presentation/providers/session_history_provider.dart';
import 'package:chompa_app/presentation/providers/settings_provider.dart';
import 'package:chompa_app/presentation/screens/control/control_screen.dart';
import 'package:chompa_app/presentation/screens/dashboard/dashboard_screen.dart';
import 'package:chompa_app/presentation/screens/history/history_screen.dart';
import 'package:chompa_app/presentation/screens/onboarding/onboarding_screen.dart';
import 'package:chompa_app/presentation/screens/project/about_project_screen.dart';
import 'package:chompa_app/presentation/screens/project/how_it_works_screen.dart';
import 'package:chompa_app/presentation/screens/project/project_credits_screen.dart';
import 'package:chompa_app/presentation/screens/project/project_screen.dart';
import 'package:chompa_app/presentation/screens/project/safety_screen.dart';
import 'package:chompa_app/presentation/screens/project/tech_specs_screen.dart';
import 'package:chompa_app/presentation/screens/research/guard_picker_screen.dart';
import 'package:chompa_app/presentation/screens/research/participant_form_screen.dart';
import 'package:chompa_app/presentation/screens/research/report_dashboard_screen.dart';
import 'package:chompa_app/presentation/screens/research/session_saved_screen.dart';
import 'package:chompa_app/presentation/screens/research/study_admin_screen.dart';
import 'package:chompa_app/presentation/screens/research/survey_screen.dart';
import 'package:chompa_app/presentation/screens/settings/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_chompa_repository.dart';
import 'support/fake_research_store.dart';

/// Prueba de humo de todas las pantallas en los dos temas.
///
/// Es la red de seguridad del refactor de theming: si alguien reintroduce un
/// color escrito a mano que sólo existía en el modo oscuro, o deja un
/// `context.colors` en un lugar sin tema, esta prueba lo detecta en las 10
/// pantallas a la vez en lugar de esperar a una revisión visual.
void main() {
  late FakeChompaRepository repository;
  late SharedPreferences preferences;

  setUp(() async {
    repository = FakeChompaRepository();
    SharedPreferences.setMockInitialValues({});
    preferences = await SharedPreferences.getInstance();
  });

  tearDown(() async => repository.dispose());

  Future<void> pumpScreen(
    WidgetTester tester,
    Widget screen,
    ThemeMode mode,
  ) async {
    await tester.binding.setSurfaceSize(const Size(400, 900));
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
            create: (_) => ResearchProvider(
              chompa: repository,
              store: FakeResearchStore(),
            ),
          ),
        ],
        child: MaterialApp(
          themeMode: mode,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          home: screen,
        ),
      ),
    );

    // Avance acotado: hay animaciones en bucle infinito por diseño, así que
    // `pumpAndSettle` nunca convergería.
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  final screens = <String, Widget Function()>{
    'Inicio': () => const DashboardScreen(),
    'Control': () => const ControlScreen(),
    'Historial': () => const HistoryScreen(),
    'Proyecto': () => const ProjectScreen(),
    'Acerca del proyecto': () => const AboutProjectScreen(),
    '¿Cómo funciona?': () => const HowItWorksScreen(),
    'Especificaciones': () => const TechSpecsScreen(),
    'Seguridad': () => const SafetyScreen(),
    'Ficha del proyecto': () => const ProjectCreditsScreen(),
    'Configuración': () => const SettingsScreen(),
    'Onboarding': () => const OnboardingScreen(),
    'Shell con navegación': () => const RootShell(),
    'Selección de guardia': () => const GuardPickerScreen(),
    'Registro de turno': () => const ParticipantFormScreen(),
    'Encuesta': () => const SurveyScreen(),
    'Turno registrado': () => const SessionSavedScreen(),
    'Panel del estudio': () => const StudyAdminScreen(),
    'Resultados del estudio': () => const ReportDashboardScreen(),
  };

  for (final mode in [ThemeMode.dark, ThemeMode.light]) {
    final modeName = mode == ThemeMode.dark ? 'oscuro' : 'claro';

    group('modo $modeName', () {
      screens.forEach((name, build) {
        testWidgets('$name renderiza sin errores', (tester) async {
          await pumpScreen(tester, build(), mode);
          expect(tester.takeException(), isNull);
        });
      });

      testWidgets('el fondo del Scaffold usa el token del tema', (
        tester,
      ) async {
        await pumpScreen(tester, const ProjectScreen(), mode);

        final expected = mode == ThemeMode.dark
            ? AppColors.dark.background
            : AppColors.light.background;
        final element = tester.element(find.byType(ProjectScreen));

        expect(Theme.of(element).scaffoldBackgroundColor, expected);
        expect(Theme.of(element).extension<AppColors>()!.background, expected);
      });
    });
  }

  testWidgets('el Dashboard cambia de tema sin perder estado', (tester) async {
    late ThemeProvider theme;

    await tester.binding.setSurfaceSize(const Size(400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) {
              theme = ThemeProvider(preferences: preferences);
              return theme;
            },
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
          ChangeNotifierProvider(create: (_) => AlertsProvider()),
          ChangeNotifierProvider(
            create: (_) => ResearchProvider(
              chompa: repository,
              store: FakeResearchStore(),
            ),
          ),
        ],
        child: Consumer<ThemeProvider>(
          builder: (context, provider, _) => MaterialApp(
            themeMode: provider.mode,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            home: const DashboardScreen(),
          ),
        ),
      ),
    );
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }

    // Se conecta la chompa antes de cambiar de tema.
    await tester.tap(find.text('BUSCAR CHOMPA'));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('Conectado a Chompa_Guardia'), findsOneWidget);

    await theme.setThemeMode(ThemeMode.light);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }

    // El cambio de tema no debe tirar la conexión BLE.
    expect(find.text('Conectado a Chompa_Guardia'), findsOneWidget);
    expect(tester.takeException(), isNull);

    final element = tester.element(find.byType(DashboardScreen));
    expect(
      Theme.of(element).extension<AppColors>()!.background,
      AppColors.light.background,
    );
  });
}
