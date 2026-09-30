import 'package:chompa_app/core/theme/app_theme.dart';
import 'package:chompa_app/domain/entities/research/guard_profile.dart';
import 'package:chompa_app/domain/entities/research/participant.dart';
import 'package:chompa_app/domain/entities/research/study_statistics.dart';
import 'package:chompa_app/domain/entities/research/survey.dart';
import 'package:chompa_app/domain/entities/research/test_session.dart';
import 'package:chompa_app/domain/entities/research/thermal_metrics.dart';
import 'package:chompa_app/presentation/widgets/research/satisfaction_heatmap.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Mapa de calor de la encuesta.
///
/// Se comprueban las dos cosas que lo hacen legible o inútil: que la intensidad
/// de cada celda salga de `votos / maxCellCount` contra el máximo **global**, y
/// que la rejilla de cinco columnas no se desborde en el teléfono más estrecho
/// del campo.
void main() {
  GuardProfile guard(String code) => GuardProfile(
    id: 'g_$code',
    code: code,
    fullName: 'Guardia $code',
    shift: GuardShift.noche,
    enrolledAt: DateTime(2026, 9, 1),
  );

  TestSession completed(String code, Map<String, int> answers) => TestSession(
    id: 's_$code',
    guardId: 'g_$code',
    participant: Participant(
      code: code,
      fullName: 'Guardia $code',
      shiftDate: DateTime(2026, 9, 18),
      shiftStart: const ClockTime(19, 0),
    ),
    startedAt: DateTime(2026, 9, 18, 19),
    endedAt: DateTime(2026, 9, 19, 6),
    status: SessionStatus.completada,
    metrics: ThermalMetrics.empty,
    survey: SurveyResponse(answers: answers, submittedAt: DateTime(2026, 9, 19)),
    appVersion: '1.0.0',
  );

  group('fórmula de intensidad', () {
    test('escala entre el mínimo y el máximo declarados', () {
      expect(SatisfactionHeatmap.intensityFor(4, 4),
          SatisfactionHeatmap.maxIntensity);
      expect(SatisfactionHeatmap.intensityFor(1, 4), closeTo(0.28, 0.01));
      // Una celda con un voto nunca cae por debajo del mínimo: tiene que
      // distinguirse de una vacía antes de leer el número.
      expect(
        SatisfactionHeatmap.intensityFor(1, 100),
        greaterThanOrEqualTo(SatisfactionHeatmap.minIntensity),
      );
    });

    test('la celda vacía no se pinta', () {
      expect(SatisfactionHeatmap.intensityFor(0, 8), 0);
      // Sin datos no hay división por cero.
      expect(SatisfactionHeatmap.intensityFor(0, 0), 0);
    });

    test('el tope respeta el contraste del número encima', () {
      // 0,64 sobre la tarjeta oscura deja el número en 4,98:1; a 0,70 cae a
      // 4,42:1 y se salta el mínimo de la WCAG.
      expect(SatisfactionHeatmap.maxIntensity, lessThanOrEqualTo(0.64));
    });
  });

  group('rejilla', () {
    Future<void> pumpHeatmap(
      WidgetTester tester,
      StudyStatistics stats, {
      double width = 320,
    }) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = Size(width, 800);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(AppSizing.screenPadding),
              child: SatisfactionHeatmap(stats: stats),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('dibuja una fila por ítem y cinco celdas por fila', (
      tester,
    ) async {
      final stats = StudyStatistics.from(
        guards: [guard('G1')],
        sessions: [
          completed('G1', const {
            'confort_termico': 5,
            'usabilidad': 4,
            'comodidad': 3,
            'seguridad': 5,
          }),
        ],
      );

      await pumpHeatmap(tester, stats);

      expect(tester.takeException(), isNull);
      expect(find.byType(HeatRow), findsNWidgets(SurveyCatalog.questions.length));
    });

    testWidgets('sólo las celdas con votos llevan número', (tester) async {
      // Tres guardias marcan 5 en confort; el resto de celdas de esa fila
      // quedan vacías.
      final stats = StudyStatistics.from(
        guards: [guard('G1'), guard('G2'), guard('G3')],
        sessions: [
          completed('G1', const {'confort_termico': 5}),
          completed('G2', const {'confort_termico': 5}),
          completed('G3', const {'confort_termico': 4}),
        ],
      );

      await pumpHeatmap(tester, stats);

      /// Sólo dentro de las filas: el encabezado de la escala también imprime
      /// los dígitos 1 a 5 y se colaría en la cuenta.
      Finder inRows(String text) => find.descendant(
        of: find.byType(HeatRow),
        matching: find.text(text),
      );

      // Dos celdas con votos en toda la rejilla: un "2" y un "1".
      expect(inRows('2'), findsOneWidget);
      expect(inRows('1'), findsOneWidget);
      // Ningún cero escrito: las celdas vacías van sin cifra.
      expect(inRows('0'), findsNothing);
    });

    testWidgets('no se desborda en un teléfono de 320 dp', (tester) async {
      final stats = StudyStatistics.from(
        guards: [for (var i = 1; i <= 12; i++) guard('G$i')],
        sessions: [
          for (var i = 1; i <= 12; i++)
            completed('G$i', {
              for (final question in SurveyCatalog.questions) question.id: 5,
            }),
        ],
      );

      await pumpHeatmap(tester, stats);

      expect(tester.takeException(), isNull);
      // La celda más alta del estudio: 12 respuestas en el mismo punto.
      expect(find.text('12'), findsNWidgets(SurveyCatalog.questions.length));
    });
  });
}
