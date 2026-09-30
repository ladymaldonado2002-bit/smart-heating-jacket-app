import 'dart:io';

import 'package:chompa_app/data/research/research_local_store.dart';
import 'package:chompa_app/domain/entities/research/guard_profile.dart';
import 'package:chompa_app/domain/entities/research/participant.dart';
import 'package:chompa_app/domain/entities/research/survey.dart';
import 'package:chompa_app/domain/entities/research/survey_result.dart';
import 'package:chompa_app/domain/entities/research/test_session.dart';
import 'package:chompa_app/domain/entities/research/thermal_metrics.dart';
import 'package:chompa_app/main.dart';
import 'package:chompa_app/presentation/app/root_shell.dart';
import 'package:chompa_app/presentation/providers/bluetooth_provider.dart';
import 'package:chompa_app/presentation/providers/research_provider.dart';
import 'package:chompa_app/presentation/screens/research/guard_picker_screen.dart';
import 'package:chompa_app/presentation/screens/research/session_saved_screen.dart';
import 'package:chompa_app/presentation/screens/research/survey_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/support/fake_chompa_repository.dart';

/// Camino crítico del trabajo de campo, de punta a punta.
///
/// ## Qué prueba esto que no prueben las 174 unitarias
///
/// Las pruebas de `test/` verifican piezas: la máquina de estados del provider,
/// la aritmética del panel, el escape del CSV, cada pantalla por separado. Esta
/// verifica el **acople**: que el árbol real de `main.dart` —los ocho
/// providers, el `_Entrypoint` que elige pantalla por etapa, el almacén en
/// disco de verdad con sus ficheros JSON— recorra la noche de un guardia sin
/// perder el hilo entre una pantalla y la siguiente.
///
/// El fallo que busca es el que ninguna unitaria puede ver: que la sesión
/// térmica y la encuesta acaben en disco **sin la clave foránea que las une**.
/// Ese fallo no rompe nada visible; se descubre semanas después, al tabular, y
/// para entonces la noche ya no se puede repetir.
///
/// ## Qué se sustituye y qué no
///
/// Sólo el transporte Bluetooth ([FakeChompaRepository]): no hay radio BLE ni
/// ESP32 en un emulador, y el enlace real se audita con el checklist físico de
/// Hardware-in-the-Loop, no aquí.
///
/// El almacén **no** se sustituye. Se usa [ResearchLocalStore] real sobre un
/// directorio propio dentro de los documentos de la app, para que la prueba
/// atraviese la serialización JSON, el reemplazo atómico del índice y el
/// `.jsonl` de muestras. Un fake en memoria devolvería los mismos objetos que
/// se le metieron y no probaría nada del viaje de ida y vuelta al disco.
///
/// ## Cómo se ejecuta
///
/// ```
/// flutter devices
/// flutter test integration_test/field_flow_e2e_test.dart -d <id_dispositivo>
/// ```
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late FakeChompaRepository chompa;
  late Directory root;
  late ResearchLocalStore store;

  setUp(() async {
    chompa = FakeChompaRepository();

    // Directorio propio por ejecución: el estudio real del teléfono —si lo hay—
    // no se toca, y dos corridas seguidas no se heredan datos.
    final documents = await getApplicationDocumentsDirectory();
    root = await Directory(
      '${documents.path}/e2e_${DateTime.now().microsecondsSinceEpoch}',
    ).create(recursive: true);
    store = ResearchLocalStore(root: root);

    // El onboarding ya visto: no es parte del camino que se audita aquí y
    // añadiría cuatro páginas de deslizamiento a cada corrida.
    SharedPreferences.setMockInitialValues({'onboarding_seen': true});
  });

  tearDown(() async {
    if (await root.exists()) await root.delete(recursive: true);
  });

  /// Avanza un número acotado de frames.
  ///
  /// No sirve `pumpAndSettle`: la app tiene animaciones en bucle infinito por
  /// diseño —el punto de "registrando", el halo del medidor— y nunca convergen.
  Future<void> settle(
    WidgetTester tester, {
    int frames = 8,
    Duration step = const Duration(milliseconds: 150),
  }) async {
    for (var i = 0; i < frames; i++) {
      await tester.pump(step);
    }
  }

  /// Arranca la app completa con el transporte BLE sustituido.
  Future<void> launchApp(WidgetTester tester) async {
    final preferences = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ChompaApp(
        preferences: preferences,
        overrides: AppOverrides(
          chompa: chompa,
          researchStore: store,
          // Cadencia de laboratorio. En producción son 15 s; aquí, 200 ms, para
          // que "unos segundos de ingesta" den una serie real de muestras.
          sampleInterval: const Duration(milliseconds: 200),
          flushBatch: 2,
        ),
      ),
    );

    // Lectura inicial del disco (etapa `cargando`) más la transición del
    // `AnimatedSwitcher` del entrypoint.
    await settle(tester, frames: 10);
  }

  /// Trae un widget del formulario a la vista.
  ///
  /// Dos pasos y no sólo `ensureVisible`: el `ListView` construye sus hijos de
  /// forma perezosa, así que en una pantalla corta el consentimiento ni siquiera
  /// existe en el árbol hasta que se desplaza, y `ensureVisible` fallaría por
  /// falta de elemento antes de poder desplazar nada.
  Future<void> reveal(WidgetTester tester, Finder target) async {
    if (target.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        target,
        120,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await tester.ensureVisible(target);
    await settle(tester, frames: 3);
  }

  /// Lee el provider vivo desde un elemento del árbol ya montado.
  T providerOf<T>(WidgetTester tester, Finder anchor) =>
      tester.element(anchor).read<T>();

  testWidgets(
    'camino crítico: inscripción → turno → muestras → encuesta → guardado',
    (tester) async {
      await launchApp(tester);

      // ---------------------------------------------------------------------
      // 1. Inscribir un guardia nuevo desde la pantalla de selección.
      // ---------------------------------------------------------------------
      expect(
        find.byType(GuardPickerScreen),
        findsOneWidget,
        reason: 'sin turno abierto, la puerta del protocolo es el selector',
      );
      expect(find.text('Todavía no hay guardias'), findsOneWidget);

      await tester.tap(find.text('REGISTRAR GUARDIA'));
      await settle(tester);

      await tester.enterText(find.byType(TextFormField), 'Juan Pérez');

      // El consentimiento va al final del formulario: en una pantalla corta
      // queda bajo el pliegue y el `ListView` ni siquiera lo construye hasta
      // que se desplaza. El toque se da sobre la casilla misma, que desde el
      // arreglo de `_ConsentCard` es un control de verdad y no un dibujo
      // tapado por el manejador de la tarjeta.
      final consent = find.byType(Checkbox);
      await reveal(tester, consent);
      await tester.tap(consent);
      await settle(tester, frames: 3);

      final start = find.text('INICIAR TURNO');
      await reveal(tester, start);
      await tester.tap(start);
      await settle(tester, frames: 14);

      // El guardia quedó inscrito como fila propia, no copiado dentro de la
      // sesión: es la tabla maestra del modelo relacional.
      final enrolled = await store.loadGuards();
      expect(enrolled, hasLength(1));
      expect(enrolled.single.code, 'G1');
      expect(enrolled.single.fullName, 'Juan Pérez');

      // ---------------------------------------------------------------------
      // 2. Turno abierto: el shell toma la pantalla y enlaza la chompa solo.
      // ---------------------------------------------------------------------
      final shell = find.byType(RootShell);
      expect(shell, findsOneWidget);

      final research = providerOf<ResearchProvider>(tester, shell);
      expect(research.stage, ResearchStage.registrando);

      final bluetooth = providerOf<BluetoothProvider>(tester, shell);
      expect(
        bluetooth.isConnected,
        isTrue,
        reason: 'RootShell enlaza en el post-frame; el guardia no pulsa nada',
      );
      expect(find.textContaining('Conectado a'), findsOneWidget);

      // ---------------------------------------------------------------------
      // 3. Ingesta térmica durante unos segundos.
      // ---------------------------------------------------------------------
      chompa.emitTelemetryLive(true);
      await tester.pump(const Duration(milliseconds: 80));

      // Curva de arranque de la prenda: sube, entra al rango objetivo (30–35 ºC)
      // y se estabiliza. No son números al azar: así el resumen del turno tiene
      // un `timeToOptimal` definido y un porcentaje en rango distinto de cero.
      const readings = [21.4, 24.9, 28.3, 31.2, 33.6, 34.1, 33.9, 32.8];
      for (final celsius in readings) {
        chompa.emitTemperature(celsius);
        await tester.pump(const Duration(milliseconds: 260));
      }

      expect(
        research.liveMetrics.sampleCount,
        greaterThanOrEqualTo(readings.length - 1),
        reason: 'con 200 ms de cadencia y 260 ms por lectura, entran todas',
      );
      expect(research.liveMetrics.hasLiveData, isTrue);
      expect(find.text('TURNO EN CURSO · PRUEBA DE CAMPO'), findsOneWidget);

      // ---------------------------------------------------------------------
      // 4. Botón simétrico de cierre del protocolo.
      // ---------------------------------------------------------------------
      final finish = find.text('FINALIZAR TURNO Y EVALUAR');
      await tester.ensureVisible(finish);
      await settle(tester, frames: 3);
      await tester.tap(finish);
      await settle(tester);

      expect(find.text('¿Finalizar el turno?'), findsOneWidget);
      await tester.tap(find.text('Finalizar y evaluar'));
      await settle(tester, frames: 14);

      expect(
        chompa.sentCommands.last,
        isFalse,
        reason:
            'finalizar el turno apaga la resistencia antes de nada: el guardia '
            'se va a quitar la prenda',
      );
      expect(find.byType(SurveyScreen), findsOneWidget);
      expect(find.text('G1 · Juan Pérez'), findsOneWidget);

      // ---------------------------------------------------------------------
      // 5. Encuesta en la pantalla vertical, una pregunta por página.
      // ---------------------------------------------------------------------
      const given = {
        'confort_termico': 4,
        'usabilidad': 5,
        'comodidad': 3,
        'seguridad': 4,
      };

      for (final question in SurveyCatalog.questions) {
        final value = given[question.id]!;
        expect(
          find.text(question.prompt),
          findsOneWidget,
          reason: 'el ítem ${question.id} debe estar a la vista para contestarlo',
        );
        await tester.tap(find.text(question.anchorFor(value)));
        // 320 ms de pausa deliberada antes de avanzar, más la transición.
        await settle(tester, frames: 10);
      }

      expect(find.text('REVISIÓN Y ENVÍO'), findsOneWidget);
      expect(find.text('Faltan preguntas por contestar.'), findsNothing);

      const comment = 'La espalda calentó bien; las mangas menos.';
      await tester.enterText(find.byType(TextField), comment);
      await settle(tester, frames: 3);

      await tester.tap(find.text('ENVIAR Y CERRAR TURNO'));
      await settle(tester, frames: 16);

      expect(find.byType(SessionSavedScreen), findsOneWidget);
      expect(find.text('Turno registrado'), findsOneWidget);
      expect(research.stage, ResearchStage.cerrada);

      // ---------------------------------------------------------------------
      // 6. Aserciones sobre el almacenamiento local.
      //
      // Se relee con un almacén **nuevo** sobre el mismo directorio: así lo que
      // se comprueba es lo que quedó escrito en los ficheros, no la copia que
      // el provider tiene en memoria. Es la diferencia entre "la app lo enseña"
      // y "el dato sobrevive a cerrar la app".
      // ---------------------------------------------------------------------
      final reread = ResearchLocalStore(root: root);
      final guards = await reread.loadGuards();
      final sessions = await reread.loadSessions();

      expect(guards, hasLength(1));
      expect(sessions, hasLength(1));

      final guard = guards.single;
      final session = sessions.single;

      // La entidad de sesión térmica existe y está cerrada.
      expect(session.status, SessionStatus.completada);
      expect(session.endedAt, isNotNull);
      expect(session.participant.code, 'G1');
      expect(session.metrics.sampleCount, greaterThan(0));
      expect(session.metrics.hasLiveData, isTrue);
      expect(session.metrics.timeInOptimalRatio, greaterThan(0));

      // El vínculo por clave foránea, que es lo que hace que el estudio sea un
      // estudio de personas y no una pila de noches sueltas.
      expect(
        session.guardId,
        guard.id,
        reason: 'la sesión térmica tiene que colgar del guardia inscrito',
      );

      // La serie de muestras quedó en su propio fichero y cuadra con el
      // resumen congelado al cerrar el turno.
      final samples = await reread.loadSamples(session.id);
      expect(samples, isNotEmpty);
      expect(samples.length, session.metrics.sampleCount);
      expect(samples.every((s) => s.isLive), isTrue);

      // La entidad de encuesta, resuelta contra su sesión y su guardia.
      final results = SurveyResult.fromSessions(sessions);
      expect(results, hasLength(1));

      final result = results.single;
      expect(result.sessionId, session.id);
      expect(
        result.guardId,
        guard.id,
        reason: 'la encuesta se agrupa por guardia, no por sesión',
      );
      expect(result.guardCode, guard.code);
      expect(result.isComplete, isTrue);
      expect(result.answers, given);
      expect(result.comment, comment);
      expect(result.meanScore, 4);
    },
  );

  testWidgets(
    'la app reabierta con la encuesta pendiente vuelve a la encuesta',
    (tester) async {
      // El peor escenario de campo: el teléfono se queda sin batería entre
      // "Finalizar turno" y la primera pregunta. Once horas de datos térmicos
      // dependen de que la etapa esté en disco y no sólo en memoria.
      final guard = GuardProfile(
        id: 'g_e2e_G7',
        code: 'G7',
        fullName: 'Ana Luna',
        shift: GuardShift.noche,
        // Fecha fija: la prueba no debe depender del día en que se ejecute.
        enrolledAt: DateTime(2026, 9, 1),
      );

      await store.saveGuard(guard);
      await store.saveSession(
        TestSession(
          id: 's_e2e_pendiente',
          guardId: guard.id,
          participant: Participant(
            code: guard.code,
            fullName: guard.fullName,
            shiftDate: DateTime(2026, 9, 18),
            shiftStart: const ClockTime(19, 0),
          ),
          startedAt: DateTime(2026, 9, 18, 19),
          endedAt: DateTime(2026, 9, 19, 6),
          status: SessionStatus.pendienteEncuesta,
          metrics: ThermalMetrics.empty,
          appVersion: '1.0.0',
        ),
      );

      await launchApp(tester);

      expect(find.byType(SurveyScreen), findsOneWidget);
      expect(find.text('G7 · Ana Luna'), findsOneWidget);
      expect(find.text('PREGUNTA 1 DE 4'), findsOneWidget);

      // Y no se puede salir por el botón de atrás.
      final popped = await tester.binding.handlePopRoute();
      await settle(tester);

      expect(popped, isTrue);
      expect(find.byType(SurveyScreen), findsOneWidget);
    },
  );
}
