import '../../domain/entities/research/guard_profile.dart';
import '../../domain/entities/research/survey.dart';
import '../../domain/entities/research/test_session.dart';
import '../../domain/entities/thermal_sample.dart';

/// Convenciones del CSV generado.
///
/// Existe porque "exportar a CSV" no es una sola cosa: Excel en un Windows con
/// configuración regional española espera `;` como separador de columnas y `,`
/// como separador decimal, y un fichero con `,` y `.` le llega todo apilado en
/// una sola columna. Como el reporte lo va a abrir la investigadora en su
/// portátil, el valor por defecto es [spanishExcel]; [international] queda para
/// SPSS, R o Python, que esperan lo contrario.
class CsvDialect {
  final String delimiter;
  final String decimalSeparator;

  /// Marca de orden de bytes UTF-8 al inicio del fichero.
  ///
  /// Sin ella, Excel abre el CSV en la codificación del sistema y los nombres
  /// con tilde salen como `Pï¿½rez`. Son tres bytes y ahorran explicar un
  /// "importar datos" por teléfono.
  final bool withBom;

  const CsvDialect({
    required this.delimiter,
    required this.decimalSeparator,
    required this.withBom,
  });

  static const spanishExcel = CsvDialect(
    delimiter: ';',
    decimalSeparator: ',',
    withBom: true,
  );

  static const international = CsvDialect(
    delimiter: ',',
    decimalSeparator: '.',
    withBom: false,
  );

  String get label => delimiter == ';'
      ? 'Excel en español (; y decimales con coma)'
      : 'Internacional (, y decimales con punto)';
}

/// Una sesión junto a su serie de muestras, para el reporte largo.
typedef SessionWithSamples = ({
  TestSession session,
  List<ThermalSample> samples,
});

/// Generación de los CSV del estudio.
///
/// Es código puro: recibe entidades y devuelve texto, sin tocar disco ni
/// plugins. Eso lo hace verificable en una prueba unitaria, que es lo mínimo
/// exigible a lo único que va a leer el tribunal.
///
/// Se emiten **tres** ficheros en lugar de uno, uno por tabla del modelo:
///
///   * `guardias.csv` — una fila por participante inscrito. Es la tabla maestra:
///     `id_guardia`, código, nombre y turno habitual.
///   * `sesiones.csv` — una fila por turno, formato ancho. Lleva `id_guardia`
///     como clave foránea, las métricas térmicas y las cuatro respuestas.
///   * `muestras.csv` — una fila por lectura, formato largo. Es la que alimenta
///     las curvas de temperatura de la noche.
///
/// Mezclarlos obligaría a repetir el perfil del guardia 2.900 veces o a dejar
/// celdas vacías, y en ambos casos la hoja deja de ser tabulable. Con las tres
/// por separado, en Excel se cruzan con un `BUSCARV` sobre `id_guardia` y en
/// SPSS o R con un `merge` — que es exactamente lo que se espera de un juego de
/// datos relacional.
class ResearchReport {
  const ResearchReport._();

  /// BOM UTF-8. Se escribe como escape y no como carácter literal para que sea
  /// visible en el código: un BOM pegado en el fuente es invisible y cualquier
  /// formateador se lo puede llevar por delante sin que nadie lo note.
  static const String _bom = '\u{FEFF}';

  static const List<String> _guardHeaders = [
    'id_guardia',
    'codigo_participante',
    'nombre_participante',
    'turno_habitual',
    'horario_turno',
    'fecha_alta',
    'archivado',
    'notas',
  ];

  static const List<String> _sessionHeaders = [
    'id_sesion',
    // Clave foránea. Va en segunda posición, pegada al id de la sesión, porque
    // es la columna por la que se va a agrupar y ordenar en la hoja.
    'id_guardia',
    'codigo_participante',
    'nombre_participante',
    // Turno habitual del guardia, repetido aquí a propósito: permite filtrar
    // "noche vs. madrugada" sobre la hoja de sesiones sin tener que cruzarla
    // antes con la de guardias, que es la comparación que más se va a hacer.
    'turno_habitual',
    'fecha_prueba',
    'hora_inicio_turno_declarada',
    'inicio_registro',
    'fin_registro',
    'duracion_min',
    'temp_promedio_c',
    'temp_min_c',
    'temp_max_c',
    'pct_tiempo_rango_optimo',
    'min_hasta_rango_optimo',
    'muestras',
    'datos_de_sensor_real',
    'estado_sesion',
  ];

  static const List<String> _sampleHeaders = [
    'id_sesion',
    'codigo_participante',
    'fecha_hora',
    'minuto_relativo',
    'temperatura_c',
    'origen_lectura',
  ];

  /// Tabla maestra: una fila por guardia inscrito.
  static String guardsCsv(
    List<GuardProfile> guards, {
    CsvDialect dialect = CsvDialect.spanishExcel,
  }) {
    final rows = <List<String>>[_guardHeaders];

    for (final guard in guards) {
      rows.add(<String>[
        guard.id,
        guard.code,
        guard.fullName,
        guard.shift.label,
        guard.shift.scheduleLabel,
        _date(guard.enrolledAt),
        guard.isArchived ? 'si' : 'no',
        guard.notes ?? '',
      ]);
    }

    return _render(rows, dialect);
  }

