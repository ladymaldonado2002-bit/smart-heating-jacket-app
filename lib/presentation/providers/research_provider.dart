import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/constants/app_strings.dart';
import '../../core/constants/research_config.dart';
import '../../data/research/csv_report.dart';
import '../../data/research/report_exporter.dart';
import '../../data/research/sheets_sync.dart';
import '../../domain/entities/research/guard_profile.dart';
import '../../domain/entities/research/participant.dart';
import '../../domain/entities/research/study_statistics.dart';
import '../../domain/entities/research/survey.dart';
import '../../domain/entities/research/test_session.dart';
import '../../domain/entities/research/thermal_metrics.dart';
import '../../domain/entities/thermal_sample.dart';
import '../../domain/repositories/chompa_repository.dart';
import '../../domain/repositories/research_repository.dart';

/// En qué punto del protocolo de prueba está la app.
///
/// El flujo del estudio es un único carril: identificarse → usar la prenda →
/// evaluar. Modelarlo como una máquina de estados explícita, y no como una pila
/// de navegación, es lo que impide los dos fallos que arruinarían la muestra:
/// una sesión térmica sin dueño y un turno cerrado sin encuesta.
enum ResearchStage {
  /// Leyendo el disco. Dura un par de frames.
  cargando,

  /// Sin turno abierto: toca el formulario de registro.
  sinTurno,

  /// Turno en curso: la app funciona normal y se acumulan muestras.
  registrando,

  /// Turno cerrado, encuesta pendiente. No se puede salir de aquí sin
  /// contestar o sin descartar la sesión explícitamente.
  encuesta,

  /// Encuesta guardada: pantalla de cierre con el resumen.
  cerrada,
}

/// Orquesta el módulo de recolección de datos.
///
/// Se suscribe al mismo stream de temperatura que el medidor, pero con otro
/// propósito: el `HeaterProvider` muestra el instante y este construye el
/// registro de la jornada. Por eso no se reutiliza `SessionHistoryProvider`,
/// que es una serie continua sin dueño ni encuesta.
///
/// ## Tolerancia a fallos
///
/// Un turno dura doce horas con la app en segundo plano. Se asume que el
/// proceso puede morir en cualquier momento, así que:
///
///   * la cabecera de la sesión se escribe **antes** de empezar a registrar;
///   * las muestras se añaden al fichero en lotes de
///     [ResearchConfig.sampleFlushBatch], nunca sólo en memoria;
///   * `pendienteEncuesta` es un estado persistido, de modo que si la app muere
///     entre el botón y la encuesta, al reabrirla vuelve a la encuesta.
class ResearchProvider extends ChangeNotifier {
  ResearchProvider({
    required ChompaRepository chompa,
    required ResearchRepository store,
    ReportExporter exporter = const ReportExporter(),
    SheetsSync sheets = const SheetsSync(),
    Duration sampleInterval = ResearchConfig.sampleInterval,
    int flushBatch = ResearchConfig.sampleFlushBatch,
  }) : _chompa = chompa,
       _store = store,
       _exporter = exporter,
       _sheets = sheets,
       _sampleInterval = sampleInterval,
       _flushBatch = flushBatch {
    _temperatureSubscription = _chompa.temperature.listen(_onTemperature);
    _liveSubscription = _chompa.isTelemetryLive.listen((value) {
      _isLive = value;
    });
    unawaited(_restore());
  }

  final ChompaRepository _chompa;
  final ResearchRepository _store;
  final ReportExporter _exporter;
  final SheetsSync _sheets;

  /// Cadencia e intervalo de volcado. Parametrizados para que las pruebas no
  /// tengan que esperar quince segundos reales por muestra.
  final Duration _sampleInterval;
  final int _flushBatch;

  StreamSubscription<double>? _temperatureSubscription;
  StreamSubscription<bool>? _liveSubscription;

  ResearchStage _stage = ResearchStage.cargando;
  TestSession? _session;
  List<TestSession> _sessions = const [];
  List<GuardProfile> _guards = const [];

  /// Muestras de la sesión abierta, en memoria, para calcular métricas en vivo
  /// sin releer el fichero en cada frame.
  final List<ThermalSample> _samples = [];

  /// Muestras registradas pero aún no volcadas a disco.
  final List<ThermalSample> _pending = [];

  DateTime? _lastRecordedAt;
  bool _isLive = false;
  bool _isBusy = false;
  bool _isReloading = false;
  String? _error;

  ResearchStage get stage => _stage;

  /// Sesión abierta (en registro o con encuesta pendiente), o `null`.
  TestSession? get session => _session;

  /// Todas las sesiones guardadas, de la más reciente a la más antigua.
  List<TestSession> get sessions => List.unmodifiable(_sessions);

