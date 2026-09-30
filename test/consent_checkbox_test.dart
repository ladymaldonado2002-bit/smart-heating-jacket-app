import 'package:chompa_app/core/theme/app_theme.dart';
import 'package:chompa_app/presentation/providers/research_provider.dart';
import 'package:chompa_app/presentation/providers/settings_provider.dart';
import 'package:chompa_app/presentation/screens/research/participant_form_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_chompa_repository.dart';
import 'support/fake_research_store.dart';

/// La casilla del consentimiento tiene que ser tocable *como casilla*.
///
/// Era el fallo que destapó el E2E: `GlassCard.onTap` resuelve su toque con un
/// `InkWell` superpuesto al contenido, así que el cuadradito quedaba tapado y
/// sólo acertaba de rebote, por el manejador de la tarjeta. Funcionaba por
/// accidente —el toque caía en el sitio correcto por estar dentro de la
/// tarjeta— y habría dejado de funcionar en cuanto alguien pusiera algo
/// encima.
///
/// Importa más de lo que parece: sin consentimiento marcado no hay turno, y un
/// guardia que toca la casilla y no ve que pasa nada concluye que la app está
/// colgada, no que tiene que tocar en otro sitio.
void main() {
  late FakeChompaRepository chompa;
  late FakeResearchStore store;
  late SharedPreferences preferences;
  late ResearchProvider research;

  setUp(() async {
    chompa = FakeChompaRepository();
    store = FakeResearchStore();
    SharedPreferences.setMockInitialValues({});
    preferences = await SharedPreferences.getInstance();
  });

  tearDown(() async {
    research.dispose();
    await chompa.dispose();
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  /// Monta el formulario en el caso más apretado: 320 dp de ancho y el texto al
  /// 130%, que es el tope del escalador de `main.dart`.
  Future<void> pumpForm(WidgetTester tester, {Size size = const Size(320, 640)}) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));

    research = ResearchProvider(
      chompa: chompa,
      store: store,
      sampleInterval: Duration.zero,
      flushBatch: 1,
    );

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
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
            child: const ParticipantFormScreen(),
          ),
        ),
      ),
    );

    await settle(tester);
  }

  /// Estado real del control, leído del widget montado.
  bool checkboxValue(WidgetTester tester) =>
      tester.widget<Checkbox>(find.byType(Checkbox)).value ?? false;

  /// Desplaza el formulario hasta que la casilla exista y esté a la vista.
  ///
  /// `ensureVisible` no sirve aquí: el `ListView` construye sus hijos de forma
  /// perezosa y a 320 dp el consentimiento ni siquiera llega a montarse hasta
  /// que se desplaza. Que haga falta esto es, de hecho, parte de lo que se
  /// audita: el guardia tiene que poder llegar a la casilla desplazando.
  Future<Finder> revealConsent(WidgetTester tester) async {
    final checkbox = find.byType(Checkbox);
    await tester.scrollUntilVisible(
      checkbox,
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await settle(tester);
    return checkbox;
  }

  testWidgets('tocar la casilla la marca, sin rebotar en la tarjeta', (
    tester,
  ) async {
    await pumpForm(tester);

    final checkbox = await revealConsent(tester);

    expect(checkboxValue(tester), isFalse);

    // Sin `warnIfMissed: false`: que el toque impacte en la casilla **es** lo
    // que esta prueba comprueba. Si vuelve a quedar tapada, aquí falla.
    await tester.tap(checkbox);
    await tester.pump(const Duration(milliseconds: 300));

    expect(checkboxValue(tester), isTrue);

    // Y desmarca: el guardia que se arrepiente no se queda encerrado.
    await tester.tap(checkbox);
    await tester.pump(const Duration(milliseconds: 300));

    expect(checkboxValue(tester), isFalse);
  });

  testWidgets('el texto de la tarjeta sigue siendo blanco táctil', (
    tester,
  ) async {
    await pumpForm(tester);

    await revealConsent(tester);
    final label = find.textContaining('El participante conoce el objetivo');

    await tester.tap(label);
    await tester.pump(const Duration(milliseconds: 300));

    expect(
      checkboxValue(tester),
      isTrue,
      reason: 'con guantes se acierta la tarjeta entera, no el cuadradito',
    );
  });

  testWidgets('la casilla es alcanzable con scroll a 320 dp', (tester) async {
    await pumpForm(tester);

    // Arranca sin montar siquiera: el consentimiento va al final del
    // formulario, detrás de la fecha y la hora, y el `ListView` no construye lo
    // que no se ve.
    expect(
      find.byType(Checkbox),
      findsNothing,
      reason: 'si ya estuviera a la vista, esta prueba no probaría el scroll',
    );

    final checkbox = await revealConsent(tester);
    expect(tester.takeException(), isNull);

    // Dentro de la ventana visible y con su blanco táctil completo.
    final rect = tester.getRect(checkbox);
    expect(rect.top, greaterThanOrEqualTo(0));
    expect(rect.bottom, lessThanOrEqualTo(640));
    expect(rect.height, greaterThanOrEqualTo(48));

    await tester.tap(checkbox);
    await tester.pump(const Duration(milliseconds: 300));
    expect(checkboxValue(tester), isTrue);

    // Y con la casilla marcada se llega al botón de iniciar sin desbordes.
    await tester.scrollUntilVisible(find.text('INICIAR TURNO'), 120);
    await settle(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('el control se anuncia como una sola casilla', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpForm(tester);

    final checkbox = await revealConsent(tester);

    // Un solo nodo: casilla + texto fundidos por `MergeSemantics`. Sin eso, el
    // lector de pantalla anunciaría una casilla y, aparte, un botón que hace lo
    // mismo.
    // Se ancla en el ancestro de **esta** casilla: hay otros `MergeSemantics`
    // en la pantalla, puestos por widgets de Material, y coger el último daría
    // un nodo cualquiera.
    final merged = find
        .ancestor(of: checkbox, matching: find.byType(MergeSemantics))
        .first;
    // `getSemanticsData()` y no `hasFlag` del nodo: la fusión ocurre al
    // componer los datos, así que el estado marcado —que lo aporta la casilla
    // hija— sólo aparece en el dato compuesto, que es también lo que recibe el
    // lector de pantalla.
    final data = tester.getSemantics(merged).getSemanticsData();

    expect(data.flagsCollection.hasCheckedState, isTrue);
    expect(data.flagsCollection.isChecked, isFalse);
    expect(data.hasAction(SemanticsAction.tap), isTrue);
    expect(data.label, startsWith('El participante conoce el objetivo'));

    await tester.tap(checkbox);
    await tester.pump(const Duration(milliseconds: 300));

    expect(
      tester.getSemantics(merged).getSemanticsData().flagsCollection.isChecked,
      isTrue,
      reason: 'el estado marcado tiene que llegar al lector de pantalla',
    );

    semantics.dispose();
  });
}
