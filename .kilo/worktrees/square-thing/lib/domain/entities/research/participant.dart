import 'package:flutter/foundation.dart';

import 'clock_time.dart';

// `ClockTime` vivía aquí y se reexporta para no romper los imports existentes.
export 'clock_time.dart';

/// Datos del guardia **tal y como se declararon en una sesión concreta**.
///
/// Con el modelo relacional en su sitio, el dueño de la identidad del guardia es
/// [GuardProfile], y la sesión lo referencia por `guardId`. Esta clase sobrevive
/// como la *instantánea* de esa noche: el nombre y el código con que se registró
/// el turno, más la fecha y la hora declaradas.
///
/// La instantánea es deliberada, no una duplicación por descuido. Si a mitad del
/// trabajo de campo se corrige el nombre de un guardia o se archiva su perfil,
/// las sesiones ya exportadas deben seguir diciendo lo que decían el día en que
/// se tomó el dato; un reporte que cambia retroactivamente no es evidencia. Los
/// agregados del panel, en cambio, se calculan siempre por `guardId`, que es lo
/// que permite juntar dos noches del mismo guardia. Ver [StudyStatistics].
@immutable
class Participant {
  /// Código anónimo del estudio (`G1`…`G8`).
  ///
  /// Es lo que se publica en la tesis. El nombre se guarda para poder
  /// contactar al participante durante el trabajo de campo y para que la
  /// investigadora sepa a quién le falta el turno, pero los resultados se
  /// tabulan por código.
  final String code;

  final String fullName;

  /// Día de la prueba, normalizado a medianoche local.
  final DateTime shiftDate;

  /// Hora declarada de inicio del turno nocturno.
  final ClockTime shiftStart;

  const Participant({
    required this.code,
    required this.fullName,
    required this.shiftDate,
    required this.shiftStart,
  });

  /// Fecha y hora declaradas del inicio del turno, combinadas.
  ///
  /// Sirve para medir el desfase entre lo que el guardia declara y el momento
  /// en que realmente arrancó el registro: si registra a las 21:40 un turno que
  /// dice empezar a las 19:00, la sesión cubre parte de la noche, no toda.
  DateTime get declaredStartAt => DateTime(
    shiftDate.year,
    shiftDate.month,
    shiftDate.day,
    shiftStart.hour,
    shiftStart.minute,
  );

  /// `yyyy-MM-dd`. Formato ISO a propósito: ordena alfabéticamente igual que
  /// cronológicamente, lo que hace que el CSV se ordene bien en Excel sin
  /// tener que declarar el tipo de la columna.
  String get shiftDateIso =>
      '${shiftDate.year.toString().padLeft(4, '0')}-'
      '${shiftDate.month.toString().padLeft(2, '0')}-'
      '${shiftDate.day.toString().padLeft(2, '0')}';

  /// Etiqueta corta para listas: `G3 · Juan Pérez`.
  String get shortLabel => '$code · $fullName';

  Map<String, dynamic> toJson() => {
    'code': code,
    'name': fullName,
    'date': shiftDate.millisecondsSinceEpoch,
    'start': shiftStart.toJson(),
  };

  factory Participant.fromJson(Map<String, dynamic> json) => Participant(
    code: json['code'] as String,
    fullName: json['name'] as String,
    shiftDate: DateTime.fromMillisecondsSinceEpoch(json['date'] as int),
    shiftStart: ClockTime.fromJson(
      Map<String, dynamic>.from(json['start'] as Map),
    ),
  );

  /// Quita la hora de un `DateTime` para poder comparar días.
  static DateTime dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);
}