  /// Todos los guardias inscritos, archivados incluidos.
  List<GuardProfile> get guards => List.unmodifiable(_guards);

  /// Los que se ofrecen en la lista de selección al abrir un turno.
  List<GuardProfile> get activeGuards =>
      _guards.where((g) => !g.isArchived).toList();

  /// Agregados del estudio para el panel de la investigadora.
  ///
  /// Se recalcula en cada lectura en lugar de cachearse. Con 30 guardias son
  /// unas pocas decenas de sesiones y cuatro ítems: microsegundos. Una caché
  /// aquí sólo añadiría la posibilidad de enseñar una media vieja después de
  /// borrar una sesión, que es el peor fallo que puede tener este panel.
  StudyStatistics get statistics =>
      StudyStatistics.from(guards: _guards, sessions: _sessions);

  /// Operación de disco o de red en curso: la UI bloquea sus botones.
  bool get isBusy => _isBusy;

  /// Relectura del disco en curso, disparada a mano desde el panel.
  ///
  /// Separado de [isBusy] porque no significa lo mismo para la pantalla: con
  /// `isBusy` hay una escritura a medias y los botones se bloquean; aquí lo
  /// que hay es contenido que se está renovando, y lo que corresponde es
  /// enseñar su esqueleto.
  bool get isReloading => _isReloading;

  /// Último fallo, para mostrarlo una vez y olvidarlo.
  String? get error => _error;

  int get completedCount => _sessions.where((s) => s.isComplete).length;

  int get pendingSurveyCount =>
      _sessions.where((s) => s.status == SessionStatus.pendienteEncuesta).length;

  /// Avance sobre la muestra planificada, acotado a 1.
  double get studyProgress =>
      (completedCount / ResearchConfig.participantTarget).clamp(0.0, 1.0);

  /// Métricas de la sesión abierta, recalculadas sobre lo registrado hasta
  /// ahora. En la sesión cerrada devuelve las que quedaron congeladas.
  ThermalMetrics get liveMetrics => _stage == ResearchStage.registrando
      ? ThermalMetrics.fromSamples(_samples)
      : _session?.metrics ?? ThermalMetrics.empty;

  /// Siguiente código anónimo libre (`G1`, `G2`, …).
  ///
  /// Se deriva del máximo ya usado y no del número de sesiones: si se borra la
  /// G3 por un fallo de campo, la siguiente sigue siendo G6 y no se reutiliza
  /// un código que ya aparece en las notas de la investigadora.
  String get suggestedParticipantCode {
    const prefix = ResearchConfig.participantCodePrefix;
    var highest = 0;

    // Se mira el registro de guardias *y* las sesiones. Un guardia inscrito que
    // todavía no ha hecho su turno ya ocupa su código, y proponérselo al
    // siguiente crearía dos G7 en la misma muestra.
    for (final code in [
      for (final guard in _guards) guard.code,
      for (final session in _sessions) session.participant.code,
    ]) {
      if (!code.startsWith(prefix)) continue;
      final number = int.tryParse(code.substring(prefix.length));
      if (number != null && number > highest) highest = number;
    }
    return '$prefix${highest + 1}';
  }

  // --- Registro de guardias --------------------------------------------------

  /// Inscribe un guardia nuevo y lo devuelve ya persistido.
  Future<GuardProfile> enrollGuard({
    required String fullName,
    required GuardShift shift,
    String? code,
    String? notes,
  }) async {
    final assignedCode = (code ?? suggestedParticipantCode).trim();
    final guard = GuardProfile(
      id: GuardProfile.newId(assignedCode),
      code: assignedCode,
      fullName: fullName.trim(),
      shift: shift,
      enrolledAt: DateTime.now(),
      notes: notes,
    );

    await _guard(() => _store.saveGuard(guard));
    _guards = await _store.loadGuards();
    notifyListeners();
    return guard;
  }

  /// Actualiza un guardia ya inscrito (corregir el nombre, archivarlo).
  Future<void> updateGuard(GuardProfile guard) async {
    await _guard(() => _store.saveGuard(guard));
    _guards = await _store.loadGuards();
    notifyListeners();
  }

  /// Busca el guardia de una instantánea por su código, o lo inscribe.
  ///
  /// Es la costura que mantiene vivo el formulario de registro actual mientras
  /// llega la pantalla de selección: entre por donde entre, ninguna sesión se
  /// crea sin una fila en la tabla de guardias detrás.
  Future<GuardProfile> _resolveGuard(Participant participant) async {
    final normalized = GuardProfile.normalizeCode(participant.code);
    for (final guard in _guards) {
      if (GuardProfile.normalizeCode(guard.code) == normalized) return guard;
    }
    return enrollGuard(
      fullName: participant.fullName,
      code: participant.code,
      shift: GuardShift.noche,
    );
  }

