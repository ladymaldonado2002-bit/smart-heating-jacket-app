import 'package:chompa_app/domain/entities/research/guard_profile.dart';
import 'package:chompa_app/domain/entities/research/participant.dart';
import 'package:chompa_app/domain/entities/research/survey.dart';
import 'package:chompa_app/domain/entities/research/survey_result.dart';
import 'package:chompa_app/domain/entities/research/test_session.dart';
import 'package:chompa_app/domain/entities/research/thermal_metrics.dart';
import 'package:chompa_app/main.dart';
import 'package:chompa_app/presentation/app/root_shell.dart';
import 'package:chompa_app/presentation/providers/bluetooth_provider.dart';
import 'package:chompa_app/presentation/providers/research_provider.dart';
import 'package:chompa_app/presentation/screens/research/guard_picker_screen.dart';
import 'package:chompa_app/presentation/screens/research/session_saved_screen.dart';
import 'package:chompa_app/presentation/screens/research/survey_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_chompa_repository.dart';
import 'support/fake_research_store.dart';

/// El mismo camino crítico que el E2E de `integration_test/`, pero sin teléfono.
///
/// ## Por qué existen los dos
///
/// `integration_test/field_flow_e2e_test.dart` es la prueba de verdad: corre en
/// el dispositivo, con el almacén en disco real, y acredita que el dato
/// sobrevive a los ficheros JSON. Necesita un teléfono o un emulador enchufado,
/// así que no puede correr en cada `flutter test`.
///
/// Esta es su gemela de escritorio: mismo árbol de `main.dart`, mismas
/// pantallas, mismos toques, pero con el almacén en memoria —la E/S de disco
/// real se queda colgada bajo el reloj simulado de `flutter test`, que es
/// exactamente la razón por la que la otra vive en `integration_test/`—.
///
/// Divide el trabajo así: ésta detecta en segundos que alguien renombró el
/// botón de finalizar o rompió el paso de la encuesta; la de dispositivo, que
/// la serialización o los permisos se torcieron. Si esta falla, la otra también
/// va a fallar, y se depura mucho más barata.

