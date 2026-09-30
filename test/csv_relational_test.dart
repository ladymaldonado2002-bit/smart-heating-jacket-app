import 'dart:io';

import 'package:chompa_app/core/constants/app_strings.dart';
import 'package:chompa_app/data/research/csv_report.dart';
import 'package:chompa_app/data/research/report_exporter.dart';
import 'package:chompa_app/domain/entities/research/guard_profile.dart';
import 'package:chompa_app/domain/entities/research/participant.dart';
import 'package:chompa_app/domain/entities/research/survey.dart';
import 'package:chompa_app/domain/entities/research/test_session.dart';
import 'package:chompa_app/domain/entities/research/thermal_metrics.dart';
import 'package:chompa_app/domain/entities/thermal_sample.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

/// Exportación relacional: tres ficheros que se pueden volver a unir.
///
/// La prueba que importa no es que el CSV se escriba, sino que **se pueda
/// deshacer el join**: que cada `id_guardia` de `sesiones.csv` exista en
/// `guardias.csv`. Si esa relación se rompe, el fichero sigue abriéndose en
/// Excel y el error sólo aparece semanas después, al intentar agrupar.
void main() {
  final start = DateTime(2026, 9, 18, 19);

  GuardProfile guard(
    String code,
    String name, {
    GuardShift shift = GuardShift.noche,
  }) => GuardProfile(
    id: 'g_$code',
    code: code,
    fullName: name,
    shift: shift,
    enrolledAt: DateTime(2026, 9, 1),
  );

  TestSession session(String code, {String id = 's1'}) => TestSession(
    id: id,
    guardId: 'g_$code',
    participant: Participant(
      code: code,
      fullName: 'Guardia $code',
      shiftDate: DateTime(2026, 9, 18),
      shiftStart: const ClockTime(19, 0),
    ),
    startedAt: start,
    endedAt: start.add(const Duration(hours: 11)),
    status: SessionStatus.completada,
    metrics: ThermalMetrics.empty,
    survey: SurveyResponse(
      answers: const {
        'confort_termico': 4,
        'usabilidad': 5,
        'comodidad': 3,
        'seguridad': 4,
      },
      submittedAt: start,
    ),
    appVersion: '1.0.0',
  );

  List<String> cells(String csv, int row) =>
      csv.split('\r\n')[row].replaceFirst('\u{FEFF}', '').split(';');

  group('guardias.csv', () {
    test('lleva id, código y turno habitual', () {
      final csv = ResearchReport.guardsCsv([
        guard('G1', 'Juan Pérez'),
        guard('G2', 'Ana Luna', shift: GuardShift.madrugada),
      ]);

      final headers = cells(csv, 0);
      expect(headers.first, 'id_guardia');
      expect(headers, contains('turno_habitual'));

      expect(cells(csv, 1)[headers.indexOf('id_guardia')], 'g_G1');
      expect(cells(csv, 1)[headers.indexOf('turno_habitual')], 'Noche');
      expect(cells(csv, 2)[headers.indexOf('turno_habitual')], 'Madrugada');

      // BOM y punto y coma, igual que el resto del reporte.
      expect(csv.codeUnitAt(0), 0xFEFF);
    });

    test('sin guardias emite sólo la cabecera', () {
      final csv = ResearchReport.guardsCsv(const []);
      expect(csv.split('\r\n').where((line) => line.isNotEmpty), hasLength(1));
    });
  });

  group('sesiones.csv', () {
    test('la clave foránea apunta a una fila real de guardias.csv', () {
      final guards = [guard('G1', 'Juan Pérez'), guard('G2', 'Ana Luna')];
      final sessions = [session('G1'), session('G2', id: 's2')];

      final guardsCsv = ResearchReport.guardsCsv(guards);
      final sessionsCsv = ResearchReport.sessionsCsv(
        sessions,
        guards: guards,
      );

      final guardHeaders = cells(guardsCsv, 0);
      final knownIds = {
        for (var row = 1; row < guards.length + 1; row++)
          cells(guardsCsv, row)[guardHeaders.indexOf('id_guardia')],
      };

      final sessionHeaders = cells(sessionsCsv, 0);
      final foreignKeyColumn = sessionHeaders.indexOf('id_guardia');
      expect(foreignKeyColumn, greaterThanOrEqualTo(0));

      for (var row = 1; row <= sessions.length; row++) {
        expect(knownIds, contains(cells(sessionsCsv, row)[foreignKeyColumn]));
      }
    });

    test('resuelve el turno habitual de cada sesión', () {
      final guards = [
        guard('G1', 'Juan Pérez'),
        guard('G2', 'Ana Luna', shift: GuardShift.madrugada),
      ];
      final csv = ResearchReport.sessionsCsv(
        [session('G1'), session('G2', id: 's2')],
        guards: guards,
      );

      final headers = cells(csv, 0);
      final column = headers.indexOf('turno_habitual');
      expect(cells(csv, 1)[column], 'Noche');
      expect(cells(csv, 2)[column], 'Madrugada');
    });

    test('un guardia que ya no está en el registro deja la celda vacía', () {
      // Preferible a inventar un turno: en una hoja, el hueco se ve y una
      // etiqueta falsa no.
      final csv = ResearchReport.sessionsCsv([session('G9')], guards: const []);

      final headers = cells(csv, 0);
      expect(cells(csv, 1)[headers.indexOf('turno_habitual')], '');
      expect(cells(csv, 1)[headers.indexOf('id_guardia')], 'g_G9');
    });

    test('todas las filas tienen tantas columnas como la cabecera', () {
      final guards = [guard('G1', 'Juan Pérez')];
      final csv = ResearchReport.sessionsCsv([session('G1')], guards: guards);
      final lines = csv.split('\r\n').where((line) => line.isNotEmpty).toList();

      final expected = cells(csv, 0).length;
      for (var row = 0; row < lines.length; row++) {
        expect(cells(csv, row), hasLength(expected));
      }
    });
  });

  group('ReportExporter', () {
    late Directory temp;

    setUp(() async {
      temp = await Directory.systemTemp.createTemp('thermojacket_export_');
      PathProviderPlatform.instance = _FakePathProvider(temp);
    });

    tearDown(() async {
      if (await temp.exists()) await temp.delete(recursive: true);
    });

    test('escribe los tres ficheros con el mismo sello de tiempo', () async {
      final report = await const ReportExporter().write(
        sessions: [session('G1')],
        guards: [guard('G1', 'Juan Pérez')],
        samplesOf: (_) async => <ThermalSample>[
          ThermalSample(timestamp: start, celsius: 31, isLive: true),
        ],
        now: DateTime(2026, 9, 19, 6, 42),
      );

      expect(report.files, hasLength(3));
      for (final file in report.files) {
        expect(await file.exists(), isTrue);
        // Mismo sello en los tres: se ve de un vistazo que salieron juntos.
        expect(file.path, contains('20260919-0642'));
      }

      expect(report.guardsFile.path, contains('${AppStrings.exportPrefix}_guardias'));
      expect(report.sessionsFile.path, contains('${AppStrings.exportPrefix}_sesiones'));
      expect(report.samplesFile.path, contains('${AppStrings.exportPrefix}_muestras'));
      expect(report.guardCount, 1);
      expect(report.sessionCount, 1);
      expect(report.sampleCount, 1);
    });

    test('dos extracciones en minutos distintos no se pisan', () async {
      final exporter = const ReportExporter();
      final first = await exporter.write(
        sessions: [session('G1')],
        guards: [guard('G1', 'Juan Pérez')],
        samplesOf: (_) async => const <ThermalSample>[],
        now: DateTime(2026, 9, 19, 6, 42),
      );
      final second = await exporter.write(
        sessions: [session('G1')],
        guards: [guard('G1', 'Juan Pérez')],
        samplesOf: (_) async => const <ThermalSample>[],
        now: DateTime(2026, 9, 19, 7, 15),
      );

      expect(first.sessionsFile.path, isNot(second.sessionsFile.path));
      expect(await first.sessionsFile.exists(), isTrue);
      expect(await second.sessionsFile.exists(), isTrue);
    });
  });
}

/// `path_provider` sin plataforma detrás: devuelve un directorio temporal real.
class _FakePathProvider extends PathProviderPlatform
    with MockPlatformInterfaceMixin {
  _FakePathProvider(this.directory);

  final Directory directory;

  @override
  Future<String?> getTemporaryPath() async => directory.path;

  @override
  Future<String?> getApplicationDocumentsPath() async => directory.path;
}
