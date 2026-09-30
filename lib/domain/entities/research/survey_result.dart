import 'package:flutter/foundation.dart';

import 'survey.dart';
import 'test_session.dart';

/// Una encuesta contestada, ya resuelta contra su sesión y su guardia.
///
/// Es la tercera tabla del modelo: `SurveyResult(session_id → ThermalSession,
/// guard_id → GuardProfile, respuestas 1..5)`. Todo lo que agrega el panel de la
/// investigadora —medias por ítem, distribución del mapa de calor, promedio por
/// guardia— se calcula sobre una lista de estos registros y de nada más.
///
/// ## Dónde vive en disco
///
/// El contenido se persiste dentro de la fila de la sesión
/// ([TestSession.survey]) y no en un fichero aparte. La relación es 1:1 y la
/// encuesta es inmutable una vez enviada, así que separarla sólo añadiría una
/// segunda escritura que puede fallar por su cuenta y dejar una encuesta
/// huérfana o una sesión sin la suya. En el esquema SQL equivalente sí es su
/// propia tabla con `session_id UNIQUE`; [fromSessions] es la costura que hace
/// que ese cambio no se note más allá del almacén.
///
/// `guardId` viaja aquí duplicado a propósito: es la clave por la que se agrupa
/// en cada cálculo, y tenerla en el registro evita rehacer el join contra las
/// sesiones dentro de cada bucle del agregador.
@immutable
class SurveyResult {
  final String sessionId;
  final String guardId;

  /// Código anónimo con el que se registró la sesión. Sólo para rotular; los
  /// agrupamientos usan [guardId].
  final String guardCode;

  final DateTime submittedAt;

  /// `id` del ítem → valor 1..5.
  final Map<String, int> answers;

  final String? comment;

  const SurveyResult({
    required this.sessionId,
    required this.guardId,
    required this.guardCode,
    required this.submittedAt,
    required this.answers,
    this.comment,
  });

  /// Extrae los registros de encuesta de una lista de sesiones.
  ///
  /// Sólo entran las sesiones **completadas**: una con la encuesta a medias es
  /// exactamente el caso que no debe contaminar un promedio. Que falten se ve en
  /// el contador de pendientes del panel, no diluido dentro de una media.
  static List<SurveyResult> fromSessions(Iterable<TestSession> sessions) => [
    for (final session in sessions)
      if (session.isComplete && session.survey != null)
        SurveyResult(
          sessionId: session.id,
          guardId: session.guardId,
          guardCode: session.participant.code,
          submittedAt: session.survey!.submittedAt,
          answers: Map<String, int>.unmodifiable(session.survey!.answers),
          comment: session.survey!.comment,
        ),
  ];

  int? valueOf(SurveyQuestion question) => answers[question.id];

  /// `true` cuando los cuatro ítems del instrumento están contestados.
  bool get isComplete =>
      SurveyCatalog.questions.every((q) => answers.containsKey(q.id));

  /// Media de los ítems contestados de esta encuesta, en la escala 1..5.
  ///
  /// `null` si no hay ninguno, que es distinto de 0: un 0 en una escala que
  /// empieza en 1 sería un dato falso, y promediado con los demás arrastraría
  /// la media del estudio hacia abajo.
  double? get meanScore {
    if (answers.isEmpty) return null;
    return answers.values.reduce((a, b) => a + b) / answers.length;
  }
}
