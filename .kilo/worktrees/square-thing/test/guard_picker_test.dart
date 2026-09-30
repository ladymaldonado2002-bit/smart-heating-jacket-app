import 'package:chompa_app/core/theme/app_theme.dart';
import 'package:chompa_app/domain/entities/research/guard_profile.dart';
import 'package:chompa_app/presentation/providers/research_provider.dart';
import 'package:chompa_app/presentation/providers/settings_provider.dart';
import 'package:chompa_app/presentation/screens/research/guard_picker_screen.dart';
import 'package:chompa_app/presentation/screens/research/participant_form_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_chompa_repository.dart';
import 'support/fake_research_store.dart';

/// Pantalla de selección de guardia.
///
/// Lo que se comprueba aquí es lo que distingue elegir de escribir: que la lista
/// enseñe a quién le falta el turno, que el buscador encuentre "Pérez" aunque se
/// teclee "perez", y que al elegir a alguien el formulario ya no vuelva a pedir
/// su nombre —que es justo por donde se colaría una segunda ficha del mismo
/// participante.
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

  GuardProfile guard(String code, String name, {int day = 1}) => GuardProfile(
    id: 'g_$code',
    code: code,
    fullName: name,
    shift: GuardShift.noche,
    enrolledAt: DateTime(2026, 9, day),
  );

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> pumpPicker(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 900));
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
          home: const GuardPickerScreen(),
        ),
      ),
    );

    await settle(tester);
  }

  testWidgets('sin guardias ofrece registrar al primero', (tester) async {
    await pumpPicker(tester);

    expect(find.text('Todavía no hay guardias'), findsOneWidget);
    expect(find.text('REGISTRAR GUARDIA'), findsOneWidget);
    // El buscador no aparece cuando no hay nada que buscar.
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('lista a los guardias activos con su código y su turno', (
    tester,
  ) async {
    store.guards.addAll([
      guard('G1', 'Juan Pérez'),
      guard('G2', 'Ana Luna', day: 2),
      guard('G3', 'Archivado', day: 3).copyWith(isArchived: true),
    ]);

    await pumpPicker(tester);

    expect(find.text('Juan Pérez'), findsOneWidget);
    expect(find.text('G1 · turno noche'), findsOneWidget);
    expect(find.text('Ana Luna'), findsOneWidget);
    // Archivado: sigue en la base, fuera de la lista de selección.
    expect(find.text('Archivado'), findsNothing);
    // Ninguno ha hecho turno todavía.
    expect(find.text('Pendiente'), findsNWidgets(2));
  });

  testWidgets('el buscador aparece a partir del umbral y filtra sin acentos', (
    tester,
  ) async {
    for (var i = 1; i <= GuardPickerScreen.searchThreshold; i++) {
      store.guards.add(guard('G$i', i == 3 ? 'Juan Pérez' : 'Guardia $i', day: i));
    }

    await pumpPicker(tester);
    expect(find.byType(TextField), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'perez');
    await settle(tester);

    expect(find.text('Juan Pérez'), findsOneWidget);
    expect(find.text('Guardia 1'), findsNothing);

    // Buscar por código funciona igual.
    await tester.enterText(find.byType(TextField), 'g5');
    await settle(tester);
    expect(find.text('Guardia 5'), findsOneWidget);
    expect(find.text('Juan Pérez'), findsNothing);
  });

  testWidgets('una búsqueda sin resultados lo dice en lugar de quedarse vacía', (
    tester,
  ) async {
    for (var i = 1; i <= GuardPickerScreen.searchThreshold; i++) {
      store.guards.add(guard('G$i', 'Guardia $i', day: i));
    }

    await pumpPicker(tester);
    await tester.enterText(find.byType(TextField), 'zzz');
    await settle(tester);

    expect(find.text('Sin coincidencias'), findsOneWidget);
  });

  testWidgets('elegir un guardia abre el formulario sin pedir el nombre', (
    tester,
  ) async {
    store.guards.add(guard('G4', 'Juan Pérez'));

    await pumpPicker(tester);
    // El toque lo recoge la tarjeta entera, no el texto: de eso va el diseño.
    await tester.tap(find.text('Juan Pérez'), warnIfMissed: false);
    await settle(tester);

    expect(find.byType(ParticipantFormScreen), findsOneWidget);
    expect(find.text('GUARDIA SELECCIONADO'), findsOneWidget);
    // El campo de texto del nombre ya no está: el dato viene de la ficha.
    expect(find.byType(TextFormField), findsNothing);
    expect(find.text('G4 · turno noche'), findsOneWidget);
    // La hora se precarga con la habitual del turno elegido.
    expect(find.text('19:00'), findsOneWidget);
  });

  testWidgets('el turno abierto queda asociado al guardia elegido', (
    tester,
  ) async {
    store.guards.add(guard('G4', 'Juan Pérez'));

    await pumpPicker(tester);
    // El toque lo recoge la tarjeta entera, no el texto: de eso va el diseño.
    await tester.tap(find.text('Juan Pérez'), warnIfMissed: false);
    await settle(tester);

    await tester.tap(find.byType(Checkbox), warnIfMissed: false);
    await tester.pump();
    await tester.tap(find.text('INICIAR TURNO'));
    await settle(tester);

    final session = store.sessions.single;
    expect(session.guardId, 'g_G4');
    expect(session.participant.code, 'G4');
    expect(session.participant.fullName, 'Juan Pérez');
    // No se inscribió un guardia nuevo por el camino.
    expect(store.guards, hasLength(1));
  });
}
