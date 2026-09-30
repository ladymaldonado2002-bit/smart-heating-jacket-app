import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'guard_profile.dart';
import 'survey.dart';
import 'survey_result.dart';
import 'test_session.dart';

/// Agregados del estudio para el panel de la investigadora.
///
/// Es código de dominio puro: entra una lista de guardias y una de sesiones, y
/// sale el resumen. No toca disco, ni providers, ni Flutter. Eso es lo que
/// permite verificar la aritmética en una prueba unitaria, que es el mínimo
/// exigible a las cifras que van a aparecer en la defensa.
///
/// # Las tres decisiones estadísticas
///
/// ## 1. La unidad de análisis es el guardia, no la sesión
///
/// Si un guardia hace tres noches y otro una, promediar las cuatro sesiones sin
/// más le da al primero el triple de peso sobre la media del estudio. Aquí se
/// promedia **dentro** de cada guardia primero y **entre** guardias después, de
/// modo que cada persona aporta exactamente un voto. Con el diseño previsto —una
/// noche por guardia— las dos formas dan el mismo número; la diferencia aparece
/// justo cuando alguien repite, que es cuando pasa desapercibida.
///
/// ## 2. Se descartan las respuestas que faltan, no las encuestas
///
/// Un ítem sin contestar no invalida los otros tres (*pairwise deletion*): cada
/// ítem se promedia con quien lo contestó y publica su propio `n`. La
/// alternativa —tirar la encuesta entera— cuesta un 12,5% de la muestra por una
/// casilla en blanco. Por eso cada [ItemStatistics] lleva su `guardCount`: una
/// media de 4,8 sobre tres guardias no dice lo mismo que sobre ocho, y el panel
/// tiene que poder enseñar las dos cifras juntas.
///
/// Sólo entran sesiones **completadas**. Ver [SurveyResult.fromSessions].
///
/// ## 3. La media global pesa los ítems por igual
///
/// [overallMean] es la media de las cuatro medias, no la media de todas las
/// respuestas sueltas. Si un ítem tiene menos respuestas que los demás, la
/// segunda fórmula le daría menos peso en silencio; la primera mantiene las
/// cuatro características ISO valiendo lo mismo, que es lo que afirma el
/// instrumento.
@immutable
class StudyStatistics {
  /// Una entrada por ítem del cuestionario, en el orden del catálogo.
  final List<ItemStatistics> items;

  /// Una entrada por guardia inscrito, tenga o no sesiones.
  final List<GuardStatistics> guards;

  /// Sesiones consideradas, en cualquier estado.
  final int sessionCount;

  /// Sesiones completadas: son las que alimentan todas las medias.
  final int completedSessionCount;

  /// Sesiones con datos térmicos pero sin encuesta.
  final int pendingSurveyCount;

  /// Guardias con al menos una sesión completada.
  final int respondentCount;

  /// Media global del prototipo, 1..5. `null` mientras no haya ninguna encuesta.
  final double? overallMean;

  /// Temperatura media de la prenda, promediando por guardia.
  final double? meanCelsius;

  /// Fracción 0..1 del tiempo en el rango objetivo, promediando por guardia.
  final double? meanOptimalRatio;

  const StudyStatistics({
    required this.items,
    required this.guards,
    required this.sessionCount,
    required this.completedSessionCount,
    required this.pendingSurveyCount,
    required this.respondentCount,
    required this.overallMean,
    required this.meanCelsius,
    required this.meanOptimalRatio,
  });

  /// Estudio sin un solo dato. La rejilla del mapa de calor se dibuja igual,
  /// vacía, en lugar de desaparecer: un panel que no existe hasta que hay datos
  /// no le dice a la investigadora dónde va a aparecer el resultado.
  factory StudyStatistics.empty() => StudyStatistics(
    items: [
      for (final question in SurveyCatalog.questions)
        ItemStatistics.empty(question),
    ],
    guards: const [],
    sessionCount: 0,
    completedSessionCount: 0,
    pendingSurveyCount: 0,
    respondentCount: 0,
    overallMean: null,
    meanCelsius: null,
    meanOptimalRatio: null,
  );