  // --- Ciclo de vida del turno ---------------------------------------------

  Future<void> _restore() async {
    // Los guardias primero: su lectura es la que repara los `guardId` huérfanos
    // de un estudio migrado, y así las sesiones llegan ya con dueño.
    _guards = await _store.loadGuards();
    _sessions = await _store.loadSessions();

    final open = _sessions.firstWhereOrNull(
      (s) => s.status != SessionStatus.completada,
    );

    if (open == null) {
      _stage = ResearchStage.sinTurno;
      notifyListeners();
      return;
    }

    _session = open;

    if (open.status == SessionStatus.pendienteEncuesta) {
      // La app murió entre "Finalizar turno" y la encuesta. Se vuelve a la
      // encuesta con las métricas ya congeladas.
      _stage = ResearchStage.encuesta;
      notifyListeners();
      return;
    }

    // Turno que seguía abierto: se reanuda sobre sus propias muestras para que
    // el promedio de la noche no se parta en dos.
    _samples
      ..clear()
      ..addAll(await _store.loadSamples(open.id));
    _lastRecordedAt = _samples.isEmpty ? null : _samples.last.timestamp;
    _stage = ResearchStage.registrando;
    notifyListeners();
  }

  /// Abre el turno del guardia y empieza a registrar.
  ///
  /// [guard] es el perfil elegido en la lista de selección. Cuando llega `null`
  /// —el formulario de registro clásico— se busca o se inscribe por código, de
  /// modo que la sesión nunca queda sin clave foránea.
  Future<void> startShift(Participant participant, {GuardProfile? guard}) async {
    if (_stage == ResearchStage.registrando) return;

    final owner = guard ?? await _resolveGuard(participant);
    final now = DateTime.now();
    final session = TestSession(
      // Marca de tiempo + código: legible en el nombre del fichero de muestras
      // y único sin necesidad de un generador de UUID.
      id: 's${now.millisecondsSinceEpoch}_${participant.code}',
      guardId: owner.id,
      participant: participant,
      startedAt: now,
      status: SessionStatus.registrando,
      metrics: ThermalMetrics.empty,
      appVersion: AppStrings.version,
    );

    _samples.clear();
    _pending.clear();
    _lastRecordedAt = null;
    _session = session;

    // La cabecera se escribe antes de la primera muestra: si el proceso muere
    // en el minuto uno, queda constancia de que el guardia empezó el turno.
    await _guard(() => _store.saveSession(session));
    _sessions = await _store.loadSessions();

    _stage = ResearchStage.registrando;
    notifyListeners();
  }

  /// Cierra el turno y lleva a la encuesta.
  ///
  /// Apaga la resistencia como primer paso: "finalizar turno" significa que el
  /// guardia se va a quitar la prenda, y dejarla calentando mientras contesta
  /// cuatro preguntas es un riesgo gratuito.
  Future<void> endShift() async {
    final session = _session;
    if (session == null || _stage != ResearchStage.registrando) return;

    _isBusy = true;
    notifyListeners();

    try {
      await _chompa.setHeating(false);
    } catch (_) {
      // El enlace puede estar caído; no es motivo para no cerrar el turno. El
      // hardware apaga la resistencia por su cuenta al perder la conexión.
    }

    await _flushPending();

    final closed = session.copyWith(
      endedAt: DateTime.now(),
      status: SessionStatus.pendienteEncuesta,
      metrics: ThermalMetrics.fromSamples(_samples),
    );

    await _guard(() => _store.saveSession(closed));
    _session = closed;
    _sessions = await _store.loadSessions();

    _isBusy = false;
    _stage = ResearchStage.encuesta;
    notifyListeners();
  }

  /// Guarda la encuesta y cierra la sesión.
  Future<void> submitSurvey(SurveyResponse response) async {
    final session = _session;
    if (session == null || _stage != ResearchStage.encuesta) return;

    _isBusy = true;
    notifyListeners();

    final completed = session.copyWith(
      status: SessionStatus.completada,
      survey: response,
    );

    await _guard(() => _store.saveSession(completed));
    _session = completed;
    _sessions = await _store.loadSessions();

    // Respaldo en línea, si está configurado. Deliberadamente sin `await` en el
    // camino crítico: el guardia no espera a la red para irse a casa.
    if (_sheets.isEnabled) unawaited(_sheets.send(completed));

    _isBusy = false;
    _stage = ResearchStage.cerrada;
    notifyListeners();
  }

