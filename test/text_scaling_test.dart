import 'package:chompa_app/core/theme/app_theme.dart';
import 'package:chompa_app/main.dart';
import 'package:chompa_app/presentation/providers/research_provider.dart';
import 'package:chompa_app/presentation/providers/settings_provider.dart';
import 'package:chompa_app/presentation/screens/research/participant_form_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_chompa_repository.dart';
import 'support/fake_research_store.dart';

/// Escalador como el del sistema operativo.
///
/// La clave de esta prueba es **no** usar `TextScaler.linear`: su `clamp` está
/// especializado y devuelve otro escalador lineal, así que no reproduce el fallo.
/// El escalador del sistema no sobrescribe `clamp`, de modo que usa la
/// implementación base — la que compone acotados y la que puede degenerar. Esta
/// clase se comporta igual por el mismo motivo: sólo implementa `scale`.
class _SystemLikeTextScaler extends TextScaler {
  const _SystemLikeTextScaler(this.factor);

  final double factor;

  @override
  double scale(double fontSize) => fontSize * factor;

  @override
  double get textScaleFactor => factor;
}

/// Regresión del acotado de escalado de fuente.
///
/// La app acota el `textScaler` en el `builder` del `MaterialApp`. Hacerlo con
/// `textScaler.clamp(minScaleFactor: 1.0, maxScaleFactor: 1.3)` hacía estallar el
/// selector de fecha en cuanto el sistema estaba al 100%:
///
/// ```
/// _AssertionError ('…/text_scaler.dart': Failed assertion:
///                  'maxScale > minScale': is not true.)
/// ```
///
/// Varios widgets de Material vuelven a acotar por su cuenta con un tope de 1.0
/// —la cabecera del selector de fecha lo hace cuando el sistema está al 100%— y
/// `TextScaler.clamp` no admite que ese tope iguale al suelo heredado.
///
/// Quitar el suelo cambiaba un fallo por otro: por debajo del 100% el selector de
/// hora calcula `minHeight 216 > maxHeight 214.2`. La solución que cubre los dos
/// casos es entregar un escalador **lineal** ya acotado, que conserva el suelo
/// sin arrastrarlo a los acotados de los descendientes.
void main() {
  late FakeChompaRepository chompa;
  late SharedPreferences preferences;

  /// Nulo en las pruebas puras: `setUp`/`tearDown` son comunes a todo el
  /// fichero, pero sólo las pruebas de widget montan un provider.
  ResearchProvider? research;

  setUp(() async {
    chompa = FakeChompaRepository();
    SharedPreferences.setMockInitialValues({});
    preferences = await SharedPreferences.getInstance();
  });

  tearDown(() async {
    research?.dispose();
    research = null;
    await chompa.dispose();
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  /// Monta el formulario de registro con el mismo acotado que `main.dart`.
  Future<void> pumpForm(WidgetTester tester, double systemScale) async {
    await tester.binding.setSurfaceSize(const Size(400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    research = ResearchProvider(chompa: chompa, store: FakeResearchStore());

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: research),
          ChangeNotifierProvider(
            create: (_) => SettingsProvider(preferences: preferences),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.dark,
          locale: const Locale('es'),
          supportedLocales: const [Locale('es')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              // El mismo acotado de producción sobre un escalador del sistema.
              textScaler: clampedTextScaler(
                _SystemLikeTextScaler(systemScale),
              ),
            ),
            child: child!,
          ),
          home: const ParticipantFormScreen(),
        ),
      ),
    );

    await settle(tester);
  }

  // 0.85 y 2.0 son los extremos que ofrece Android; 1.0 es el caso que fallaba.
  for (final scale in [1.0, 0.85, 1.15, 2.0]) {
    group('escala del sistema ${scale}x', () {
      testWidgets('el selector de fecha se abre y se cierra', (tester) async {
        await pumpForm(tester, scale);

        await tester.tap(find.text('FECHA DE LA PRUEBA'), warnIfMissed: false);
        await settle(tester);

        expect(tester.takeException(), isNull);
        expect(find.text('Fecha de la prueba'), findsOneWidget);

        await tester.tap(find.text('Cancelar'));
        await settle(tester);
        expect(tester.takeException(), isNull);
      });

      testWidgets('el selector de hora se abre y se cierra', (tester) async {
        await pumpForm(tester, scale);

        await tester.tap(
          find.text('HORA DE INICIO DEL TURNO'),
          warnIfMissed: false,
        );
        await settle(tester);

        expect(tester.takeException(), isNull);
        expect(find.text('Hora de inicio del turno'), findsOneWidget);

        await tester.tap(find.text('Cancelar'));
        await settle(tester);
        expect(tester.takeException(), isNull);
      });
    });
  }

  group('clampedTextScaler', () {
    test('acota el factor del sistema al rango de la app', () {
      double factorOf(double systemScale) =>
          clampedTextScaler(_SystemLikeTextScaler(systemScale)).scale(14) / 14;

      expect(factorOf(0.85), minTextScale);
      expect(factorOf(1.0), 1.0);
      expect(factorOf(1.15), closeTo(1.15, 0.0001));
      expect(factorOf(2.0), maxTextScale);
    });

    test('no degenera al recomponerse con los topes de Material', () {
      // Estos son los topes con que los widgets del framework vuelven a acotar.
      // El de 1.0 (etiqueta de la barra de navegación, cabecera del selector de
      // fecha) es el que rompía el acotado anterior.
      for (final systemScale in [0.85, 1.0, 1.15, 2.0]) {
        final scaler = clampedTextScaler(_SystemLikeTextScaler(systemScale));

        for (final materialMax in [1.0, 1.1, 1.3, 1.34, 1.5, 2.0, 3.0]) {
          expect(
            () => scaler.clamp(maxScaleFactor: materialMax),
            returnsNormally,
            reason: 'sistema ${systemScale}x reacotado a $materialMax',
          );
        }
      }
    });

    test('el acotado con suelo compuesto sí degenera', () {
      // Documenta por qué no se puede volver al `clamp` con suelo: es el fallo
      // exacto que reportaba el selector de fecha.
      final withFloor = const _SystemLikeTextScaler(1.0).clamp(
        minScaleFactor: minTextScale,
        maxScaleFactor: maxTextScale,
      );

      expect(
        () => withFloor.clamp(maxScaleFactor: 1.0),
        throwsA(isA<AssertionError>()),
      );
    });
  });
}
