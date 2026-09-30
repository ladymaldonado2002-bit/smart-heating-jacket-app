import 'package:chompa_app/core/theme/app_theme.dart';
import 'package:chompa_app/core/theme/theme_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Widget mínimo que lee los tokens del tema activo.
class _TokenProbe extends StatelessWidget {
  const _TokenProbe();

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: context.colors.background,
    child: Text('sonda', style: context.type.cardTitle),
  );
}

void main() {
  late SharedPreferences preferences;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    preferences = await SharedPreferences.getInstance();
  });

  Widget harness(ThemeProvider provider) => ChangeNotifierProvider.value(
    value: provider,
    child: Consumer<ThemeProvider>(
      builder: (context, theme, _) => MaterialApp(
        themeMode: theme.mode,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        home: const Scaffold(body: _TokenProbe()),
      ),
    ),
  );

  AppColors probedColors(WidgetTester tester) {
    final element = tester.element(find.byType(_TokenProbe));
    return Theme.of(element).extension<AppColors>()!;
  }

  group('ThemeProvider', () {
    test('arranca en oscuro cuando no hay preferencia guardada', () {
      // El caso de uso principal es un turno nocturno: el arranque en frío no
      // debe deslumbrar aunque el sistema esté en claro.
      expect(ThemeProvider(preferences: preferences).mode, ThemeMode.dark);
    });

    test('persiste la elección y la recupera en la siguiente sesión', () async {
      await ThemeProvider(
        preferences: preferences,
      ).setThemeMode(ThemeMode.light);

      // Una instancia nueva simula reabrir la app.
      expect(ThemeProvider(preferences: preferences).mode, ThemeMode.light);
    });

    test('toggle alterna claro y oscuro', () async {
      final provider = ThemeProvider(preferences: preferences);

      await provider.toggle();
      expect(provider.mode, ThemeMode.light);

      await provider.toggle();
      expect(provider.mode, ThemeMode.dark);
    });

    test('desde sistema, toggle alterna contra lo que se ve en pantalla', () async {
      final provider = ThemeProvider(preferences: preferences);
      await provider.setThemeMode(ThemeMode.system);

      // Teléfono en claro: alternar debe llevar a oscuro, no dejarlo igual.
      await provider.toggle(current: Brightness.light);
      expect(provider.mode, ThemeMode.dark);

      await provider.setThemeMode(ThemeMode.system);
      await provider.toggle(current: Brightness.dark);
      expect(provider.mode, ThemeMode.light);
    });

    test('sin brillo actual, toggle asume oscuro (el modo por defecto)', () async {
      final provider = ThemeProvider(preferences: preferences);
      await provider.setThemeMode(ThemeMode.system);

      await provider.toggle();
      expect(provider.mode, ThemeMode.light);
    });

    test('setThemeMode a un valor repetido no notifica', () async {
      final provider = ThemeProvider(preferences: preferences);
      var notifications = 0;
      provider.addListener(() => notifications++);

      await provider.setThemeMode(ThemeMode.dark);
      expect(notifications, 0);

      await provider.setThemeMode(ThemeMode.light);
      expect(notifications, 1);
    });
  });

  group('conmutación en vivo', () {
    testWidgets('cambiar el modo repinta los tokens de toda la app', (
      tester,
    ) async {
      final provider = ThemeProvider(preferences: preferences);
      await tester.pumpWidget(harness(provider));

      expect(probedColors(tester).background, AppColors.dark.background);

      await provider.setThemeMode(ThemeMode.light);
      await tester.pumpAndSettle();

      expect(probedColors(tester).background, AppColors.light.background);
      expect(probedColors(tester).textPrimary, AppColors.light.textPrimary);
      // La rampa térmica también acompaña al tema.
      expect(probedColors(tester).thermal, ThermalPalette.light);
    });

    testWidgets('el texto hereda el color del tema, no uno fijo', (
      tester,
    ) async {
      final provider = ThemeProvider(preferences: preferences);
      await tester.pumpWidget(harness(provider));

      TextStyle probeStyle() =>
          tester.widget<Text>(find.text('sonda')).style!;

      expect(probeStyle().color, AppColors.dark.textPrimary);

      await provider.setThemeMode(ThemeMode.light);
      await tester.pumpAndSettle();

      expect(probeStyle().color, AppColors.light.textPrimary);
    });
  });

  group('AppTheme', () {
    test('ambos temas exponen la extensión de tokens', () {
      expect(AppTheme.dark.extension<AppColors>(), AppColors.dark);
      expect(AppTheme.light.extension<AppColors>(), AppColors.light);
    });

    test('el brillo del ThemeData coincide con el de su paleta', () {
      expect(AppTheme.dark.brightness, Brightness.dark);
      expect(AppTheme.light.brightness, Brightness.light);
      expect(AppTheme.dark.scaffoldBackgroundColor, AppColors.dark.background);
      expect(
        AppTheme.light.scaffoldBackgroundColor,
        AppColors.light.background,
      );
    });

    test('los íconos de la barra de estado se invierten según el tema', () {
      // En claro el sistema debe pintar sus íconos oscuros, o la hora y la
      // batería desaparecen contra el fondo.
      expect(
        AppTheme.overlayStyleFor(Brightness.light).statusBarIconBrightness,
        Brightness.dark,
      );
      expect(
        AppTheme.overlayStyleFor(Brightness.dark).statusBarIconBrightness,
        Brightness.light,
      );
    });
  });
}
