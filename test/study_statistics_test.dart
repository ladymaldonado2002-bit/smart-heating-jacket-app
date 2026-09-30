import 'package:chompa_app/domain/entities/research/guard_profile.dart';
import 'package:chompa_app/domain/entities/research/participant.dart';
import 'package:chompa_app/domain/entities/research/study_statistics.dart';
import 'package:chompa_app/domain/entities/research/survey.dart';
import 'package:chompa_app/domain/entities/research/test_session.dart';
import 'package:chompa_app/domain/entities/research/thermal_metrics.dart';
import 'package:flutter_test/flutter_test.dart';

/// Pruebas de la aritmética del panel de la investigadora.
///
/// Son las cifras que van a la tesis, así que cada caso comprueba un número
/// calculado a mano en el comentario, no una propiedad vaga. Si alguna de estas
/// pruebas se pone en rojo, lo que hay debajo no es un fallo de la app: es un
/// resultado publicado que dejó de ser cierto.
void main() {
  final shiftDate = DateTime(2026, 9, 18);

  GuardProfile guard(String code, {String? name, bool archived = false}) =>
      GuardProfile(
        id: 'g_$code',
        code: code,
        fullName: name ?? 'Guardia $code',
        shift: GuardShift.noche,
        enrolledAt: DateTime(2026, 9, 1).add(
          Duration(days: int.tryParse(code.substring(1)) ?? 0),
        ),
        isArchived: archived,
      );

  /// Sesión completada de [code] con las respuestas dadas.
  TestSession completed(
    String code, {
    required String id,
    Map<String, int> answers = const {},
    double averageCelsius = 32,
    double optimalRatio = 0.8,
    SessionStatus status = SessionStatus.completada,
  }) => TestSession(
    id: id,
    guardId: 'g_$code',
    participant: Participant(
      code: code,
      fullName: 'Guardia $code',
      shiftDate: shiftDate,
      shiftStart: const ClockTime(19, 0),
    ),
    startedAt: DateTime(2026, 9, 18, 19),
    endedAt: DateTime(2026, 9, 19, 6),
    status: status,
    metrics: ThermalMetrics(
      averageCelsius: averageCelsius,
      maxCelsius: averageCelsius + 3,
      minCelsius: averageCelsius - 10,
      timeInOptimalRatio: optimalRatio,
      timeToOptimal: const Duration(minutes: 20),
      totalDuration: const Duration(hours: 11),
      sampleCount: 2640,
      hasLiveData: true,
    ),
    survey: answers.isEmpty
        ? null
        : SurveyResponse(
            answers: answers,
            submittedAt: DateTime(2026, 9, 19, 6, 5),
          ),
    appVersion: '1.0.0',
  );

  /// Respuestas completas con el mismo valor en los cuatro ítems.
  Map<String, int> flat(int value) => {
    for (final question in SurveyCatalog.questions) question.id: value,
  };

  ItemStatistics itemOf(StudyStatistics stats, SurveyQuestion question) =>
      stats.items.firstWhere((item) => item.question.id == question.id);

  group('media por ítem', () {
    test('una noche por guardia da la media aritmética simple', () {
      // Confort: 5, 4, 4, 3 → suma 16 / 4 = 4,0.
      final stats = StudyStatistics.from(
        guards: [guard('G1'), guard('G2'), guard('G3'), guard('G4')],
        sessions: [
          completed('G1', id: 's1', answers: {'confort_termico': 5}),
          completed('G2', id: 's2', answers: {'confort_termico': 4}),
          completed('G3', id: 's3', answers: {'confort_termico': 4}),
          completed('G4', id: 's4', answers: {'confort_termico': 3}),
        ],
      );

      final confort = itemOf(stats, SurveyCatalog.confortTermico);
      expect(confort.mean, closeTo(4.0, 1e-9));
      expect(confort.guardCount, 4);
      expect(confort.responseCount, 4);

      // Desviación muestral: desvíos 1, 0, 0, −1 → Σd² = 2; 2/(4−1) = 0,6667;
      // √0,6667 = 0,8165.
      expect(confort.standardDeviation, closeTo(0.8165, 1e-4));
      // Error estándar: 0,8165 / √4 = 0,4082.
      expect(confort.standardError, closeTo(0.4082, 1e-4));
    });

    test('un guardia que repite turno sigue pesando como uno solo', () {
      // G1 contesta 5 y 3 en dos noches → su media es 4.
      // G2 contesta 2 en una noche.
      // Media del estudio = (4 + 2) / 2 = 3,0.
      // Promediando sesiones sueltas saldría (5 + 3 + 2) / 3 = 3,33: G1 pesaría
      // el doble por haber hecho dos turnos.
      final stats = StudyStatistics.from(
        guards: [guard('G1'), guard('G2')],
        sessions: [
          completed('G1', id: 's1', answers: {'confort_termico': 5}),
          completed('G1', id: 's2', answers: {'confort_termico': 3}),
          completed('G2', id: 's3', answers: {'confort_termico': 2}),
        ],
      );

      final confort = itemOf(stats, SurveyCatalog.confortTermico);
      expect(confort.mean, closeTo(3.0, 1e-9));
      expect(confort.mean, isNot(closeTo(3.333, 1e-3)));

      // El `n` de la media es de guardias; el de la rejilla, de respuestas.
      expect(confort.guardCount, 2);
      expect(confort.responseCount, 3);
    });

    test('un ítem sin contestar no invalida los otros tres', () {
      // G2 deja usabilidad en blanco: confort promedia sobre dos guardias y
      // usabilidad sobre uno, cada uno declarando su propio n.
      final stats = StudyStatistics.from(
        guards: [guard('G1'), guard('G2')],
        sessions: [
          completed(
            'G1',
            id: 's1',
            answers: {'confort_termico': 4, 'usabilidad': 2},
          ),
          completed('G2', id: 's2', answers: {'confort_termico': 2}),
        ],
      );

      expect(itemOf(stats, SurveyCatalog.confortTermico).guardCount, 2);
      expect(itemOf(stats, SurveyCatalog.confortTermico).mean, closeTo(3, 1e-9));
      expect(itemOf(stats, SurveyCatalog.usabilidad).guardCount, 1);
      expect(itemOf(stats, SurveyCatalog.usabilidad).mean, closeTo(2, 1e-9));
      // Sin datos: media nula, no cero. Un 0 en una escala 1..5 es imposible.
      expect(itemOf(stats, SurveyCatalog.seguridad).mean, isNull);
      expect(itemOf(stats, SurveyCatalog.seguridad).hasData, isFalse);
    });

    test('con un solo guardia la desviación queda indefinida, no en cero', () {
      final stats = StudyStatistics.from(
        guards: [guard('G1')],
        sessions: [completed('G1', id: 's1', answers: flat(5))],
      );

      final confort = itemOf(stats, SurveyCatalog.confortTermico);
      expect(confort.mean, 5);
      expect(confort.standardDeviation, isNull);
      expect(confort.standardError, isNull);
    });

    test('sólo cuentan las sesiones completadas', () {
      final stats = StudyStatistics.from(
        guards: [guard('G1'), guard('G2')],
        sessions: [
          completed('G1', id: 's1', answers: flat(5)),
          // Cerrada sin encuesta: aparece como pendiente y no toca la media.
          completed(
            'G2',
            id: 's2',
            status: SessionStatus.pendienteEncuesta,
          ),
        ],
      );

      expect(stats.completedSessionCount, 1);
      expect(stats.pendingSurveyCount, 1);
      expect(stats.respondentCount, 1);
      expect(itemOf(stats, SurveyCatalog.confortTermico).guardCount, 1);
    });
  });

  group('distribución para el mapa de calor', () {
    test('cuenta respuestas brutas por punto de la escala', () {
      // Confort: 5, 5, 4, 2 → [0, 1, 0, 1, 2] en las posiciones 1..5.
      final stats = StudyStatistics.from(
        guards: [guard('G1'), guard('G2'), guard('G3'), guard('G4')],
        sessions: [
          completed('G1', id: 's1', answers: {'confort_termico': 5}),
          completed('G2', id: 's2', answers: {'confort_termico': 5}),
          completed('G3', id: 's3', answers: {'confort_termico': 4}),
          completed('G4', id: 's4', answers: {'confort_termico': 2}),
        ],
      );

      final confort = itemOf(stats, SurveyCatalog.confortTermico);
      expect(confort.distribution, [0, 1, 0, 1, 2]);
      expect(confort.countOf(5), 2);
      expect(confort.shareOf(5), closeTo(0.5, 1e-9));
      // Top-two-box: dos cincos y un cuatro sobre cuatro respuestas = 75%.
      expect(confort.topTwoBoxRatio, closeTo(0.75, 1e-9));
      expect(confort.mode, 5);
    });

    test('una moda empatada no se anuncia', () {
      final stats = StudyStatistics.from(
        guards: [guard('G1'), guard('G2')],
        sessions: [
          completed('G1', id: 's1', answers: {'confort_termico': 5}),
          completed('G2', id: 's2', answers: {'confort_termico': 3}),
        ],
      );

      expect(itemOf(stats, SurveyCatalog.confortTermico).mode, isNull);
    });

    test('el máximo de la rejilla normaliza la intensidad del color', () {
      // Tres guardias responden 5 en los cuatro ítems: la celda más alta es 3.
      final stats = StudyStatistics.from(
        guards: [guard('G1'), guard('G2'), guard('G3')],
        sessions: [
          completed('G1', id: 's1', answers: flat(5)),
          completed('G2', id: 's2', answers: flat(5)),
          completed('G3', id: 's3', answers: flat(5)),
        ],
      );

      expect(stats.maxCellCount, 3);
    });
  });

  group('agregados del estudio', () {
    test('la media global pesa los cuatro ítems por igual', () {
      // Confort lo contestan dos guardias (5 y 3 → 4); usabilidad sólo uno (2).
      // Media global = (4 + 2) / 2 = 3,0 con los ítems pesando igual.
      // La media de respuestas sueltas daría (5 + 3 + 2) / 3 = 3,33 y dejaría
      // que el ítem más contestado mandara sobre el resultado.
      final stats = StudyStatistics.from(
        guards: [guard('G1'), guard('G2')],
        sessions: [
          completed(
            'G1',
            id: 's1',
            answers: {'confort_termico': 5, 'usabilidad': 2},
          ),
          completed('G2', id: 's2', answers: {'confort_termico': 3}),
        ],
      );

      expect(stats.overallMean, closeTo(3.0, 1e-9));
    });

    test('las métricas térmicas promedian por guardia', () {
      // G1: dos noches a 30 y 34 → 32. G2: una noche a 36.
      // Media del estudio = (32 + 36) / 2 = 34.
      final stats = StudyStatistics.from(
        guards: [guard('G1'), guard('G2')],
        sessions: [
          completed(
            'G1',
            id: 's1',
            answers: flat(4),
            averageCelsius: 30,
            optimalRatio: 0.6,
          ),
          completed(
            'G1',
            id: 's2',
            answers: flat(4),
            averageCelsius: 34,
            optimalRatio: 1.0,
          ),
          completed(
            'G2',
            id: 's3',
            answers: flat(4),
            averageCelsius: 36,
            optimalRatio: 0.5,
          ),
        ],
      );

      expect(stats.meanCelsius, closeTo(34, 1e-9));
      // G1: (0,6 + 1,0) / 2 = 0,8. Estudio: (0,8 + 0,5) / 2 = 0,65.
      expect(stats.meanOptimalRatio, closeTo(0.65, 1e-9));

      final g1 = stats.guards.firstWhere((g) => g.guard.code == 'G1');
      expect(g1.sessionCount, 2);
      expect(g1.completedCount, 2);
      expect(g1.meanCelsius, closeTo(32, 1e-9));
      expect(g1.recordedTime, const Duration(hours: 22));
    });

    test('un guardia inscrito sin turno aparece como pendiente', () {
      final stats = StudyStatistics.from(
        guards: [guard('G1'), guard('G2')],
        sessions: [completed('G1', id: 's1', answers: flat(4))],
      );

      expect(stats.guards, hasLength(2));
      expect(stats.respondentCount, 1);
      expect(stats.pendingGuards.map((g) => g.guard.code), ['G2']);
    });

    test('una sesión sin perfil inscrito no desaparece del recuento', () {
      // Estudio migrado al que le falta el registro de guardias: el perfil se
      // reconstruye con la instantánea de la sesión en lugar de perder la noche.
      final stats = StudyStatistics.from(
        guards: const [],
        sessions: [completed('G7', id: 's1', answers: flat(3))],
      );

      expect(stats.guards, hasLength(1));
      expect(stats.guards.single.guard.code, 'G7');
      expect(stats.completedSessionCount, 1);
      expect(itemOf(stats, SurveyCatalog.confortTermico).mean, 3);
    });

    test('los guardias salen en orden natural de código: G2 antes que G10', () {
      final stats = StudyStatistics.from(
        guards: [guard('G10'), guard('G2'), guard('G1')],
        sessions: const [],
      );

      expect(stats.guards.map((g) => g.guard.code), ['G1', 'G2', 'G10']);
    });

    test('un estudio vacío devuelve la rejilla completa, no una lista vacía', () {
      final stats = StudyStatistics.from(guards: const [], sessions: const []);

      expect(stats.hasData, isFalse);
      expect(stats.overallMean, isNull);
      expect(stats.meanCelsius, isNull);
      expect(stats.items, hasLength(SurveyCatalog.questions.length));
      for (final item in stats.items) {
        expect(item.distribution, [0, 0, 0, 0, 0]);
        expect(item.mean, isNull);
        expect(item.topTwoBoxRatio, 0);
      }
      expect(stats.maxCellCount, 0);
    });
  });
}