void main() {
  late FakeChompaRepository chompa;
  late FakeResearchStore store;

  setUp(() {
    chompa = FakeChompaRepository();
    store = FakeResearchStore();
    SharedPreferences.setMockInitialValues({'onboarding_seen': true});
  });

  Future<void> settle(
    WidgetTester tester, {
    int frames = 8,
    Duration step = const Duration(milliseconds: 150),
  }) async {
    for (var i = 0; i < frames; i++) {
      await tester.pump(step);
    }
  }

  Future<void> launchApp(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final preferences = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ChompaApp(
        preferences: preferences,
        overrides: AppOverrides(
          chompa: chompa,
          researchStore: store,
          sampleInterval: Duration.zero,
          flushBatch: 1,
        ),
      ),
    );
    await settle(tester, frames: 10);
  }

  /// Trae un widget del formulario a la vista.
  ///
  /// Dos pasos y no sólo `ensureVisible`: el `ListView` construye sus hijos de
  /// forma perezosa, así que en una pantalla corta el consentimiento ni siquiera
  /// existe en el árbol hasta que se desplaza, y `ensureVisible` fallaría por
  /// falta de elemento antes de poder desplazar nada.
  Future<void> reveal(WidgetTester tester, Finder target) async {
    if (target.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        target,
        120,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await tester.ensureVisible(target);
    await settle(tester, frames: 3);
  }

  T providerOf<T>(WidgetTester tester, Finder anchor) =>
      tester.element(anchor).read<T>();

  testWidgets('camino crítico: inscripción → turno → muestras → encuesta', (tester) async {
    await launchApp(tester);

    expect(find.byType(GuardPickerScreen), findsOneWidget);
    expect(find.text('Todavía no hay guardias'), findsOneWidget);

    await tester.tap(find.text('REGISTRAR GUARDIA'));
    await settle(tester);

    await tester.enterText(find.byType(TextFormField), 'Juan Pérez');

    final consent = find.byType(Checkbox);
    await reveal(tester, consent);
    await tester.tap(consent);
    await settle(tester, frames: 3);

    final start = find.text('INICIAR TURNO');
    await reveal(tester, start);
    await tester.tap(start);
    await settle(tester, frames: 14);

    final enrolled = await store.loadGuards();
    expect(enrolled, hasLength(1));
    expect(enrolled.single.code, 'G1');

    final shell = find.byType(RootShell);
    expect(shell, findsOneWidget);

    final research = providerOf<ResearchProvider>(tester, shell);
    expect(research.stage, ResearchStage.registrando);

    final bluetooth = providerOf<BluetoothProvider>(tester, shell);
    expect(bluetooth.isConnected, isTrue);
    expect(find.textContaining('Conectado a'), findsOneWidget);

    chompa.emitTelemetryLive(true);
    await tester.pump(const Duration(milliseconds: 80));

    const readings = [21.4, 24.9, 28.3, 31.2, 33.6, 34.1, 33.9, 32.8];
    for (final celsius in readings) {
      chompa.emitTemperature(celsius);
      await tester.pump(const Duration(milliseconds: 260));
    }

    expect(
      research.liveMetrics.sampleCount,
      greaterThanOrEqualTo(readings.length - 1),
    );
    expect(research.liveMetrics.hasLiveData, isTrue);
    expect(find.text('TURNO EN CURSO · PRUEBA DE CAMPO'), findsOneWidget);

    final finish = find.text('FINALIZAR TURNO Y EVALUAR');
    await tester.ensureVisible(finish);
    await settle(tester, frames: 3);
    await tester.tap(finish);
    await settle(tester);

    expect(find.text('¿Finalizar el turno?'), findsOneWidget);
    await tester.tap(find.text('Finalizar y evaluar'));
    await settle(tester, frames: 14);

    expect(chompa.sentCommands.last, isFalse);
    expect(find.byType(SurveyScreen), findsOneWidget);
    expect(find.text('G1 · Juan Pérez'), findsOneWidget);

    const given = {
      'confort_termico': 4,
      'usabilidad': 5,
      'comodidad': 3,
      'seguridad': 4,
    };

    for (final question in SurveyCatalog.questions) {
      final value = given[question.id]!;
      expect(find.text(question.prompt), findsOneWidget);
      await tester.tap(find.text(question.anchorFor(value)));
      await settle(tester, frames: 10);
    }

    expect(find.text('REVISIÓN Y ENVÍO'), findsOneWidget);
    expect(find.text('Faltan preguntas por contestar.'), findsNothing);

    const comment = 'La espalda calentó bien; las mangas menos.';
    await tester.enterText(find.byType(TextField), comment);
    await settle(tester, frames: 3);

    await tester.tap(find.text('ENVIAR Y CERRAR TURNO'));
    await settle(tester, frames: 16);

    expect(find.byType(SessionSavedScreen), findsOneWidget);
    expect(find.text('Turno registrado'), findsOneWidget);
    expect(research.stage, ResearchStage.cerrada);

    final guards = await store.loadGuards();
    final sessions = await store.loadSessions();
    final guard = guards.single;
    final session = sessions.single;

    expect(session.status, SessionStatus.completada);
    expect(session.endedAt, isNotNull);
    expect(session.metrics.sampleCount, greaterThan(0));
    expect(session.metrics.hasLiveData, isTrue);
    expect(session.metrics.timeInOptimalRatio, greaterThan(0));
    expect(session.guardId, guard.id);

    final samples = await store.loadSamples(session.id);
    expect(samples, isNotEmpty);
    expect(samples.length, session.metrics.sampleCount);

    final results = SurveyResult.fromSessions(sessions);
    final result = results.single;
    expect(result.sessionId, session.id);
    expect(result.guardId, guard.id);
    expect(result.isComplete, isTrue);
    expect(result.answers, given);
    expect(result.comment, comment);
    expect(result.meanScore, 4);
  });

  testWidgets('reapertura con encuesta pendiente', (tester) async {
    final guard = GuardProfile(
      id: 'g_e2e_G7',
      code: 'G7',
      fullName: 'Ana Luna',
      shift: GuardShift.noche,
      enrolledAt: DateTime(2026, 9, 1),
    );

    await store.saveGuard(guard);
    await store.saveSession(
      TestSession(
        id: 's_e2e_pendiente',
        guardId: guard.id,
        participant: Participant(
          code: guard.code,
          fullName: guard.fullName,
          shiftDate: DateTime(2026, 9, 18),
          shiftStart: const ClockTime(19, 0),
        ),
        startedAt: DateTime(2026, 9, 18, 19),
        endedAt: DateTime(2026, 9, 19, 6),
        status: SessionStatus.pendienteEncuesta,
        metrics: ThermalMetrics.empty,
        appVersion: '1.0.0',
      ),
    );

    await launchApp(tester);

    expect(find.byType(SurveyScreen), findsOneWidget);
    expect(find.text('G7 · Ana Luna'), findsOneWidget);
    expect(find.text('PREGUNTA 1 DE 4'), findsOneWidget);

    final popped = await tester.binding.handlePopRoute();
    await settle(tester);

    expect(popped, isTrue);
    expect(find.byType(SurveyScreen), findsOneWidget);
  });
}
