import 'dart:math';

import 'package:chompa_app/domain/entities/research/guard_profile.dart';
import 'package:chompa_app/domain/entities/research/participant.dart';
import 'package:chompa_app/domain/entities/research/survey.dart';
import 'package:chompa_app/domain/entities/research/test_session.dart';
import 'package:chompa_app/domain/entities/research/thermal_metrics.dart';
import 'package:chompa_app/domain/entities/thermal_sample.dart';
import 'package:chompa_app/domain/repositories/research_repository.dart';

/// Estudio de campo ficticio, completo y determinista.
///
/// Existe porque el diseño de la muestra son 8 guardias y las pantallas se
/// probaron con 2 o 3. Un panel que se ve bien con tres filas puede desbordar
/// con treinta y cinco, un CSV que cuadra con dos sesiones puede perder filas
/// con cincuenta, y esas dos cosas sólo se descubren generando el volumen.
///
/// ## Por qué determinista
///
/// La semilla es fija ([defaultSeed]). Una prueba que falla con datos aleatorios
/// distintos en cada corrida es una prueba que nadie puede depurar: el fallo que
/// vio el CI no se reproduce en la máquina de quien lo tiene que arreglar. Con
/// semilla fija, el mismo estudio sale byte a byte igual en las dos.
///
/// ## Qué casos borde incluye a propósito
///
/// Un estudio "limpio" no sirve para auditar: los bordes son justamente donde
/// las relaciones se rompen. Por eso el generado lleva, dentro de los 35:
///
///   * **Guardias que repiten turno** (uno de cada siete): son los que
///     distinguen promediar por sesión de promediar por guardia.
///   * **Sesiones con encuesta pendiente**: no deben entrar en ninguna media,
///     pero sí en el recuento de pendientes y en el CSV.
///   * **Un guardia sin ninguna sesión**: inscrito y aún sin noche.
///   * **Un guardia archivado**: fuera de la lista de selección, dentro del
///     reporte.
///   * **Encuestas con un ítem sin contestar**: el caso de *pairwise deletion*.
///   * **Tramos de muestras sin enlace** (`isLive == false`): el BLE que se cae
///     a mitad de la noche.
///   * **Nombres con tilde y un comentario con `;`**: el separador del dialecto
///     español metido dentro de una celda, que es como se rompe un CSV.
class StudyMother {
  const StudyMother._();

  static const int defaultSeed = 2026;

  /// Muestras por sesión. No son las ~2.640 de una jornada real: la prueba mide
  /// integridad relacional y desbordes de layout, no rendimiento de disco, y
  /// 24 × 50 sesiones ya son 1.200 filas de CSV que ejercitan el ensamblado.
  static const int samplesPerSession = 24;

  static const List<String> _firstNames = [
    'Juan', 'Ana', 'Luis', 'María', 'Carlos', 'Rocío', 'Diego', 'Elena',
    'Marco', 'Sofía', 'Pedro', 'Nube', 'Iván', 'Gabriela', 'Óscar',
  ];

  static const List<String> _lastNames = [
    'Pérez', 'Luna', 'Quishpe', 'Andrade', 'Chalán', 'Moreno', 'Cuaycal',
    'Toapanta', 'Vinueza', 'Salazar', 'Jaramillo', 'Ñacato',
  ];

  /// Genera el estudio completo.
  ///
  /// [guardCount] es el número de guardias inscritos; el de sesiones sale algo
  /// mayor porque algunos repiten.
  /// [codePrefix] permite sembrar sobre un estudio real sin pisarlo: con `SIM`
  /// los códigos simulados (`SIM1`…`SIM35`) no colisionan con los `G1`…`G8` de
  /// campo ni entran en el cálculo del siguiente código libre, que sólo mira
  /// los que empiezan por `G`.
  static MockStudy build({
    int guardCount = 35,
    int seed = defaultSeed,
    DateTime? firstNight,
    String codePrefix = 'G',
  }) {
    final random = Random(seed);
    final start = firstNight ?? DateTime(2026, 8, 3, 19);

    final guards = <GuardProfile>[];
    final sessions = <TestSession>[];
    final samples = <String, List<ThermalSample>>{};

    for (var index = 0; index < guardCount; index++) {
      final number = index + 1;
      final code = '$codePrefix$number';
      final name =
          '${_firstNames[index % _firstNames.length]} '
          '${_lastNames[index % _lastNames.length]}';

      final guard = GuardProfile(
        id: 'g_mock_$code',
        code: code,
        fullName: name,
        shift: GuardShift.values[index % GuardShift.values.length],
        enrolledAt: start.subtract(Duration(days: guardCount - index)),
        notes: index == 0 ? 'Piloto; probó la prenda antes del estudio.' : null,
        // El último se archiva: sale de la lista de selección pero sus noches
        // siguen contando en el reporte.
        isArchived: index == guardCount - 1,
      );
      guards.add(guard);

      // Un guardia inscrito y sin turno todavía: el panel tiene que contarlo
      // como pendiente sin dividir por cero en ninguna media.
      if (index == 2) continue;

      final nights = index % 7 == 3 ? 2 : 1;
      for (var night = 0; night < nights; night++) {
        final startedAt = start.add(
          Duration(days: index * 2 + night, minutes: random.nextInt(90)),
        );
        // Una de cada once queda sin encuesta: turno cortado por un motivo
        // ajeno al prototipo.
        final pending = (index + night) % 11 == 5;

        final sessionId = 's_mock_${code}_${night + 1}';
        final series = _samplesOf(startedAt, random);
        samples[sessionId] = series;

        sessions.add(
          TestSession(
            id: sessionId,
            guardId: guard.id,
            participant: Participant(
              code: code,
              fullName: name,
              shiftDate: Participant.dateOnly(startedAt),
              shiftStart: ClockTime(
                guard.shift.defaultStart.hour,
                guard.shift.defaultStart.minute,
              ),
            ),
            startedAt: startedAt,
            endedAt: series.last.timestamp,
            status: pending
                ? SessionStatus.pendienteEncuesta
                : SessionStatus.completada,
            metrics: ThermalMetrics.fromSamples(series),
            survey: pending ? null : _surveyOf(index, night, random, startedAt),
            appVersion: index < 5 ? '0.9.0' : '1.0.0',
          ),
        );
      }
    }

    return MockStudy(guards: guards, sessions: sessions, samples: samples);
  }

