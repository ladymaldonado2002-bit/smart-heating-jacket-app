import 'package:flutter/foundation.dart';

/// Un ítem del cuestionario de satisfacción.
///
/// El catálogo completo está en [SurveyCatalog]. Cada ítem declara a qué
/// característica de la ISO/IEC 25010 responde, porque en la defensa la
/// pregunta no va a ser "¿qué preguntaste?" sino "¿por qué esa pregunta mide
/// lo que dices que mide?".
@immutable
class SurveyQuestion {
  /// Clave estable. Es el nombre de la columna en el CSV, así que **no se
  /// cambia** una vez que hay sesiones guardadas: si cambia, las respuestas
  /// viejas dejan de cuadrar con las nuevas.
  final String id;

  /// Característica / subcaracterística de la ISO/IEC 25010 evaluada.
  final String isoCharacteristic;

  /// Rótulo corto para tarjetas y encabezados.
  final String dimension;

  /// Enunciado tal y como lo lee el guardia.
  final String prompt;

  /// Aclaración breve bajo el enunciado. De noche, con sueño y de pie, una
  /// pregunta abstracta se responde al azar; esta línea la aterriza.
  final String helper;

  /// Las cinco anclas de la escala Likert, de 1 (peor) a 5 (mejor).
  ///
  /// Son propias de cada ítem en lugar de un único juego genérico
  /// "Muy insatisfecho…Muy satisfecho": preguntar por facilidad de uso y
  /// responder en términos de satisfacción obliga al participante a traducir
  /// mentalmente, y esa traducción es varianza que no se puede analizar.
  final List<String> anchors;

  const SurveyQuestion({
    required this.id,
    required this.isoCharacteristic,
    required this.dimension,
    required this.prompt,
    required this.helper,
    required this.anchors,
  });

  /// Ancla correspondiente a un valor 1..5.
  String anchorFor(int value) => anchors[(value - 1).clamp(0, 4)];
}

/// Los cuatro ítems del instrumento, en el orden en que se presentan.
///
/// Orden deliberado: se empieza por lo que el guardia acaba de vivir (el calor)
/// y se termina por el juicio más reflexivo (seguridad). Preguntar primero por
/// seguridad sesga el resto de las respuestas hacia la prudencia.
class SurveyCatalog {
  const SurveyCatalog._();

  /// Escala de 5 puntos. Se elige 5 y no 7 porque se responde de pie, a oscuras
  /// y con guantes: cada punto adicional es un blanco táctil más pequeño.
  static const int scalePoints = 5;

  static const SurveyQuestion confortTermico = SurveyQuestion(
    id: 'confort_termico',
    isoCharacteristic: 'Adecuación funcional · Completitud funcional',
    dimension: 'Confort térmico',
    prompt: '¿Cómo califica el nivel de calor que generó la chompa durante la '
        'noche?',
    helper: 'Piense en toda la jornada, no sólo en el momento más frío.',
    anchors: [
      'Muy insuficiente',
      'Insuficiente',
      'Aceptable',
      'Bueno',
      'Muy bueno',
    ],
  );

  static const SurveyQuestion usabilidad = SurveyQuestion(
    id: 'usabilidad',
    isoCharacteristic: 'Usabilidad · Operabilidad',
    dimension: 'Usabilidad de la app',
    prompt: '¿Qué tan fácil le resultó usar esta aplicación para controlar la '
        'temperatura?',
    helper: 'Conectar la chompa, encenderla y cambiar el nivel de calor.',
    anchors: [
      'Muy difícil',
      'Difícil',
      'Ni fácil ni difícil',
      'Fácil',
      'Muy fácil',
    ],
  );

  static const SurveyQuestion comodidad = SurveyQuestion(
    id: 'comodidad',
    isoCharacteristic: 'Usabilidad · Comodidad de uso',
    // Enunciado en positivo a propósito. La pregunta de origen era "¿la prenda
    // limitó sus movimientos?", que puntúa al revés que las otras tres: un 5
    // ahí sería el peor resultado. Mezclar polaridades dentro de una misma
    // escala es la causa más común de respuestas invertidas por error, y
    // obligaría a re-codificar la columna antes de promediar. Aquí todos los
    // ítems comparten dirección: 5 siempre es el mejor resultado.
    dimension: 'Comodidad de la prenda',
    prompt: '¿Cuánta libertad de movimiento le permitió la prenda durante el '
        'trabajo?',
    helper: 'Caminar, subir escaleras, girar el torso, usar la radio.',
    anchors: [
      'Me limitó mucho',
      'Me limitó bastante',
      'Me limitó algo',
      'Casi no me limitó',
      'No me limitó nada',
    ],
  );

  static const SurveyQuestion seguridad = SurveyQuestion(
    id: 'seguridad',
    isoCharacteristic: 'Seguridad · Ausencia de riesgo para el usuario',
    dimension: 'Seguridad percibida',
    prompt: '¿Qué tan seguro se sintió usando el sistema calefactable?',
    helper: 'Calor excesivo, cables, batería, olores o molestias en la piel.',
    anchors: [
      'Nada seguro',
      'Poco seguro',
      'Indiferente',
      'Seguro',
      'Muy seguro',
    ],
  );

  static const List<SurveyQuestion> questions = [
    confortTermico,
    usabilidad,
    comodidad,
    seguridad,
  ];

  static SurveyQuestion byId(String id) =>
      questions.firstWhere((q) => q.id == id);
}

/// Las respuestas de un guardia al cierre de su turno.
@immutable
class SurveyResponse {
  /// `id` del ítem → valor 1..5.
  final Map<String, int> answers;

  /// Observación abierta, opcional.
  ///
  /// No es decorativa: en una muestra de ocho personas el dato cualitativo es
  /// lo que explica un promedio raro, y cuesta un campo de texto.
  final String? comment;

  final DateTime submittedAt;

  const SurveyResponse({
    required this.answers,
    required this.submittedAt,
    this.comment,
  });

  /// `true` cuando los cuatro ítems obligatorios están contestados.
  bool get isComplete =>
      SurveyCatalog.questions.every((q) => answers.containsKey(q.id));

  int? valueOf(SurveyQuestion question) => answers[question.id];

  /// Promedio de los ítems contestados, en la escala 1..5.
  ///
  /// Todos los ítems apuntan en la misma dirección (5 = mejor), así que el
  /// promedio es interpretable sin re-codificar nada. Ver la nota de
  /// polaridad en [SurveyCatalog.comodidad].
  double get averageScore {
    if (answers.isEmpty) return 0;
    final total = answers.values.reduce((a, b) => a + b);
    return total / answers.length;
  }

  SurveyResponse copyWith({
    Map<String, int>? answers,
    String? comment,
    DateTime? submittedAt,
  }) => SurveyResponse(
    answers: answers ?? this.answers,
    comment: comment ?? this.comment,
    submittedAt: submittedAt ?? this.submittedAt,
  );

  Map<String, dynamic> toJson() => {
    'answers': answers,
    'comment': comment,
    'at': submittedAt.millisecondsSinceEpoch,
  };

  factory SurveyResponse.fromJson(Map<String, dynamic> json) => SurveyResponse(
    answers: Map<String, int>.from(json['answers'] as Map),
    comment: json['comment'] as String?,
    submittedAt: DateTime.fromMillisecondsSinceEpoch(json['at'] as int),
  );
}