  /// Reporte ancho: una fila por sesión.
  ///
  /// [guards] permite resolver el turno habitual de cada sesión. Se pasa la
  /// lista entera en lugar de un mapa ya construido para que quien llama no
  /// tenga que saber por qué clave se indexa; con 30 perfiles el coste de
  /// montarlo aquí es irrelevante.
  static String sessionsCsv(
    List<TestSession> sessions, {
    List<GuardProfile> guards = const [],
    CsvDialect dialect = CsvDialect.spanishExcel,
  }) {
    final shiftById = {for (final guard in guards) guard.id: guard.shift};
    final headers = <String>[
      ..._sessionHeaders,
      for (final question in SurveyCatalog.questions) question.id,
      'puntaje_promedio_encuesta',
      'comentario',
      'version_app',
      // Las etiquetas van al final: las herramientas estadísticas trabajan con
      // las columnas numéricas y estas sólo sirven para leer el anexo a ojo.
      for (final question in SurveyCatalog.questions) '${question.id}_etiqueta',
    ];

    final rows = <List<String>>[headers];

    for (final session in sessions) {
      final metrics = session.metrics;
      final survey = session.survey;
      final participant = session.participant;

      rows.add(<String>[
        session.id,
        session.guardId,
        participant.code,
        participant.fullName,
        // Una sesión cuyo guardia ya no está en el registro deja la celda
        // vacía en lugar de inventar un turno: en una hoja de datos, el hueco
        // se ve y una etiqueta falsa no.
        shiftById[session.guardId]?.label ?? '',
        participant.shiftDateIso,
        participant.shiftStart.format(),
        _dateTime(session.startedAt),
        session.endedAt == null ? '' : _dateTime(session.endedAt!),
        _number(metrics.totalDuration.inSeconds / 60, dialect, 1),
        _number(metrics.averageCelsius, dialect, 2),
        _number(metrics.minCelsius, dialect, 2),
        _number(metrics.maxCelsius, dialect, 2),
        _number(metrics.timeInOptimalRatio * 100, dialect, 1),
        metrics.timeToOptimal == null
            ? ''
            : _number(metrics.timeToOptimal!.inSeconds / 60, dialect, 1),
        '${metrics.sampleCount}',
        metrics.hasLiveData ? 'si' : 'no',
        session.status.label,
        for (final question in SurveyCatalog.questions)
          '${survey?.valueOf(question) ?? ''}',
        survey == null ? '' : _number(survey.averageScore, dialect, 2),
        survey?.comment ?? '',
        session.appVersion,
        for (final question in SurveyCatalog.questions)
          _anchorOf(survey, question),
      ]);
    }

    return _render(rows, dialect);
  }

  /// Reporte largo: una fila por muestra.
  static String samplesCsv(
    List<SessionWithSamples> entries, {
    CsvDialect dialect = CsvDialect.spanishExcel,
  }) {
    final rows = <List<String>>[_sampleHeaders];

    for (final entry in entries) {
      if (entry.samples.isEmpty) continue;

      // El minuto relativo se mide contra la primera muestra de la sesión y no
      // contra `startedAt`: así todas las curvas arrancan en 0 y se pueden
      // superponer aunque los ocho guardias empezaran a horas distintas.
      final origin = entry.samples.first.timestamp;

      for (final sample in entry.samples) {
        rows.add(<String>[
          entry.session.id,
          entry.session.participant.code,
          _dateTime(sample.timestamp),
          _number(
            sample.timestamp.difference(origin).inSeconds / 60,
            dialect,
            2,
          ),
          _number(sample.celsius, dialect, 2),
          sample.isLive ? 'sensor' : 'sin_enlace',
        ]);
      }
    }

    return _render(rows, dialect);
  }

  static String _anchorOf(SurveyResponse? survey, SurveyQuestion question) {
    final value = survey?.valueOf(question);
    return value == null ? '' : question.anchorFor(value);
  }

  static String _render(List<List<String>> rows, CsvDialect dialect) {
    final body = rows
        .map(
          (row) => row
              .map((cell) => _escape(cell, dialect))
              .join(dialect.delimiter),
        )
        // CRLF: es lo que exige el RFC 4180 y lo que Excel espera.
        .join('\r\n');

    return '${dialect.withBom ? _bom : ''}$body\r\n';
  }

  static String _escape(String value, CsvDialect dialect) {
    final needsQuotes =
        value.contains(dialect.delimiter) ||
        value.contains('"') ||
        value.contains('\n') ||
        value.contains('\r');

    if (!needsQuotes) return value;
    return '"${value.replaceAll('"', '""')}"';
  }

  static String _number(double value, CsvDialect dialect, int decimals) =>
      value.toStringAsFixed(decimals).replaceAll('.', dialect.decimalSeparator);

  /// `yyyy-MM-dd HH:mm:ss`, hora local. Excel lo reconoce como fecha-hora sin
  /// que haya que declarar el formato de la columna.
  static String _dateTime(DateTime value) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${value.year}-${two(value.month)}-${two(value.day)} '
        '${two(value.hour)}:${two(value.minute)}:${two(value.second)}';
  }

  /// `yyyy-MM-dd`, sin hora.
  static String _date(DateTime value) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${value.year}-${two(value.month)}-${two(value.day)}';
  }
}