  /// Curva térmica de una noche: arranque frío, rampa, meseta en el rango
  /// objetivo y un tramo sin enlace en el medio.
  static List<ThermalSample> _samplesOf(DateTime startedAt, Random random) {
    final samples = <ThermalSample>[];

    for (var i = 0; i < samplesPerSession; i++) {
      final ramp = i < 6 ? 18.0 + i * 2.4 : 32.0 + random.nextDouble() * 2.2;
      // Cuatro muestras seguidas sin sensor: el guardia se alejó del teléfono.
      final isLive = i < 10 || i > 13;

      samples.add(
        ThermalSample(
          timestamp: startedAt.add(Duration(minutes: i * 15)),
          celsius: double.parse(ramp.toStringAsFixed(2)),
          isLive: isLive,
        ),
      );
    }
    return samples;
  }

  static SurveyResponse _surveyOf(
    int index,
    int night,
    Random random,
    DateTime startedAt,
  ) {
    final answers = <String, int>{};
    for (final question in SurveyCatalog.questions) {
      // Distribución sesgada a lo alto, como una satisfacción real: mayoría en
      // 4–5, algunos 3 y unos pocos 1–2. Un reparto uniforme escondería el caso
      // que el mapa de calor debe hacer evidente.
      final roll = random.nextInt(10);
      answers[question.id] = switch (roll) {
        0 => 2,
        1 => 3,
        2 || 3 || 4 || 5 => 4,
        _ => 5,
      };
    }

    // Uno de cada nueve deja un ítem sin contestar: *pairwise deletion*.
    if (index % 9 == 4) answers.remove(SurveyCatalog.comodidad.id);

    return SurveyResponse(
      answers: answers,
      submittedAt: startedAt.add(const Duration(hours: 11)),
      comment: switch (index % 5) {
        0 => null,
        // Con el separador del dialecto español dentro de la celda: si el
        // escape falla, esta fila parte la hoja en dos columnas de más.
        1 => 'Calentó bien; la batería aguantó toda la noche.',
        2 => 'Sentí frío en las mangas.',
        3 => '',
        _ => 'Cómoda, aunque algo pesada en la espalda.',
      },
    );
  }
}

/// El estudio generado, listo para sembrar o para agregar.
class MockStudy {
  const MockStudy({
    required this.guards,
    required this.sessions,
    required this.samples,
  });

  final List<GuardProfile> guards;
  final List<TestSession> sessions;
  final Map<String, List<ThermalSample>> samples;

  int get sampleCount =>
      samples.values.fold(0, (total, series) => total + series.length);

  int get completedCount => sessions.where((s) => s.isComplete).length;

  int get pendingCount => sessions
      .where((s) => s.status == SessionStatus.pendienteEncuesta)
      .length;

  /// Vuelca el estudio en cualquier implementación del repositorio.
  ///
  /// Sirve igual para el fake en memoria de los widget tests que para el
  /// `ResearchLocalStore` real de una prueba de integración: es el contrato lo
  /// que se cumple, no una clase concreta.
  Future<void> seedInto(ResearchRepository store) async {
    for (final guard in guards) {
      await store.saveGuard(guard);
    }
    for (final session in sessions) {
      await store.saveSession(session);
      final series = samples[session.id];
      if (series != null && series.isNotEmpty) {
        await store.appendSamples(session.id, series);
      }
    }
  }
}