  factory StudyStatistics.from({
    required List<GuardProfile> guards,
    required List<TestSession> sessions,
  }) {
    if (sessions.isEmpty && guards.isEmpty) return StudyStatistics.empty();

    final results = SurveyResult.fromSessions(sessions);

    // --- Índice de guardias ---------------------------------------------------
    // Se parte del registro de perfiles y se añade un perfil provisional por
    // cada `guardId` que aparezca en una sesión y no esté inscrito. Ese caso
    // existe de verdad: sesiones migradas del esquema anterior cuyo fichero de
    // guardias se perdió. Sintetizarlo con la instantánea de la sesión es lo que
    // impide que esas noches desaparezcan del recuento sin que nadie lo note.
    final profiles = <String, GuardProfile>{
      for (final guard in guards) guard.id: guard,
    };
    for (final session in sessions) {
      profiles.putIfAbsent(
        session.guardId,
        () => GuardProfile(
          id: session.guardId,
          code: session.participant.code,
          fullName: session.participant.fullName,
          shift: GuardShift.rotativo,
          enrolledAt: session.startedAt,
          notes: 'Perfil reconstruido a partir de una sesión sin registro.',
        ),
      );
    }

    // --- Agregado por guardia -------------------------------------------------
    final sessionsByGuard = <String, List<TestSession>>{};
    for (final session in sessions) {
      sessionsByGuard.putIfAbsent(session.guardId, () => []).add(session);
    }

    final resultsByGuard = <String, List<SurveyResult>>{};
    for (final result in results) {
      resultsByGuard.putIfAbsent(result.guardId, () => []).add(result);
    }

    final guardStats = [
      for (final profile in profiles.values)
        GuardStatistics._compute(
          guard: profile,
          sessions: sessionsByGuard[profile.id] ?? const [],
          results: resultsByGuard[profile.id] ?? const [],
        ),
    ]..sort((a, b) => _compareCodes(a.guard.code, b.guard.code));

    // --- Agregado por ítem ----------------------------------------------------
    final items = [
      for (final question in SurveyCatalog.questions)
        ItemStatistics._compute(
          question: question,
          // Una media por guardia: el voto por persona de la decisión 1.
          guardMeans: [
            for (final stats in guardStats)
              if (stats.meanFor(question) != null) stats.meanFor(question)!,
          ],
          // Las frecuencias del mapa de calor, en cambio, cuentan respuestas
          // brutas: la rejilla enseña cuántas veces se marcó cada punto de la
          // escala, y redondear medias por guardia a un punto entero se
          // inventaría marcas que nadie hizo.
          rawValues: [
            for (final result in results)
              if (result.valueOf(question) != null) result.valueOf(question)!,
          ],
        ),
    ];

    final withData = guardStats.where((g) => g.hasSurvey).toList();

    return StudyStatistics(
      items: items,
      guards: guardStats,
      sessionCount: sessions.length,
      completedSessionCount: sessions.where((s) => s.isComplete).length,
      pendingSurveyCount: sessions
          .where((s) => s.status == SessionStatus.pendienteEncuesta)
          .length,
      respondentCount: withData.length,
      overallMean: _mean([
        for (final item in items)
          if (item.mean != null) item.mean!,
      ]),
      meanCelsius: _mean([
        for (final guard in withData)
          if (guard.meanCelsius != null) guard.meanCelsius!,
      ]),
      meanOptimalRatio: _mean([
        for (final guard in withData)
          if (guard.meanOptimalRatio != null) guard.meanOptimalRatio!,
      ]),
    );
  }

  bool get hasData => completedSessionCount > 0;

  /// Guardias inscritos que todavía no han completado ningún turno.
  List<GuardStatistics> get pendingGuards =>
      guards.where((g) => !g.hasSurvey).toList();

  /// Conteo más alto de toda la rejilla, para normalizar la intensidad del
  /// mapa de calor.
  ///
  /// La normalización es global y no por fila a propósito: si cada fila se
  /// escalara a su propio máximo, un ítem con tres respuestas se vería tan
  /// intenso como uno con treinta y la rejilla mentiría sobre el volumen. Con
  /// un máximo común, la celda más oscura del panel es la marca más repetida
  /// del estudio.
  int get maxCellCount => items.fold(
    0,
    (highest, item) =>
        math.max(highest, item.distribution.fold(0, math.max)),
  );

