import 'package:flutter/foundation.dart';

/// Hora del día sin fecha, para la hora de entrada al turno.
///
/// No se usa `TimeOfDay` porque es de Material: el dominio no debe depender de
/// Flutter, y este valor viaja hasta el CSV del reporte.
///
/// Vive en su propio fichero porque lo comparten el perfil del guardia (la hora
/// habitual de su turno) y la sesión (la hora declarada de esa noche concreta).
@immutable
class ClockTime implements Comparable<ClockTime> {
  final int hour;
  final int minute;

  const ClockTime(this.hour, this.minute);

  /// `HH:mm` en 24 h. El turno de noche se anota como 19:00 o 22:30, nunca como
  /// "7 p. m.": el formato de 24 h no admite ambigüedad en una planilla.
  String format() =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  int get minutesFromMidnight => hour * 60 + minute;

  Map<String, dynamic> toJson() => {'h': hour, 'm': minute};

  factory ClockTime.fromJson(Map<String, dynamic> json) =>
      ClockTime(json['h'] as int, json['m'] as int);

  @override
  int compareTo(ClockTime other) =>
      minutesFromMidnight.compareTo(other.minutesFromMidnight);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ClockTime && other.hour == hour && other.minute == minute);

  @override
  int get hashCode => Object.hash(hour, minute);

  @override
  String toString() => format();
}
