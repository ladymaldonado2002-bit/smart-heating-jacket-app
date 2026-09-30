import 'package:chompa_app/core/theme/app_theme.dart';
import 'package:chompa_app/domain/entities/research/guard_profile.dart';
import 'package:chompa_app/domain/entities/research/participant.dart';
import 'package:chompa_app/domain/entities/research/survey.dart';
import 'package:chompa_app/domain/entities/research/test_session.dart';
import 'package:chompa_app/domain/entities/research/thermal_metrics.dart';
import 'package:chompa_app/presentation/providers/research_provider.dart';
import 'package:chompa_app/presentation/providers/settings_provider.dart';
import 'package:chompa_app/presentation/screens/research/participant_form_screen.dart';
import 'package:chompa_app/presentation/screens/research/survey_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_chompa_repository.dart';
import 'support/fake_research_store.dart';

/// Recorrido del protocolo desde la interfaz.
///
/// Las pruebas del provider comprueban la máquina de estados; estas comprueban
/// que un guardia con guantes pueda recorrerla: que el formulario no deje pasar
/// sin consentimiento, que la encuesta avance sola al contestar y que no se
/// pueda enviar a medias.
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

  /// Avanza un número acotado de frames.
  ///
  /// No sirve `pumpAndSettle`: la app tiene animaciones en bucle infinito por
  /// diseño (el punto de "registrando", el halo del medidor) y nunca convergen.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> pumpScreen(WidgetTester tester, Widget screen) async {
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
          // Los selectores de fecha y hora son de Material: sin sus
          // traducciones el test fallaría al abrirlos.
          locale: const Locale('es'),
          supportedLocales: const [Locale('es')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: screen,
        ),
      ),
    );

    await settle(tester);
  }

  group('registro de turno', () {
    testWidgets('no deja iniciar sin nombre', (tester) async {
      await pumpScreen(tester, const ParticipantFormScreen());

      await tester.tap(find.text('INICIAR TURNO'));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Escribe el nombre del guardia.'), findsOneWidget);
      expect(research.stage, ResearchStage.sinTurno);
      expect(store.sessions, isEmpty);
    });

    testWidgets('no deja iniciar sin consentimiento', (tester) async {
      await pumpScreen(tester, const ParticipantFormScreen());

      await tester.enterText(find.byType(TextFormField), 'Juan Pérez');
      await tester.tap(find.text('INICIAR TURNO'));
      await tester.pump(const Duration(milliseconds: 300));

      expect(
        find.text(
          'Marca la casilla del consentimiento informado para continuar.',
        ),
        findsOneWidget,
      );
      expect(research.stage, ResearchStage.sinTurno);
      expect(store.sessions, isEmpty);
    });

    testWidgets('abre el turno con nombre y consentimiento', (tester) async {
      await pumpScreen(tester, const ParticipantFormScreen());

      await tester.enterText(find.byType(TextFormField), 'Juan Pérez');
      await tester.tap(find.byType(Checkbox));
      await tester.pump();
      await tester.tap(find.text('INICIAR TURNO'));
      await settle(tester);

      expect(research.stage, ResearchStage.registrando);

      final session = store.sessions.single;
      expect(session.participant.fullName, 'Juan Pérez');
      expect(session.participant.code, 'G1');
      expect(session.status, SessionStatus.registrando);
    });

    testWidgets('propone el siguiente código anónimo libre', (tester) async {
      store.sessions.add(
        TestSession(
          id: 's1',
          guardId: GuardProfile.migratedId('G3'),
          participant: Participant(
            code: 'G3',
            fullName: 'Ana Luna',
            shiftDate: DateTime(2026, 9, 17),
            shiftStart: const ClockTime(19, 0),
          ),
          startedAt: DateTime(2026, 9, 17, 19),
          status: SessionStatus.completada,
          metrics: ThermalMetrics.empty,
          appVersion: '1.0.0',
        ),
      );

      await pumpScreen(tester, const ParticipantFormScreen());

      expect(find.text('Siguiente: G4'), findsOneWidget);
    });
  });

  group('encuesta', () {
    /// Deja el provider con un turno cerrado y la encuesta pendiente.
    void seedPendingSurvey() {
      store.sessions.add(
        TestSession(
          id: 's1',
          guardId: GuardProfile.migratedId('G1'),
          participant: Participant(
            code: 'G1',
            fullName: 'Juan Pérez',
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
    }

    /// Contesta el ítem visible eligiendo [value] y espera el avance automático.
    Future<void> answer(
      WidgetTester tester,
      SurveyQuestion question,
      int value,
    ) async {
      await tester.tap(find.text(question.anchorFor(value)));
      // 320 ms de pausa deliberada antes de avanzar, más la transición.
      await settle(tester);
    }

    testWidgets('avanza sola al contestar y muestra el código del turno', (
      tester,
    ) async {
      seedPendingSurvey();
      await pumpScreen(tester, const SurveyScreen());

      expect(find.text('G1 · Juan Pérez'), findsOneWidget);
      expect(find.text('PREGUNTA 1 DE 4'), findsOneWidget);
      expect(find.text(SurveyCatalog.confortTermico.prompt), findsOneWidget);

      await answer(tester, SurveyCatalog.confortTermico, 4);

      expect(find.text('PREGUNTA 2 DE 4'), findsOneWidget);
      expect(find.text(SurveyCatalog.usabilidad.prompt), findsOneWidget);
    });

    testWidgets('contestar los cuatro ítems guarda la sesión completa', (
      tester,
    ) async {
      seedPendingSurvey();
      await pumpScreen(tester, const SurveyScreen());

      await answer(tester, SurveyCatalog.confortTermico, 4);
      await answer(tester, SurveyCatalog.usabilidad, 5);
      await answer(tester, SurveyCatalog.comodidad, 3);
      await answer(tester, SurveyCatalog.seguridad, 4);

      expect(find.text('REVISIÓN Y ENVÍO'), findsOneWidget);
      expect(find.text('Faltan preguntas por contestar.'), findsNothing);

      await tester.enterText(find.byType(TextField), 'Buen calor, algo pesada.');
      await tester.tap(find.text('ENVIAR Y CERRAR TURNO'));
      await settle(tester);

      expect(research.stage, ResearchStage.cerrada);

      final saved = store.sessions.single;
      expect(saved.status, SessionStatus.completada);
      expect(saved.survey?.answers, {
        'confort_termico': 4,
        'usabilidad': 5,
        'comodidad': 3,
        'seguridad': 4,
      });
      expect(saved.survey?.comment, 'Buen calor, algo pesada.');
      expect(saved.survey?.averageScore, 4);
    });

    testWidgets('se puede corregir una respuesta antes de enviar', (
      tester,
    ) async {
      seedPendingSurvey();
      await pumpScreen(tester, const SurveyScreen());

      await answer(tester, SurveyCatalog.confortTermico, 2);
      await answer(tester, SurveyCatalog.usabilidad, 5);
      await answer(tester, SurveyCatalog.comodidad, 3);
      await answer(tester, SurveyCatalog.seguridad, 4);

      // La página de cierre resume lo contestado; tocar una fila vuelve al ítem.
      expect(
        find.text(SurveyCatalog.confortTermico.anchorFor(2)),
        findsOneWidget,
      );
      // El toque cae sobre el InkWell que `GlassCard` superpone a su contenido,
      // no sobre el propio texto: de ahí el `warnIfMissed`.
      await tester.tap(
        find.text(SurveyCatalog.confortTermico.anchorFor(2)),
        warnIfMissed: false,
      );
      await settle(tester);

      expect(find.text('REVISIÓN Y ENVÍO'), findsNothing);
      expect(find.text('PREGUNTA 1 DE 4'), findsOneWidget);
      expect(find.text(SurveyCatalog.confortTermico.prompt), findsOneWidget);
      await tester.tap(find.text(SurveyCatalog.confortTermico.anchorFor(5)));
      await settle(tester);

      expect(research.stage, ResearchStage.encuesta);
      expect(store.sessions.single.survey, isNull);
    });

    testWidgets('el botón de atrás no abandona la encuesta', (tester) async {
      seedPendingSurvey();
      await pumpScreen(tester, const SurveyScreen());

      // Once horas de datos térmicos y ninguna respuesta: salir de aquí sería
      // perder la noche entera.
      final popped = await tester.binding.handlePopRoute();
      await settle(tester);

      expect(popped, isTrue);
      expect(find.text(SurveyCatalog.confortTermico.prompt), findsOneWidget);
      expect(research.stage, ResearchStage.encuesta);
    });
  });
}