  /// Cierra la pantalla de resumen y deja la app lista para el siguiente
  /// guardia.
  void finishAndReset() {
    _session = null;
    _samples.clear();
    _pending.clear();
    _lastRecordedAt = null;
    _stage = ResearchStage.sinTurno;
    notifyListeners();
  }

  /// Descarta la sesión abierta sin guardarla.
  ///
  /// Es para el ensayo de la investigadora y para el turno que se corta por una
  /// razón ajena al prototipo (el guardia se va antes, la prenda se moja). Una
  /// sesión a medias vale menos que ninguna: contamina el promedio con una
  /// jornada que no fue.
  Future<void> discardOpenShift() async {
    final session = _session;
    if (session == null) return;

    await _guard(() => _store.deleteSession(session.id));
    _sessions = await _store.loadSessions();
    finishAndReset();
  }

  // --- Administración del estudio ------------------------------------------

  /// Relee guardias y sesiones del disco.
  ///
  /// La memoria de este provider es la única copia que ve la app, y se escribe
  /// sola en cada operación. Releer hace falta cuando el disco cambió por
  /// fuera de esa ruta: una sesión borrada desde el panel, un `adb push` de la
  /// investigadora, o una escritura que falló a mitad y dejó la memoria por
  /// delante del fichero.
  ///
  /// Los datos anteriores se conservan si la lectura falla: es preferible una
  /// cifra de hace un minuto a un panel vacío que se lea como "no hay datos".
  Future<void> reload() async {
    if (_isReloading) return;
    _isReloading = true;
    _error = null;
    notifyListeners();

    try {
      final guards = await _store.loadGuards();
      final sessions = await _store.loadSessions();
      _guards = guards;
      _sessions = sessions;
    } catch (error) {
      _error = 'No se pudo releer el estudio del teléfono: $error';
      if (kDebugMode) debugPrint('ResearchProvider.reload: $error');
    } finally {
      _isReloading = false;
      notifyListeners();
    }
  }

  Future<void> deleteSession(String sessionId) async {
    await _guard(() => _store.deleteSession(sessionId));
    _sessions = await _store.loadSessions();
    if (_session?.id == sessionId) finishAndReset();
    notifyListeners();
  }

  /// Genera los CSV y abre la hoja de compartición del sistema.
  ///
  /// Devuelve el reporte escrito, o `null` si falló. Exporta **todas** las
  /// sesiones, incluidas las que tienen la encuesta pendiente: que falten
  /// respuestas es información, y esconderlas del reporte haría que la
  /// investigadora no se enterara.
  Future<ExportedReport?> exportReport({
    CsvDialect dialect = CsvDialect.spanishExcel,
  }) async {
    if (_sessions.isEmpty) {
      _error = 'Todavía no hay sesiones registradas.';
      notifyListeners();
      return null;
    }

    _isBusy = true;
    _error = null;
    notifyListeners();

    try {
      return await _exporter.share(
        sessions: _sessions,
        guards: _guards,
        samplesOf: _store.loadSamples,
        dialect: dialect,
      );
    } catch (error) {
      _error = 'No se pudo generar el reporte: $error';
      return null;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  void clearError() {
    if (_error == null) return;
    _error = null;
    notifyListeners();
  }

  // --- Registro de muestras -------------------------------------------------

  void _onTemperature(double celsius) {
    if (_stage != ResearchStage.registrando) return;

    final now = DateTime.now();
    final last = _lastRecordedAt;
    if (last != null && now.difference(last) < _sampleInterval) return;

    _lastRecordedAt = now;
    final sample = ThermalSample(
      timestamp: now,
      celsius: celsius,
      isLive: _isLive,
    );

    _samples.add(sample);
    _pending.add(sample);

    if (_pending.length >= _flushBatch) {
      unawaited(_flushPending());
    }

    notifyListeners();
  }

  Future<void> _flushPending() async {
    final session = _session;
    if (session == null || _pending.isEmpty) return;

    final batch = List<ThermalSample>.of(_pending);
    _pending.clear();
    await _guard(() => _store.appendSamples(session.id, batch));
  }

  /// Ejecuta una escritura reportando el fallo en vez de tirar la app.
  ///
  /// Un disco lleno a las cuatro de la mañana no puede dejar al guardia con una
  /// excepción en pantalla; se registra el error, se avisa y el turno sigue.
  Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      _error = 'No se pudo guardar en el teléfono: $error';
      if (kDebugMode) debugPrint('ResearchProvider: $error');
    }
  }

  @override
  void dispose() {
    _temperatureSubscription?.cancel();
    _liveSubscription?.cancel();
    super.dispose();
  }
}

extension _FirstWhereOrNull<T> on List<T> {
  T? firstWhereOrNull(bool Function(T) test) {
    for (final element in this) {
      if (test(element)) return element;
    }
    return null;
  }
}