  /// `G2` antes que `G10`: el orden natural del código, no el alfabético.
  static int _compareCodes(String a, String b) {
    final numberA = int.tryParse(a.replaceAll(RegExp(r'[^0-9]'), ''));
    final numberB = int.tryParse(b.replaceAll(RegExp(r'[^0-9]'), ''));
    if (numberA != null && numberB != null && numberA != numberB) {
      return numberA.compareTo(numberB);
    }
    return a.compareTo(b);
  }
}

/// Resumen de un ítem del cuestionario sobre toda la muestra: una fila del mapa
/// de calor.
@immutable
class ItemStatistics {
  final SurveyQuestion question;

  /// Guardias que contestaron este ítem. Es el `n` de [mean] y de
  /// [standardDeviation].
  final int guardCount;

  /// Respuestas contadas en [distribution]. Coincide con [guardCount] salvo que
  /// alguien haya hecho más de un turno.
  final int responseCount;

  /// Media aritmética de las medias por guardia, 1..5.
  final double? mean;

  /// Desviación estándar **muestral** (divisor `n − 1`).
  ///
  /// Muestral y no poblacional porque los ocho guardias son una muestra del
  /// personal de seguridad, no el universo entero: con el divisor `n` la
  /// dispersión saldría sistemáticamente baja. `null` con menos de dos
  /// guardias, donde la dispersión no está definida — y donde un 0 se leería
  /// como "todos coinciden", que es justo lo contrario de lo que se sabe.
  final double? standardDeviation;

  /// Conteo de respuestas por punto de la escala: índice 0 → un 1, índice 4 →
  /// un 5. Es la fila que pinta el mapa de calor.
  final List<int> distribution;

  const ItemStatistics({
    required this.question,
    required this.guardCount,
    required this.responseCount,
    required this.mean,
    required this.standardDeviation,
    required this.distribution,
  });

  factory ItemStatistics.empty(SurveyQuestion question) => ItemStatistics(
    question: question,
    guardCount: 0,
    responseCount: 0,
    mean: null,
    standardDeviation: null,
    distribution: List<int>.filled(SurveyCatalog.scalePoints, 0),
  );

  factory ItemStatistics._compute({
    required SurveyQuestion question,
    required List<double> guardMeans,
    required List<int> rawValues,
  }) {
    final distribution = List<int>.filled(SurveyCatalog.scalePoints, 0);
    for (final value in rawValues) {
      if (value < 1 || value > SurveyCatalog.scalePoints) continue;
      distribution[value - 1]++;
    }

    return ItemStatistics(
      question: question,
      guardCount: guardMeans.length,
      responseCount: rawValues.length,
      mean: _mean(guardMeans),
      standardDeviation: _sampleStandardDeviation(guardMeans),
      distribution: List<int>.unmodifiable(distribution),
    );
  }

  /// Error estándar de la media: `sd / √n`. Es lo que se escribe como `±` al
  /// lado del promedio en la tabla de resultados.
  double? get standardError {
    final sd = standardDeviation;
    if (sd == null || guardCount == 0) return null;
    return sd / math.sqrt(guardCount);
  }

  int countOf(int value) {
    if (value < 1 || value > SurveyCatalog.scalePoints) return 0;
    return distribution[value - 1];
  }

  /// Frecuencia relativa 0..1 de un punto de la escala, para el rótulo de la
  /// celda del mapa de calor.
  double shareOf(int value) =>
      responseCount == 0 ? 0 : countOf(value) / responseCount;

  /// Proporción de respuestas en los dos puntos altos (4 y 5).
  ///
  /// El *top-two-box* es la cifra que se cita cuando hay que resumir la
  /// aceptación en un solo número: "el 87% lo calificó bien o muy bien". Dice
  /// algo que la media esconde — una media de 3,5 sale igual de "todos
  /// tibios" que de "la mitad encantada y la mitad decepcionada".
  double get topTwoBoxRatio {
    if (responseCount == 0) return 0;
    return (countOf(4) + countOf(5)) / responseCount;
  }

