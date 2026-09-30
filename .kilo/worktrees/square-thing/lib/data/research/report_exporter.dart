import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/constants/app_strings.dart';
import '../../domain/entities/research/guard_profile.dart';
import '../../domain/entities/research/test_session.dart';
import '../../domain/entities/thermal_sample.dart';
import 'csv_report.dart';

/// Resultado de una exportación: qué ficheros se escribieron y dónde.
class ExportedReport {
  final File guardsFile;
  final File sessionsFile;
  final File samplesFile;
  final int guardCount;
  final int sessionCount;
  final int sampleCount;

  const ExportedReport({
    required this.guardsFile,
    required this.sessionsFile,
    required this.samplesFile,
    required this.guardCount,
    required this.sessionCount,
    required this.sampleCount,
  });

  /// En el orden en que se leen: maestra, hechos, detalle.
  List<File> get files => [guardsFile, sessionsFile, samplesFile];
}

/// Escribe los CSV del estudio y los entrega al sistema para compartirlos.
///
/// Se apoya en la hoja de compartición del sistema en lugar de escribir en
/// `Descargas`: el guardia devuelve el teléfono y la investigadora exporta
/// desde donde esté, sin cable y sin pedir permisos de almacenamiento (que en
/// Android 13+ ya no se conceden para escribir fuera del ámbito de la app).
class ReportExporter {
  const ReportExporter();

  /// Escribe los dos CSV en el directorio temporal de la app.
  ///
  /// [samplesOf] se inyecta en lugar de recibir las muestras ya cargadas para
  /// no tener las ocho series en memoria a la vez.
  Future<ExportedReport> write({
    required List<TestSession> sessions,
    required Future<List<ThermalSample>> Function(String sessionId) samplesOf,
    List<GuardProfile> guards = const [],
    CsvDialect dialect = CsvDialect.spanishExcel,
    DateTime? now,
  }) async {
    final stamp = _stamp(now ?? DateTime.now());
    final dir = await getTemporaryDirectory();

    final entries = <SessionWithSamples>[];
    var sampleCount = 0;
    for (final session in sessions) {
      final samples = await samplesOf(session.id);
      sampleCount += samples.length;
      entries.add((session: session, samples: samples));
    }

    // El sello va en los tres nombres y es el mismo para los tres: así se ve a
    // simple vista qué ficheros salieron de la misma extracción. Una tesis se
    // exporta muchas veces durante el campo, y dos juegos mezclados en la
    // carpeta de descargas se cruzan mal sin que nadie lo note.
    // El prefijo sale de `AppStrings` y no escrito aquí: el nombre del
    // producto ya cambió una vez a mitad del proyecto, y estos tres ficheros
    // son justo los que nadie se acuerda de renombrar.
    const prefix = AppStrings.exportPrefix;
    final guardsFile = File('${dir.path}/${prefix}_guardias_$stamp.csv');
    final sessionsFile = File('${dir.path}/${prefix}_sesiones_$stamp.csv');
    final samplesFile = File('${dir.path}/${prefix}_muestras_$stamp.csv');

    await guardsFile.writeAsString(
      ResearchReport.guardsCsv(guards, dialect: dialect),
      flush: true,
    );
    await sessionsFile.writeAsString(
      ResearchReport.sessionsCsv(sessions, guards: guards, dialect: dialect),
      flush: true,
    );
    await samplesFile.writeAsString(
      ResearchReport.samplesCsv(entries, dialect: dialect),
      flush: true,
    );

    return ExportedReport(
      guardsFile: guardsFile,
      sessionsFile: sessionsFile,
      samplesFile: samplesFile,
      guardCount: guards.length,
      sessionCount: sessions.length,
      sampleCount: sampleCount,
    );
  }

  /// Escribe y abre la hoja de compartición con los dos ficheros adjuntos.
  Future<ExportedReport> share({
    required List<TestSession> sessions,
    required Future<List<ThermalSample>> Function(String sessionId) samplesOf,
    List<GuardProfile> guards = const [],
    CsvDialect dialect = CsvDialect.spanishExcel,
    DateTime? now,
  }) async {
    final report = await write(
      sessions: sessions,
      samplesOf: samplesOf,
      guards: guards,
      dialect: dialect,
      now: now,
    );

    final completed = sessions.where((s) => s.isComplete).length;

    await SharePlus.instance.share(
      ShareParams(
        files: report.files.map((f) => XFile(f.path)).toList(),
        subject: '${AppStrings.appName} · reporte de pruebas de campo',
        text:
            'Reporte del estudio de campo de la chompa calefactable.\n'
            '${report.guardCount} guardias, ${report.sessionCount} sesiones '
            '($completed completadas), ${report.sampleCount} muestras de '
            'temperatura.\n\n'
            '${AppStrings.exportPrefix}_guardias: una fila por participante.\n'
            '${AppStrings.exportPrefix}_sesiones: una fila por turno, con '
            'id_guardia para cruzarla.\n'
            '${AppStrings.exportPrefix}_muestras: una fila por lectura.',
      ),
    );

    return report;
  }

  /// `yyyyMMdd-HHmm`. Ordena bien en cualquier gestor de ficheros y evita que
  /// dos exportaciones del mismo día se pisen.
  static String _stamp(DateTime value) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${value.year}${two(value.month)}${two(value.day)}'
        '-${two(value.hour)}${two(value.minute)}';
  }
}
