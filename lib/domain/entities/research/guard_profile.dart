import 'package:flutter/foundation.dart';

import 'clock_time.dart';

/// Turno habitual del guardia en la empresa.
///
/// Es un atributo de la **persona**, no de la sesión: describe el horario que
/// cubre normalmente. La hora concreta de cada noche se sigue declarando en la
/// sesión, porque un guardia de turno noche puede entrar a las 19:00 un día y a
/// las 21:30 otro, y esa diferencia explica por qué una curva térmica arranca
/// más tarde que otra.
///
/// [defaultStart] existe para precargar el formulario: en la mayoría de los
/// registros el guardia no tendrá que tocar el selector de hora.
enum GuardShift {
  tarde('Tarde', '14:00 – 22:00', ClockTime(14, 0)),
  noche('Noche', '19:00 – 07:00', ClockTime(19, 0)),
  madrugada('Madrugada', '22:00 – 06:00', ClockTime(22, 0)),
  rotativo('Rotativo', 'Cambia cada semana', ClockTime(19, 0));

  const GuardShift(this.label, this.scheduleLabel, this.defaultStart);

  final String label;

  /// Franja horaria, para mostrarla bajo el nombre en la lista de selección.
  final String scheduleLabel;

  /// Hora con la que se precarga el registro de turno.
  final ClockTime defaultStart;

  /// Lee un turno guardado. Un valor desconocido —porque se renombró la
  /// constante o el fichero viene de otra versión— cae en [rotativo], que es el
  /// único que no afirma un horario concreto y por tanto no inventa un dato.
  static GuardShift parse(String? name) => values.firstWhere(
    (shift) => shift.name == name,
    orElse: () => GuardShift.rotativo,
  );
}

/// Un guardia inscrito en el estudio.
///
/// Es la entidad raíz del modelo relacional: existe **antes** que cualquier
/// sesión y sobrevive a todas las suyas. Una [TestSession] apunta aquí por
/// `guardId`, y de ahí sale la capacidad de responder la pregunta que el modelo
/// anterior no podía —"¿cómo le fue a G3 en sus tres noches?"— porque los datos
/// del guardia viajaban copiados dentro de cada sesión, sin nada que los uniera.
///
/// ## Identidad
///
/// [id] es la clave primaria y no se muestra nunca. [code] es la clave natural
/// del estudio (`G1`…`G30`), es única y es lo que se publica en la tesis. Están
/// separados a propósito: si hay que corregir un código a mitad del campo, se
/// cambia el rótulo sin romper las sesiones que ya apuntan al `id`.
@immutable
class GuardProfile {
  /// Clave primaria, estable y opaca.
  final String id;

  /// Código anónimo del estudio (`G1`…`G30`). Único entre los guardias activos.
  final String code;

  final String fullName;

  final GuardShift shift;

  /// Alta en el estudio. Ordena la lista de selección por antigüedad.
  final DateTime enrolledAt;

  /// Notas de campo de la investigadora (puesto, sede, incidencias).
  final String? notes;

  /// Guardia que ya no participa.
  ///
  /// Se archiva en lugar de borrarse: sus sesiones siguen siendo datos válidos
  /// de la muestra y borrar el perfil las dejaría huérfanas. Archivado sólo
  /// significa que no aparece en la lista de selección de turno.
  final bool isArchived;

  const GuardProfile({
    required this.id,
    required this.code,
    required this.fullName,
    required this.shift,
    required this.enrolledAt,
    this.notes,
    this.isArchived = false,
  });

  /// Etiqueta corta para listas: `G3 · Juan Pérez`.
  String get shortLabel => '$code · $fullName';

  /// Iniciales para el avatar de la lista. Con 30 guardias, un círculo con
  /// "JP" se distingue de un vistazo mejor que una fila más de texto.
  String get initials {
    final parts = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return code;
    if (parts.length == 1) return parts.first.characters(2);
    return '${parts.first.characters(1)}${parts[1].characters(1)}';
  }

  GuardProfile copyWith({
    String? code,
    String? fullName,
    GuardShift? shift,
    String? notes,
    bool? isArchived,
  }) => GuardProfile(
    id: id,
    code: code ?? this.code,
    fullName: fullName ?? this.fullName,
    shift: shift ?? this.shift,
    enrolledAt: enrolledAt,
    notes: notes ?? this.notes,
    isArchived: isArchived ?? this.isArchived,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'code': code,
    'name': fullName,
    'shift': shift.name,
    'enrolledAt': enrolledAt.millisecondsSinceEpoch,
    'notes': notes,
    'archived': isArchived,
  };

  factory GuardProfile.fromJson(Map<String, dynamic> json) => GuardProfile(
    id: json['id'] as String,
    code: json['code'] as String,
    fullName: json['name'] as String,
    shift: GuardShift.parse(json['shift'] as String?),
    enrolledAt: DateTime.fromMillisecondsSinceEpoch(
      json['enrolledAt'] as int? ?? 0,
    ),
    notes: json['notes'] as String?,
    isArchived: json['archived'] as bool? ?? false,
  );

  /// Identificador de un guardia nuevo.
  ///
  /// Marca de tiempo más código: legible al depurar y único sin arrastrar un
  /// paquete de UUID por cuatro caracteres de entropía que aquí no hacen falta
  /// —los perfiles se crean de uno en uno, a mano y en un solo teléfono.
  static String newId(String code, {DateTime? now}) =>
      'g${(now ?? DateTime.now()).millisecondsSinceEpoch}_$code';

  /// Identificador **determinista** para el guardia reconstruido a partir de
  /// sesiones del esquema anterior, que no tenían `guardId`.
  ///
  /// Determinista y no aleatorio para que la migración sea idempotente: si se
  /// ejecuta dos veces —porque la primera se cortó a medias— la segunda vuelve
  /// a producir el mismo `id` y reengancha las sesiones en lugar de crear un
  /// guardia duplicado por cada pasada.
  static String migratedId(String code) => 'g_migrado_${normalizeCode(code)}';

  /// Forma canónica del código, para comparar sin sorpresas: `g3`, `G3` y
  /// ` G3 ` son el mismo guardia.
  static String normalizeCode(String code) => code.trim().toUpperCase();
}

extension on String {
  /// Primeros [count] caracteres en mayúscula, sin reventar si la cadena es
  /// más corta.
  String characters(int count) =>
      substring(0, count.clamp(0, length)).toUpperCase();
}
