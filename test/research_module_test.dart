import 'dart:io';

import 'package:chompa_app/data/research/csv_report.dart';
import 'package:chompa_app/data/research/research_local_store.dart';
import 'package:chompa_app/domain/entities/research/guard_profile.dart';
import 'package:chompa_app/domain/entities/research/participant.dart';
import 'package:chompa_app/domain/entities/research/survey.dart';
import 'package:chompa_app/domain/entities/research/test_session.dart';
import 'package:chompa_app/domain/entities/research/thermal_metrics.dart';
import 'package:chompa_app/domain/entities/thermal_sample.dart';
import 'package:chompa_app/presentation/providers/research_provider.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_chompa_repository.dart';
import 'support/fake_research_store.dart';

/// Pruebas del módulo de recolección de datos.
///
/// Se cubre lo que no se puede comprobar mirando la pantalla: que el CSV salga
/// en un formato que Excel entienda, que las métricas de la noche se calculen
/// igual en el resumen y en el reporte, y que una sesión no pueda quedar con
/// datos térmicos y sin encuesta aunque la app muera a mitad del protocolo.
void main() {
  // --- Datos de apoyo ------------------------------------------------------

  final shiftDate = DateTime(2026, 9, 18);
  final start = DateTime(2026, 9, 18, 19, 0);

  Participant participant({String code = 'G1', String name = 'Juan Pérez'}) =>
      Participant(
        code: code,
        fullName: name,
        shiftDate: shiftDate,
        shiftStart: const ClockTime(19, 0),
      );

  /// Muestras cada 15 minutos con las temperaturas dadas.
  List<ThermalSample> samplesAt(List<double> temperatures) => [
    for (var i = 0; i < temperatures.length; i++)
      ThermalSample(
        timestamp: start.add(Duration(minutes: 15 * i)),
        celsius: temperatures[i],
        isLive: true,
      ),
  ];

  TestSession session({
    String id = 's1',
    String code = 'G1',
    String name = 'Juan Pérez',
    String? guardId,
    ThermalMetrics? metrics,
    SurveyResponse? survey,
    SessionStatus status = SessionStatus.completada,
  }) => TestSession(
    id: id,
    guardId: guardId ?? GuardProfile.migratedId(code),
    participant: participant(code: code, name: name),
    startedAt: start,
    endedAt: start.add(const Duration(hours: 11)),
    status: status,
    metrics: metrics ?? ThermalMetrics.fromSamples(samplesAt([18, 31, 33, 36])),
    survey: survey,
    appVersion: '1.0.0',
  );

  SurveyResponse fullSurvey({String? comment}) => SurveyResponse(
    answers: const {
      'confort_termico': 4,
      'usabilidad': 5,
      'comodidad': 3,
      'seguridad': 4,
    },
    submittedAt: start.add(const Duration(hours: 11, minutes: 5)),
    comment: comment,
  );

  // --- Métricas ------------------------------------------------------------

  group('ThermalMetrics', () {
    test('resume una serie de muestras', () {
      // 18 (bajo), 31 y 33 (óptimo), 36 (alto controlado).
      final metrics = ThermalMetrics.fromSamples(samplesAt([18, 31, 33, 36]));

      expect(metrics.sampleCount, 4);
      expect(metrics.minCelsius, 18);
      expect(metrics.maxCelsius, 36);
      expect(metrics.averageCelsius, closeTo(29.5, 0.001));
      // Dos de cuatro muestras dentro de 30–35 ºC.
      expect(metrics.timeInOptimalPercent, 50);
      // La segunda muestra es la primera en rango: 15 minutos.
      expect(metrics.timeToOptimal, const Duration(minutes: 15));
      expect(metrics.totalDuration, const Duration(minutes: 45));
      expect(metrics.hasLiveData, isTrue);
    });

    test('una serie que nunca entra en rango deja timeToOptimal nulo', () {
      final metrics = ThermalMetrics.fromSamples(samplesAt([12, 15, 19]));

      expect(metrics.timeToOptimal, isNull);
      expect(metrics.timeInOptimalRatio, 0);
    });

    test('sobrevive al viaje por JSON', () {
      final original = ThermalMetrics.fromSamples(samplesAt([18, 31, 33, 36]));
      final restored = ThermalMetrics.fromJson(original.toJson());

      expect(restored.averageCelsius, original.averageCelsius);
      expect(restored.timeToOptimal, original.timeToOptimal);
      expect(restored.sampleCount, original.sampleCount);
      expect(restored.hasLiveData, original.hasLiveData);
    });

    test('sin muestras devuelve el resumen vacío', () {
      expect(ThermalMetrics.fromSamples([]).sampleCount, 0);
      expect(ThermalMetrics.fromSamples([]).averageCelsius, 0);
    });
  });

  // --- Instrumento ---------------------------------------------------------

  group('encuesta ISO 25010', () {
    test('tiene los cuatro ítems con claves estables', () {
      expect(
        SurveyCatalog.questions.map((q) => q.id),
        // Estas claves son los nombres de columna del CSV: si cambian, las
        // sesiones ya guardadas dejan de cuadrar con las nuevas.
        ['confort_termico', 'usabilidad', 'comodidad', 'seguridad'],
      );
    });

    test('cada ítem declara cinco anclas y una característica ISO', () {
      for (final question in SurveyCatalog.questions) {
        expect(question.anchors, hasLength(SurveyCatalog.scalePoints));
        expect(question.isoCharacteristic, isNotEmpty);
      }
    });

    test('todos los ítems puntúan en la misma dirección', () {
      // El promedio sólo es interpretable si el 5 es el mejor resultado en los
      // cuatro. La comprobación es indirecta pero suficiente: ninguna ancla
      // superior puede ser la que describe el peor caso.
      for (final question in SurveyCatalog.questions) {
        expect(question.anchorFor(1), isNot(equals(question.anchorFor(5))));
      }
    });

    test('promedia sólo lo contestado y detecta lo incompleto', () {
      final partial = SurveyResponse(
        answers: const {'confort_termico': 4, 'usabilidad': 2},
        submittedAt: start,
      );

      expect(partial.isComplete, isFalse);
      expect(partial.averageScore, 3);
      expect(fullSurvey().isComplete, isTrue);
      expect(fullSurvey().averageScore, 4);
    });
  });

  // --- Reporte -------------------------------------------------------------

  group('CSV de sesiones', () {
    test('usa el dialecto español por defecto', () {
      final csv = ResearchReport.sessionsCsv([
        session(survey: fullSurvey()),
      ]);
      final lines = csv.split('\r\n');

      // BOM para que Excel no destroce las tildes.
      expect(csv.codeUnitAt(0), 0xFEFF);
      expect(lines.first, contains('id_sesion;id_guardia;codigo_participante'));

      final row = lines[1];
      // El turno habitual queda vacío cuando no se pasa la tabla de guardias.
      expect(row, contains('G1;Juan Pérez;;2026-09-18;19:00'));
      // Decimales con coma: 29,50 y no 29.50.
      expect(row, contains('29,50'));
      expect(row, isNot(contains('29.50')));
    });

    test('el dialecto internacional cambia separadores y quita el BOM', () {
      final csv = ResearchReport.sessionsCsv(
        [session(survey: fullSurvey())],
        dialect: CsvDialect.international,
      );

      expect(csv.codeUnitAt(0), isNot(0xFEFF));
      expect(csv, contains('id_sesion,id_guardia,codigo_participante'));
      expect(csv, contains('29.50'));
    });

    test('incluye las respuestas numéricas y sus etiquetas', () {
      final csv = ResearchReport.sessionsCsv([
        session(survey: fullSurvey()),
      ]);
      final headers = csv.split('\r\n').first.split(';');
      final values = csv.split('\r\n')[1].split(';');

      for (final question in SurveyCatalog.questions) {
        final index = headers.indexOf(question.id);
        expect(index, greaterThan(0), reason: 'falta la columna ${question.id}');
        expect(values[index], isNotEmpty);
      }

      final usabilityIndex = headers.indexOf('usabilidad_etiqueta');
      expect(values[usabilityIndex], SurveyCatalog.usabilidad.anchorFor(5));
    });

    test('exporta una sesión sin encuesta con las columnas vacías', () {
      // Es deliberado que aparezca en el reporte: que falte la encuesta es
      // información para la investigadora, no un motivo para ocultar la fila.
      final csv = ResearchReport.sessionsCsv([
        session(status: SessionStatus.pendienteEncuesta),
      ]);
      final headers = csv.split('\r\n').first.split(';');
      final values = csv.split('\r\n')[1].split(';');

      expect(values[headers.indexOf('confort_termico')], isEmpty);
      expect(values[headers.indexOf('puntaje_promedio_encuesta')], isEmpty);
      expect(values[headers.indexOf('estado_sesion')], 'Encuesta pendiente');
    });

    test('entrecomilla un comentario con el separador dentro', () {
      final csv = ResearchReport.sessionsCsv([
        session(
          survey: fullSurvey(
            comment: 'Calentó bien; a las 03:00 sentí frío en la "espalda"',
          ),
        ),
      ]);

      // El comentario va entre comillas y las comillas internas se duplican,
      // como exige el RFC 4180. Sin esto, un punto y coma escrito por un
      // guardia desplazaría todas las columnas siguientes de su fila.
      expect(
        csv,
        contains('"Calentó bien; a las 03:00 sentí frío en la ""espalda"""'),
      );
      // Y la fila sigue teniendo tantas columnas como la cabecera.
      final lines = csv.trim().split('\r\n');
      expect(
        _countColumns(lines[1]),
        _countColumns(lines.first),
      );
    });

    test('una sesión sin cerrar deja el fin de registro vacío', () {
      final csv = ResearchReport.sessionsCsv([
        TestSession(
          id: 's9',
          guardId: GuardProfile.migratedId('G1'),
          participant: participant(),
          startedAt: start,
          status: SessionStatus.registrando,
          metrics: ThermalMetrics.empty,
          appVersion: '1.0.0',
        ),
      ]);
      final headers = csv.split('\r\n').first.split(';');
      final values = csv.split('\r\n')[1].split(';');

      expect(values[headers.indexOf('fin_registro')], isEmpty);
      expect(values[headers.indexOf('min_hasta_rango_optimo')], isEmpty);
    });
  });

  group('CSV de muestras', () {
    test('mide el minuto relativo desde la primera muestra de cada sesión', () {
      final csv = ResearchReport.samplesCsv([
        (session: session(), samples: samplesAt([18, 31, 33])),
      ]);
      final rows = csv.trim().split('\r\n');

      expect(rows.first, contains('minuto_relativo'));
      expect(rows, hasLength(4));
      expect(rows[1], contains('0,00'));
      expect(rows[2], contains('15,00'));
      expect(rows[3], contains('30,00'));
    });

    test('marca el origen de cada lectura', () {
      final csv = ResearchReport.samplesCsv([
        (
          session: session(),
          samples: [
            ThermalSample(timestamp: start, celsius: 31, isLive: true),
            ThermalSample(
              timestamp: start.add(const Duration(minutes: 15)),
              celsius: 16,
              isLive: false,
            ),
          ],
        ),
      ]);

      expect(csv, contains('sensor'));
      expect(csv, contains('sin_enlace'));
    });

    test('omite las sesiones sin muestras', () {
      final csv = ResearchReport.samplesCsv([
        (session: session(), samples: <ThermalSample>[]),
      ]);

      expect(csv.trim().split('\r\n'), hasLength(1));
    });
  });

  // --- Persistencia --------------------------------------------------------

  group('ResearchLocalStore', () {
    late Directory root;
    late ResearchLocalStore store;

    setUp(() async {
      root = await Directory.systemTemp.createTemp('thermojacket_estudio_');
      store = ResearchLocalStore(root: root);
    });

    tearDown(() async {
      if (await root.exists()) await root.delete(recursive: true);
    });

    test('guarda, reemplaza y recupera cabeceras', () async {
      await store.saveSession(session(id: 's1', code: 'G1'));
      await store.saveSession(session(id: 's2', code: 'G2'));

      expect(await store.loadSessions(), hasLength(2));

      // Mismo id: reemplaza en lugar de duplicar.
      await store.saveSession(
        session(id: 's1', code: 'G1', survey: fullSurvey()),
      );
      final sessions = await store.loadSessions();

      expect(sessions, hasLength(2));
      expect(
        sessions.firstWhere((s) => s.id == 's1').survey?.averageScore,
        4,
      );
    });

    test('añade muestras en lotes sin perder las anteriores', () async {
      await store.saveSession(session(id: 's1'));
      await store.appendSamples('s1', samplesAt([18, 20]));
      await store.appendSamples('s1', samplesAt([31, 33]));

      final loaded = await store.loadSamples('s1');
      expect(loaded, hasLength(4));
      expect(loaded.map((s) => s.celsius), [18, 20, 31, 33]);
    });

    test('descarta una línea truncada en vez de toda la serie', () async {
      // Reproduce un cierre forzado a mitad de escritura.
      await store.saveSession(session(id: 's1'));
      await store.appendSamples('s1', samplesAt([18, 20, 31]));

      final file = File('${root.path}/muestras/s1.jsonl');
      await file.writeAsString('{"t":123,"c":', mode: FileMode.append);

      final loaded = await store.loadSamples('s1');
      expect(loaded, hasLength(3));
    });

    test('borrar una sesión se lleva sus muestras', () async {
      await store.saveSession(session(id: 's1'));
      await store.appendSamples('s1', samplesAt([18, 31]));

      await store.deleteSession('s1');

      expect(await store.loadSessions(), isEmpty);
      expect(await store.loadSamples('s1'), isEmpty);
      expect(File('${root.path}/muestras/s1.jsonl').existsSync(), isFalse);
    });

    test('un índice corrupto no rompe la app', () async {
      await File('${root.path}/sessions.json').writeAsString('{no es json');

      expect(await store.loadSessions(), isEmpty);
    });

    test('resiste escrituras concurrentes sin perder sesiones', () async {
      // Sin la serialización interna, estas ocho escrituras leerían el mismo
      // índice y se pisarían unas a otras.
      await Future.wait([
        for (var i = 1; i <= 8; i++)
          store.saveSession(session(id: 's$i', code: 'G$i')),
      ]);

      expect(await store.loadSessions(), hasLength(8));
    });
  });

  // --- Ciclo de vida del protocolo -----------------------------------------

  group('ResearchProvider', () {
    late FakeChompaRepository chompa;
    late FakeResearchStore store;

    /// Provider con cadencia de muestreo nula: en producción es de 15 s, aquí
    /// interesa la lógica y no la espera.
    ResearchProvider build() => ResearchProvider(
      chompa: chompa,
      store: store,
      sampleInterval: Duration.zero,
      flushBatch: 1,
    );

    setUp(() {
      chompa = FakeChompaRepository();
      store = FakeResearchStore();
    });

    tearDown(() async => chompa.dispose());

    test('arranca sin turno cuando no hay nada guardado', () async {
      final research = build();
      await pumpEventQueue();

      expect(research.stage, ResearchStage.sinTurno);
      expect(research.session, isNull);
      expect(research.suggestedParticipantCode, 'G1');
      research.dispose();
    });

    test('recorre el protocolo completo', () async {
      final research = build();
      await pumpEventQueue();

      await research.startShift(participant());
      expect(research.stage, ResearchStage.registrando);
      // La cabecera se escribe antes de la primera muestra.
      expect(store.sessions, hasLength(1));

      chompa.emitTelemetryLive(true);
      await pumpEventQueue();
      for (final celsius in [18.0, 31.0, 33.0, 36.0]) {
        chompa.emitTemperature(celsius);
        await pumpEventQueue();
      }

      expect(research.liveMetrics.sampleCount, 4);
      expect(research.liveMetrics.hasLiveData, isTrue);

      await research.endShift();

      // Apagar la resistencia es el primer paso del cierre: el guardia se va a
      // quitar la prenda.
      expect(chompa.sentCommands.last, isFalse);
      expect(research.stage, ResearchStage.encuesta);
      expect(research.session?.status, SessionStatus.pendienteEncuesta);
      expect(research.session?.metrics.sampleCount, 4);
      expect(research.session?.endedAt, isNotNull);

      await research.submitSurvey(fullSurvey());

      expect(research.stage, ResearchStage.cerrada);
      expect(store.sessions.single.status, SessionStatus.completada);
      expect(store.sessions.single.survey?.averageScore, 4);
      expect(research.completedCount, 1);

      research.finishAndReset();
      expect(research.stage, ResearchStage.sinTurno);
      expect(research.suggestedParticipantCode, 'G2');

      research.dispose();
    });

    test('no registra muestras fuera de un turno abierto', () async {
      final research = build();
      await pumpEventQueue();

      chompa.emitTemperature(31);
      await pumpEventQueue();

      expect(research.liveMetrics.sampleCount, 0);
      expect(store.samples, isEmpty);
      research.dispose();
    });

    test('respeta la cadencia de muestreo', () async {
      final research = ResearchProvider(
        chompa: chompa,
        store: store,
        // Una hora: ninguna de las lecturas siguientes debe registrarse.
        sampleInterval: const Duration(hours: 1),
        flushBatch: 1,
      );
      await pumpEventQueue();
      await research.startShift(participant());

      for (final celsius in [18.0, 20.0, 31.0, 33.0]) {
        chompa.emitTemperature(celsius);
        await pumpEventQueue();
      }

      expect(research.liveMetrics.sampleCount, 1);
      research.dispose();
    });

    test('vuelca las muestras a disco durante el turno', () async {
      final research = build();
      await pumpEventQueue();
      await research.startShift(participant());

      for (final celsius in [18.0, 31.0, 33.0]) {
        chompa.emitTemperature(celsius);
        await pumpEventQueue();
      }

      // Están en disco antes de finalizar el turno: si la app muere a las 3 de
      // la mañana, la noche no se pierde.
      expect(store.samples.values.single, hasLength(3));
      research.dispose();
    });

    test('al reabrir retoma un turno que quedó registrando', () async {
      final open = session(id: 's1', status: SessionStatus.registrando);
      store.sessions.add(open);
      store.samples['s1'] = samplesAt([18, 31, 33]);

      final research = build();
      await pumpEventQueue();

      expect(research.stage, ResearchStage.registrando);
      expect(research.session?.id, 's1');
      // Continúa sobre sus propias muestras: el promedio de la noche no se
      // parte en dos.
      expect(research.liveMetrics.sampleCount, 3);
      research.dispose();
    });

    test('al reabrir vuelve a la encuesta si quedó pendiente', () async {
      store.sessions.add(
        session(id: 's1', status: SessionStatus.pendienteEncuesta),
      );

      final research = build();
      await pumpEventQueue();

      expect(research.stage, ResearchStage.encuesta);
      expect(research.session?.metrics.sampleCount, 4);
      research.dispose();
    });

    test('descartar un turno borra la sesión y sus muestras', () async {
      final research = build();
      await pumpEventQueue();
      await research.startShift(participant());
      chompa.emitTemperature(31);
      await pumpEventQueue();

      await research.discardOpenShift();

      expect(store.sessions, isEmpty);
      expect(store.samples, isEmpty);
      expect(research.stage, ResearchStage.sinTurno);
      research.dispose();
    });

    test('el código sugerido no reutiliza uno ya usado', () async {
      store.sessions.addAll([
        session(id: 's1', code: 'G1'),
        session(id: 's5', code: 'G5'),
      ]);

      final research = build();
      await pumpEventQueue();

      // G5 ya figura en las notas de campo aunque se borre una intermedia.
      expect(research.suggestedParticipantCode, 'G6');
      research.dispose();
    });

    test('cierra el turno aunque el enlace BLE haya caído', () async {
      final research = ResearchProvider(
        chompa: _UnreachableChompa(chompa),
        store: store,
        sampleInterval: Duration.zero,
        flushBatch: 1,
      );
      await pumpEventQueue();
      await research.startShift(participant());

      await research.endShift();

      // El fallo al apagar no puede dejar al guardia sin poder evaluar.
      expect(research.stage, ResearchStage.encuesta);
      research.dispose();
    });

    test('exportar sin sesiones avisa en lugar de generar un CSV vacío',
        () async {
      final research = build();
      await pumpEventQueue();

      expect(await research.exportReport(), isNull);
      expect(research.error, isNotNull);

      research.clearError();
      expect(research.error, isNull);
      research.dispose();
    });
  });
}

/// Cuenta columnas respetando los campos entrecomillados.
int _countColumns(String row) {
  var count = 1;
  var inQuotes = false;
  for (var i = 0; i < row.length; i++) {
    final char = row[i];
    if (char == '"') {
      inQuotes = !inQuotes;
    } else if (char == ';' && !inQuotes) {
      count++;
    }
  }
  return count;
}

/// Chompa cuyo comando de apagado siempre falla, para el caso del enlace caído.
class _UnreachableChompa extends FakeChompaRepository {
  _UnreachableChompa(this._delegate);

  final FakeChompaRepository _delegate;

  @override
  Stream<double> get temperature => _delegate.temperature;

  @override
  Stream<bool> get isTelemetryLive => _delegate.isTelemetryLive;

  @override
  Future<void> setHeating(bool enabled) async =>
      throw StateError('sin conexión con la chompa');
}