  /// Punto de la escala más marcado. `null` si no hay respuestas o si hay
  /// empate: anunciar una moda que en realidad está empatada es inventar un
  /// resultado.
  int? get mode {
    if (responseCount == 0) return null;
    final highest = distribution.reduce(math.max);
    final winners = [
      for (var index = 0; index < distribution.length; index++)
        if (distribution[index] == highest) index + 1,
    ];
    return winners.length == 1 ? winners.single : null;
  }

  bool get hasData => guardCount > 0;
}

/// Resumen de un guardia: sus turnos, su media y su temperatura.
@immutable
class GuardStatistics {
  final GuardProfile guard;

  /// Todas sus sesiones, en cualquier estado.
  final int sessionCount;

  /// Sus sesiones completadas con encuesta.
  final int completedCount;

  /// `id` del ítem → media de ese ítem en sus sesiones.
  final Map<String, double> meanByQuestion;

  /// Media de sus ítems contestados, 1..5.
  final double? meanScore;

  final double? meanCelsius;
  final double? meanOptimalRatio;

  /// Tiempo total registrado sumando sus turnos.
  final Duration recordedTime;

  const GuardStatistics({
    required this.guard,
    required this.sessionCount,
    required this.completedCount,
    required this.meanByQuestion,
    required this.meanScore,
    required this.meanCelsius,
    required this.meanOptimalRatio,
    required this.recordedTime,
  });

  factory GuardStatistics._compute({
    required GuardProfile guard,
    required List<TestSession> sessions,
    required List<SurveyResult> results,
  }) {
    final meansByQuestion = <String, double>{};
    for (final question in SurveyCatalog.questions) {
      final values = [
        for (final result in results)
          if (result.valueOf(question) != null)
            result.valueOf(question)!.toDouble(),
      ];
      final mean = _mean(values);
      if (mean != null) meansByQuestion[question.id] = mean;
    }

    // Sólo las sesiones con encuesta entran en las métricas térmicas, para que
    // la temperatura media y la satisfacción media describan exactamente las
    // mismas noches. Mezclarlas haría imposible cruzarlas.
    final completedIds = results.map((r) => r.sessionId).toSet();
    final completed = sessions
        .where((s) => completedIds.contains(s.id))
        .toList();

    return GuardStatistics(
      guard: guard,
      sessionCount: sessions.length,
      completedCount: completed.length,
      meanByQuestion: Map<String, double>.unmodifiable(meansByQuestion),
      meanScore: _mean(meansByQuestion.values.toList()),
      meanCelsius: _mean([
        for (final session in completed)
          if (session.metrics.sampleCount > 0) session.metrics.averageCelsius,
      ]),
      meanOptimalRatio: _mean([
        for (final session in completed)
          if (session.metrics.sampleCount > 0)
            session.metrics.timeInOptimalRatio,
      ]),
      recordedTime: sessions.fold(
        Duration.zero,
        (total, session) => total + session.metrics.totalDuration,
      ),
    );
  }

  /// Media de este guardia en un ítem. `null` si no lo contestó.
  double? meanFor(SurveyQuestion question) => meanByQuestion[question.id];

  bool get hasSurvey => completedCount > 0 && meanByQuestion.isNotEmpty;
}

/// Media aritmética. `null` sobre una lista vacía, nunca 0: en una escala que
/// empieza en 1, un 0 es un valor imposible que al propagarse hacia arriba
/// hundiría los promedios del estudio sin que nada lo delate.
double? _mean(List<double> values) {
  if (values.isEmpty) return null;
  var sum = 0.0;
  for (final value in values) {
    sum += value;
  }
  return sum / values.length;
}

/// Desviación estándar muestral, con divisor `n − 1` (corrección de Bessel).
double? _sampleStandardDeviation(List<double> values) {
  if (values.length < 2) return null;

  final mean = _mean(values)!;
  var sumOfSquares = 0.0;
  for (final value in values) {
    final deviation = value - mean;
    sumOfSquares += deviation * deviation;
  }
  return math.sqrt(sumOfSquares / (values.length - 1));
}
