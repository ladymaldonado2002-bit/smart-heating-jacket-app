import 'dart:io';

import 'package:chompa_app/core/theme/app_theme.dart';
import 'package:chompa_app/data/research/csv_report.dart';
import 'package:chompa_app/data/research/report_exporter.dart';
import 'package:chompa_app/domain/entities/research/study_statistics.dart';
import 'package:chompa_app/domain/entities/research/survey.dart';
import 'package:chompa_app/domain/entities/research/survey_result.dart';
import 'package:chompa_app/domain/entities/research/test_session.dart';
import 'package:chompa_app/presentation/providers/research_provider.dart';
import 'package:chompa_app/presentation/providers/settings_provider.dart';
import 'package:chompa_app/presentation/screens/research/guard_picker_screen.dart';
import 'package:chompa_app/presentation/screens/research/report_dashboard_screen.dart';
import 'package:chompa_app/presentation/widgets/research/satisfaction_heatmap.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_chompa_repository.dart';
import 'support/fake_research_store.dart';
import 'support/study_mother.dart';

/// Estrés analítico y de interfaz con 35 guardias.
///
/// El estudio está diseñado para 8 participantes y las pantallas se han mirado
/// con dos o tres. Esta prueba mete cuatro veces la muestra planificada para
/// contestar dos preguntas que el diseño previsto no contesta:
///
///   1. **¿Se desborda algo?** El mapa de calor normaliza la intensidad contra
///      el máximo global, la lista de guardias crece sin tope y la tarjeta de
///      cabecera muestra cifras de dos dígitos. Cualquiera de las tres puede
///      romper el layout en un teléfono estrecho con el texto al 130%.
///
///   2. **¿El CSV sigue cuadrando?** Con dos sesiones, un `join` roto no se
///      nota. Con cincuenta, una fila que se pierde o una celda con `;` sin
///      escapar desplaza columnas enteras y el error se descubre al tabular,
///      semanas después del trabajo de campo.
void main() {
  late MockStudy study;

  setUp(() {
    study = StudyMother.build(guardCount: 35);
  });

  // ---------------------------------------------------------------------------
  // Consistencia del propio generador. Si el molde miente, todo lo demás mide
  // otra cosa.
  // ---------------------------------------------------------------------------
  group('estudio simulado', () {
    test('genera 35 guardias con sus casos borde', () {
      expect(study.guards, hasLength(35));
      expect(study.sessions.length, greaterThan(35));
      expect(study.completedCount, greaterThan(0));
      expect(
        study.pendingCount,
        greaterThan(0),
        reason: 'hacen falta turnos sin encuesta para probar el recuento',
      );
      expect(
        study.guards.where((g) => g.isArchived), hasLength(1),
        reason: 'un archivado: fuera de la selección, dentro del reporte',
      );
      expect(
        study.guards.where(
          (g) => study.sessions.every((s) => s.guardId != g.id),
        ),
        hasLength(1),
        reason: 'un guardia inscrito y sin noche todavía',
      );
      expect(
        study.sampleCount,
        study.sessions.length * StudyMother.samplesPerSession,
      );
    });

    test('es determinista: dos generaciones son idénticas', () {
      final again = StudyMother.build(guardCount: 35);

      expect(
        [for (final s in again.sessions) s.id],
        [for (final s in study.sessions) s.id],
      );
      expect(
        [for (final s in again.sessions) s.survey?.answers.toString()],
        [for (final s in study.sessions) s.survey?.answers.toString()],
      );
    });
  });

  // ---------------------------------------------------------------------------
  // Agregación y opacidades del mapa de calor.
  // ---------------------------------------------------------------------------
  group('agregación con 35 guardias', () {
    late StudyStatistics stats;

    setUp(() {
      stats = StudyStatistics.from(
        guards: study.guards,
        sessions: study.sessions,
      );
    });

    test('ninguna sesión se pierde por el camino', () {
      expect(stats.sessionCount, study.sessions.length);
      expect(stats.completedSessionCount, study.completedCount);
      expect(stats.pendingSurveyCount, study.pendingCount);
      expect(stats.guards, hasLength(35));
    });

    test('cada guardia pesa un voto, repita turno o no', () {
      final repeaters = <String, int>{};
      for (final session in study.sessions) {
        repeaters[session.guardId] = (repeaters[session.guardId] ?? 0) + 1;
      }
      expect(
        repeaters.values.where((n) => n > 1),
        isNotEmpty,
        reason: 'sin repetidores esta comprobación no comprueba nada',
      );

      for (final item in stats.items) {
        expect(
          item.guardCount,
          lessThanOrEqualTo(35),
          reason: 'el n del ítem cuenta guardias, no respuestas',
        );
        expect(item.responseCount, greaterThanOrEqualTo(item.guardCount));
      }
    });

    test('el ítem con una respuesta omitida publica su propio n', () {
      final comodidad = stats.items.firstWhere(
        (item) => item.question.id == SurveyCatalog.comodidad.id,
      );
      final confort = stats.items.firstWhere(
        (item) => item.question.id == SurveyCatalog.confortTermico.id,
      );

      expect(
        comodidad.guardCount,
        lessThan(confort.guardCount),
        reason: 'la omisión descarta la respuesta, no la encuesta entera',
      );
      expect(comodidad.mean, isNotNull);
    });

    test('la distribución del mapa suma exactamente las respuestas', () {
      for (final item in stats.items) {
        final total = item.distribution.fold(0, (a, b) => a + b);
        expect(total, item.responseCount);
        expect(item.distribution, hasLength(SurveyCatalog.scalePoints));
      }
    });

    test('la opacidad dinámica nunca se sale del rango declarado', () {
      final maxCount = stats.maxCellCount;
      expect(maxCount, greaterThan(0));

      var sawMaximum = false;

      for (final item in stats.items) {
        for (var value = 1; value <= SurveyCatalog.scalePoints; value++) {
          final count = item.countOf(value);
          final alpha = SatisfactionHeatmap.intensityFor(count, maxCount);

          // El desbordamiento que importa aquí no es visual: un alfa fuera de
          // 0..1 revienta `Color.withValues` en tiempo de ejecución, y con 35
          // guardias los conteos son cuatro veces los previstos.
          expect(alpha, inInclusiveRange(0, 1));
          expect(alpha, lessThanOrEqualTo(SatisfactionHeatmap.maxIntensity));

          if (count == 0) {
            expect(alpha, 0);
          } else {
            expect(
              alpha,
              greaterThanOrEqualTo(SatisfactionHeatmap.minIntensity),
              reason: 'una celda con votos tiene que verse antes de leerla',
            );
          }
          if (count == maxCount) {
            sawMaximum = true;
            expect(alpha, closeTo(SatisfactionHeatmap.maxIntensity, 1e-9));
          }
        }
      }

      expect(sawMaximum, isTrue);
    });

    test('la media global sigue siendo la media de las cuatro medias', () {
      final itemMeans = [
        for (final item in stats.items)
          if (item.mean != null) item.mean!,
      ];
      final expected =
          itemMeans.reduce((a, b) => a + b) / itemMeans.length;

      expect(stats.overallMean, closeTo(expected, 1e-9));
      expect(stats.overallMean, inInclusiveRange(1, 5));
    });
  });

  // ---------------------------------------------------------------------------
  // Interfaz bajo volumen: teléfono estrecho y texto al máximo permitido.
  // ---------------------------------------------------------------------------
  group('interfaz con 35 guardias', () {
    late FakeChompaRepository chompa;
    late FakeResearchStore store;
    late SharedPreferences preferences;
    late ResearchProvider research;

    setUp(() async {
      chompa = FakeChompaRepository();
      store = FakeResearchStore();
      await study.seedInto(store);

      SharedPreferences.setMockInitialValues({});
      preferences = await SharedPreferences.getInstance();
    });

    tearDown(() async {
      research.dispose();
      await chompa.dispose();
    });

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
    }

    /// Monta una pantalla en el caso más apretado que la app admite: 320 dp de
    /// ancho —el teléfono más estrecho que sigue siendo común— y el texto al
    /// 130%, que es el tope del escalador de `main.dart`.
    Future<void> pumpTight(WidgetTester tester, Widget screen) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      research = ResearchProvider(
        chompa: chompa,
        store: store,
        sampleInterval: Duration.zero,
        flushBatch: 1,
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: research),
            ChangeNotifierProvider(
              create: (_) => SettingsProvider(preferences: preferences),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.dark,
            home: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
              child: screen,
            ),
          ),
        ),
      );

      await settle(tester);
    }

    /// Recorre una lista de arriba abajo comprobando que nada reviente al
    /// componer lo que estaba fuera de pantalla. `ListView` construye sus hijos
    /// de forma perezosa: sin arrastrar, la mitad del panel no llega a
    /// maquetarse y el desborde pasaría inadvertido.
    Future<void> scrollThrough(WidgetTester tester, Finder list) async {
      for (var i = 0; i < 12; i++) {
        await tester.drag(list, const Offset(0, -320));
        await tester.pump(const Duration(milliseconds: 120));
        expect(tester.takeException(), isNull);
      }
    }

    testWidgets('el panel de resultados no desborda a 320 dp y 130%', (
      tester,
    ) async {
      await pumpTight(tester, const ReportDashboardScreen());

      expect(find.byType(SatisfactionHeatmap), findsOneWidget);
      expect(
        find.byType(HeatRow),
        findsNWidgets(SurveyCatalog.questions.length),
      );
      expect(tester.takeException(), isNull);

      // La cifra de la celda más marcada está escrita: es lo que hace la
      // rejilla legible sin depender del color, y con 35 guardias es un número
      // de dos dígitos dentro de una celda de ~46 dp en este ancho.
      final maxCount = research.statistics.maxCellCount;
      expect(maxCount, greaterThan(9));
      expect(find.text('$maxCount'), findsWidgets);

      // Y el resto del panel —tabla de resumen y métricas térmicas— se compone
      // sin romperse al desplazarse hasta el final.
      await scrollThrough(tester, find.byType(ListView).first);
    });

    testWidgets('la lista de 35 guardias se recorre sin romperse', (
      tester,
    ) async {
      await pumpTight(tester, const GuardPickerScreen());

      // Con 35 inscritos el buscador ya es obligatorio: encontrar a alguien
      // desplazando treinta y cinco nombres a las tres de la mañana no es una
      // opción.
      expect(find.byType(TextField), findsOneWidget);
      expect(tester.takeException(), isNull);

      await scrollThrough(tester, find.byType(ListView).first);

      // El archivado no se ofrece para abrir turno, pero sigue en el estudio.
      final archived = study.guards.firstWhere((g) => g.isArchived);
      expect(find.text(archived.fullName), findsNothing);
      expect(research.activeGuards, hasLength(34));
    });

    testWidgets('el buscador filtra sobre el volumen completo', (tester) async {
      await pumpTight(tester, const GuardPickerScreen());

      final target = study.guards[6];
      await tester.enterText(find.byType(TextField), target.code);
      await settle(tester);

      expect(find.text(target.fullName), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  // ---------------------------------------------------------------------------
  // Ensamblado del reporte: el join tiene que poder deshacerse.
  // ---------------------------------------------------------------------------
  group('CSV con 35 guardias', () {
    late String guardsCsv;
    late String sessionsCsv;
    late String samplesCsv;

    setUp(() {
      guardsCsv = ResearchReport.guardsCsv(study.guards);
      sessionsCsv = ResearchReport.sessionsCsv(
        study.sessions,
        guards: study.guards,
      );
      samplesCsv = ResearchReport.samplesCsv([
        for (final session in study.sessions)
          (session: session, samples: study.samples[session.id]!),
      ]);
    });

    test('guardias.csv trae una fila por inscrito, sin ids repetidos', () {
      final rows = _parse(guardsCsv);

      expect(rows, hasLength(study.guards.length + 1));
      expect(rows.first.first, 'id_guardia');

      final ids = [for (final row in rows.skip(1)) row.first];
      expect(ids.toSet(), hasLength(study.guards.length));
    });

    test('sesiones.csv no omite ninguna fila, pendientes incluidas', () {
      final rows = _parse(sessionsCsv);

      expect(
        rows,
        hasLength(study.sessions.length + 1),
        reason:
            'una sesión sin encuesta también es un dato: esconderla del reporte '
            'haría que la investigadora no se entere de que falta',
      );

      final exported = {for (final row in rows.skip(1)) row.first};
      expect(exported, {for (final s in study.sessions) s.id});
    });

    test('toda fila tiene tantas columnas como la cabecera', () {
      // Es la prueba del escape: un nombre con `;` o un comentario con salto de
      // línea que no se entrecomille desplaza columnas en esa fila y en ninguna
      // otra, que es el fallo más difícil de ver a ojo en una hoja de 50 filas.
      for (final csv in [guardsCsv, sessionsCsv, samplesCsv]) {
        final rows = _parse(csv);
        final columns = rows.first.length;
        for (var index = 0; index < rows.length; index++) {
          expect(
            rows[index],
            hasLength(columns),
            reason: 'fila $index con ${rows[index].length} columnas',
          );
        }
      }
    });

    test('cada clave foránea apunta a una fila real de guardias.csv', () {
      final guardIds = {
        for (final row in _parse(guardsCsv).skip(1)) row.first,
      };
      final sessionRows = _parse(sessionsCsv);
      final foreignKey = sessionRows.first.indexOf('id_guardia');

      for (final row in sessionRows.skip(1)) {
        expect(
          guardIds,
          contains(row[foreignKey]),
          reason: 'la sesión ${row.first} apuntaría al vacío',
        );
      }
    });

    test('muestras.csv trae todas las lecturas y ninguna huérfana', () {
      final rows = _parse(samplesCsv);
      expect(rows, hasLength(study.sampleCount + 1));

      final sessionIds = {for (final s in study.sessions) s.id};
      final origins = {for (final row in rows.skip(1)) row.first};
      expect(origins, sessionIds);

      // El tramo sin enlace viaja marcado: sin esa columna, la parte de la
      // noche en que el BLE se cayó pasaría por medición real.
      final originColumn = rows.first.indexOf('origen_lectura');
      final kinds = {for (final row in rows.skip(1)) row[originColumn]};
      expect(kinds, {'sensor', 'sin_enlace'});
    });

    test('las respuestas viajan sólo en las sesiones completadas', () {
      final rows = _parse(sessionsCsv);
      final header = rows.first;
      final idColumn = header.indexOf('id_sesion');
      final confortColumn = header.indexOf(SurveyCatalog.confortTermico.id);

      final pending = {
        for (final session in study.sessions)
          if (session.status == SessionStatus.pendienteEncuesta) session.id,
      };

      for (final row in rows.skip(1)) {
        if (pending.contains(row[idColumn])) {
          expect(row[confortColumn], isEmpty);
        }
      }

      // Y el recuento de encuestas resueltas coincide con lo que agrega el
      // panel: las dos lecturas del mismo hecho no pueden discrepar.
      expect(
        SurveyResult.fromSessions(study.sessions),
        hasLength(study.completedCount),
      );
    });

    test('el exportador escribe los tres ficheros leyendo del almacén', () async {
      final temp = await Directory.systemTemp.createTemp('thermojacket_stress_');
      addTearDown(() async {
        if (await temp.exists()) await temp.delete(recursive: true);
      });
      PathProviderPlatform.instance = _FakePathProvider(temp);

      final store = FakeResearchStore();
      await study.seedInto(store);

      final report = await const ReportExporter().write(
        sessions: await store.loadSessions(),
        guards: await store.loadGuards(),
        samplesOf: store.loadSamples,
        now: DateTime(2026, 9, 19, 6, 42),
      );

      expect(report.guardCount, 35);
      expect(report.sessionCount, study.sessions.length);
      expect(report.sampleCount, study.sampleCount);

      for (final file in report.files) {
        expect(await file.exists(), isTrue);
        expect(await file.length(), greaterThan(0));
      }

      // Se releen del disco: lo que se audita es el fichero que va a abrir la
      // investigadora, no la cadena que quedó en memoria.
      final written = _parse(await report.sessionsFile.readAsString());
      expect(written, hasLength(study.sessions.length + 1));
    });
  });
}

/// Analizador mínimo de CSV conforme al RFC 4180.
///
/// No se reutiliza `split(';')` de las otras pruebas a propósito: con 35
/// guardias hay comentarios que llevan el propio separador dentro, y partir por
/// el delimitador daría por buena justamente la fila que el escape tiene que
/// haber protegido.
List<List<String>> _parse(String csv, {String delimiter = ';'}) {
  final text = csv.replaceFirst('\u{FEFF}', '');
  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var quoted = false;

  for (var index = 0; index < text.length; index++) {
    final char = text[index];

    if (quoted) {
      if (char == '"') {
        // Comilla duplicada dentro de una celda entrecomillada.
        if (index + 1 < text.length && text[index + 1] == '"') {
          cell.write('"');
          index++;
        } else {
          quoted = false;
        }
      } else {
        cell.write(char);
      }
      continue;
    }

    switch (char) {
      case '"':
        quoted = true;
      case final c when c == delimiter:
        row.add(cell.toString());
        cell.clear();
      case '\r':
        break;
      case '\n':
        row.add(cell.toString());
        cell.clear();
        rows.add(row);
        row = <String>[];
      default:
        cell.write(char);
    }
  }

  if (cell.isNotEmpty || row.isNotEmpty) {
    row.add(cell.toString());
    rows.add(row);
  }
  return rows;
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
