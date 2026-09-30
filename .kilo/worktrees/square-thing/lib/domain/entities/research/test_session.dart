import 'package:flutter/foundation.dart';

import 'guard_profile.dart';
import 'participant.dart';
import 'survey.dart';
import 'thermal_metrics.dart';

/// Punto del ciclo de vida en que está una sesión de prueba.
enum SessionStatus {
  /// Turno en curso: se están acumulando muestras.
  registrando,

  /// El guardia pulsó "Finalizar turno": falta la encuesta.
  ///
  /// Existe como estado persistido, y no sólo en memoria, porque entre pulsar
  /// el botón y contestar puede morir la app. Si se perdiera, la sesión
  /// quedaría con datos térmicos y sin encuesta, es decir, inservible.
  pendienteEncuesta,

  /// Completa: métricas + encuesta. Es la única que cuenta para la muestra.
  completada;

  String get label => switch (this) {
    SessionStatus.registrando => 'En curso',
    SessionStatus.pendienteEncuesta => 'Encuesta pendiente',
    SessionStatus.completada => 'Completada',
  };
}

/// Una jornada de prueba de un guardia: perfil + datos térmicos + encuesta.
///
/// Es la unidad de análisis de la tesis y la fila del CSV. Las muestras no
/// viajan dentro del objeto: se guardan aparte porque son miles por sesión y
/// sólo se leen al exportar. Ver `ResearchRepository`.
@immutable
class TestSession {
  /// Identificador estable de la sesión, también nombre del fichero de
  /// muestras.
  final String id;

  /// Clave foránea al [GuardProfile] dueño de la sesión.
  ///
  /// Es lo que convierte una pila de noches sueltas en un estudio de personas:
  /// dos turnos del mismo guardia comparten `guardId` aunque se registraran con
  /// semanas de diferencia, y el panel puede promediar por guardia antes de
  /// promediar por estudio. Sin esta columna, un guardia que repite pesa el
  /// doble que uno que sólo hizo una noche.
  final String guardId;

  /// Instantánea de los datos declarados esa noche. Ver [Participant].
  final Participant participant;

  /// Momento real en que arrancó el registro (no el declarado por el guardia).
  final DateTime startedAt;

  /// Momento en que se pulsó "Finalizar turno". `null` mientras está en curso.
  final DateTime? endedAt;

  final SessionStatus status;

  /// Resumen térmico congelado al cerrar el turno.
  final ThermalMetrics metrics;

  final SurveyResponse? survey;

  /// Versión de la app con la que se tomó el dato.
  ///
  /// El trabajo de campo dura semanas y la app se sigue corrigiendo; si los
  /// primeros guardias usaron una versión con otro umbral, hay que poder verlo
  /// en el reporte en lugar de descubrirlo al analizar.
  final String appVersion;

  const TestSession({
    required this.id,
    required this.guardId,
    required this.participant,
    required this.startedAt,
    required this.status,
    required this.metrics,
    required this.appVersion,
    this.endedAt,
    this.survey,
  });

  /// Duración del registro. Mientras la sesión está en curso se mide contra
  /// ahora, para que la tarjeta de turno activo cuente sola.
  Duration get elapsed => (endedAt ?? DateTime.now()).difference(startedAt);

  bool get isActive => status == SessionStatus.registrando;
  bool get isComplete => status == SessionStatus.completada;

  TestSession copyWith({
    Participant? participant,
    DateTime? endedAt,
    SessionStatus? status,
    ThermalMetrics? metrics,
    SurveyResponse? survey,
  }) => TestSession(
    id: id,
    guardId: guardId,
    participant: participant ?? this.participant,
    startedAt: startedAt,
    endedAt: endedAt ?? this.endedAt,
    status: status ?? this.status,
    metrics: metrics ?? this.metrics,
    survey: survey ?? this.survey,
    appVersion: appVersion,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'guardId': guardId,
    'participant': participant.toJson(),
    'startedAt': startedAt.millisecondsSinceEpoch,
    'endedAt': endedAt?.millisecondsSinceEpoch,
    'status': status.name,
    'metrics': metrics.toJson(),
    'survey': survey?.toJson(),
    'appVersion': appVersion,
  };

  factory TestSession.fromJson(Map<String, dynamic> json) {
    final endedAt = json['endedAt'] as int?;
    final survey = json['survey'];
    final participant = Participant.fromJson(
      Map<String, dynamic>.from(json['participant'] as Map),
    );

    return TestSession(
      id: json['id'] as String,
      // Sesión escrita por el esquema 1, anterior a `GuardProfile`: se reengancha
      // al guardia derivado de su código. El identificador es determinista (ver
      // `GuardProfile.migratedId`), así que todas las noches del mismo código
      // caen bajo el mismo guardia aunque se lean en arranques distintos.
      guardId:
          json['guardId'] as String? ??
          GuardProfile.migratedId(participant.code),
      participant: participant,
      startedAt: DateTime.fromMillisecondsSinceEpoch(json['startedAt'] as int),
      endedAt: endedAt == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(endedAt),
      status: SessionStatus.values.firstWhere(
        (s) => s.name == json['status'],
        // Una sesión de un formato anterior que no se pueda clasificar se trata
        // como pendiente, nunca como completada: es mejor que la investigadora
        // vea una encuesta que falta que un dato inventado.
        orElse: () => SessionStatus.pendienteEncuesta,
      ),
      metrics: ThermalMetrics.fromJson(
        Map<String, dynamic>.from(json['metrics'] as Map),
      ),
      survey: survey == null
          ? null
          : SurveyResponse.fromJson(Map<String, dynamic>.from(survey as Map)),
      appVersion: json['appVersion'] as String? ?? 'desconocida',
    );
  }
}
