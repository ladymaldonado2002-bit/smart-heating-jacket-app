import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../../domain/entities/research/guard_profile.dart';
import '../../domain/entities/research/test_session.dart';
import '../../domain/entities/thermal_sample.dart';
import '../../domain/repositories/research_repository.dart';

/// Almacén del estudio de campo en el sistema de ficheros de la app.
///
/// ## Por qué ficheros y no SharedPreferences
///
/// El historial en vivo ya usa preferencias y le basta, porque guarda una sola
/// serie. Aquí son ocho sesiones de ~2.900 muestras: un único blob JSON de
/// varios megas que habría que decodificar entero para leer una cifra, y
/// reescribir entero para añadir una muestra.
///
/// ## Por qué ficheros y no SQLite
///
/// Se evaluó `sqflite`. Para ocho participantes y un reporte que se tabula en
/// Excel, SQL no aporta ninguna consulta que no se resuelva en memoria, y sí
/// añade un plugin nativo, migraciones de esquema y una base binaria que la
/// investigadora no puede abrir si algo sale mal. Con ficheros, el estudio
/// entero se recupera con un `adb pull` y se lee en un editor de texto.
///
/// El contrato es [ResearchRepository] justamente para que esa decisión sea
/// reversible: migrar a SQLite es escribir otra implementación, sin tocar ni
/// los providers ni las pantallas. Ver la nota de la tesis sobre el esquema
/// relacional equivalente.
///
/// ## Formato
///
/// ```
/// <documentos>/estudio_campo/
///   guards.json            tabla maestra de guardias inscritos
///   sessions.json          cabeceras: guardId, instantánea, métricas, encuesta
///   muestras/<id>.jsonl    una muestra por línea, sólo se añade al final
/// ```
///
/// Los tres ficheros son el equivalente de las tres tablas: `guards.json` es
/// `GuardProfile`, cada entrada de `sessions.json` es una fila de
/// `ThermalSession` con su `SurveyResult` embebido, y cada `.jsonl` es el
/// detalle de muestras de una sesión. La integridad referencial —que ningún
/// `guardId` apunte al vacío— la sostiene [loadGuards], que reconstruye el
/// perfil que falte en lugar de dejar sesiones huérfanas.
///
/// Las cabeceras se escriben con reemplazo atómico (fichero temporal + rename):
/// si el proceso muere a mitad de la escritura, el índice anterior sigue
/// íntegro en lugar de quedar truncado.
class ResearchLocalStore implements ResearchRepository {
  ResearchLocalStore({Directory? root}) : _rootOverride = root;

  static const String _indexFileName = 'sessions.json';
  static const String _guardsFileName = 'guards.json';
  static const String _samplesDirName = 'muestras';
  static const String _rootDirName = 'estudio_campo';

  /// Versión del formato en disco. Si algún día cambia la forma de las
  /// cabeceras, este número es lo que permite migrar en lugar de descartar.
  ///
  /// * 1 — cada sesión llevaba los datos del guardia copiados dentro.
  /// * 2 — tabla de guardias aparte; la sesión apunta con `guardId`. Las
  ///   sesiones de la versión 1 se releen sin tocar el fichero: `fromJson` les
  ///   deriva el `guardId` de su código, y [loadGuards] materializa el perfil
  ///   que les corresponde. Se reescriben solas la próxima vez que se guarden.
  static const int schemaVersion = 2;

  final Directory? _rootOverride;
  Directory? _root;

  /// Serializa todas las escrituras.
  ///
  /// El registro de muestras y un guardado de cabecera disparado por la UI
  /// pueden coincidir; sin esta cadena, dos escrituras del índice podrían
  /// pisarse y perder una sesión entera.
  Future<void> _lock = Future.value();

  Future<T> _serialize<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _lock = _lock.then((_) async {
      try {
        completer.complete(await action());
      } catch (error, stack) {
        completer.completeError(error, stack);
      }
    });
    return completer.future;
  }

  Future<Directory> _resolveRoot() async {
    final cached = _root;
    if (cached != null) return cached;

    final base =
        _rootOverride ?? Directory('${(await getApplicationDocumentsDirectory()).path}/$_rootDirName');
    if (!await base.exists()) await base.create(recursive: true);
    return _root = base;
  }

  Future<File> _indexFile() async =>
      File('${(await _resolveRoot()).path}/$_indexFileName');

  Future<File> _guardsFile() async =>
      File('${(await _resolveRoot()).path}/$_guardsFileName');

  Future<File> _samplesFile(String sessionId) async {
    final dir = Directory('${(await _resolveRoot()).path}/$_samplesDirName');
    if (!await dir.exists()) await dir.create(recursive: true);
    return File('${dir.path}/$sessionId.jsonl');
  }

  // --- Guardias --------------------------------------------------------------

  @override
  Future<List<GuardProfile>> loadGuards() => _serialize(() async {
    final stored = await _readGuards();
    final known = {for (final guard in stored) guard.id};

    // Integridad referencial hacia atrás: cualquier `guardId` que aparezca en
    // una sesión y no tenga perfil se materializa desde la instantánea de esa
    // sesión. Cubre dos casos reales —el estudio migrado desde el esquema 1 y
    // un `guards.json` perdido en un cambio de teléfono— y en ambos el coste de
    // no hacerlo es que las sesiones dejen de aparecer bajo ningún guardia.
    final rebuilt = <GuardProfile>[];
    final seenCodes = <String>{
      for (final guard in stored) GuardProfile.normalizeCode(guard.code),
    };

    // De la sesión más antigua a la más nueva: `_readIndex` las devuelve al
    // revés, y quedarse con la primera que aparezca daría como fecha de alta la
    // última noche del guardia en lugar de la primera.
    for (final session in (await _readIndex()).reversed) {
      if (known.contains(session.guardId)) continue;
      known.add(session.guardId);

      final code = session.participant.code;
      rebuilt.add(
        GuardProfile(
          id: session.guardId,
          // Si el código ya lo usa otro perfil, se marca en lugar de duplicarlo
          // en silencio: dos `G3` distintos en el reporte son diez minutos de
          // desconcierto para quien lo tabule.
          code: seenCodes.add(GuardProfile.normalizeCode(code))
              ? code
              : '$code (dup)',
          fullName: session.participant.fullName,
          shift: GuardShift.rotativo,
          enrolledAt: session.startedAt,
          notes: 'Reconstruido desde la sesión ${session.id}.',
        ),
      );
    }

    if (rebuilt.isEmpty) return _sortGuards(stored);

    final merged = _sortGuards([...stored, ...rebuilt]);
    await _writeGuards(merged);
    return merged;
  });

  @override
  Future<void> saveGuard(GuardProfile guard) => _serialize(() async {
    final guards = await _readGuards();
    final index = guards.indexWhere((g) => g.id == guard.id);
    if (index >= 0) {
      guards[index] = guard;
    } else {
      guards.add(guard);
    }
    await _writeGuards(_sortGuards(guards));
  });

  @override
  Future<void> deleteGuard(String guardId) => _serialize(() async {
    final guards = await _readGuards()..removeWhere((g) => g.id == guardId);
    await _writeGuards(guards);
  });

  Future<List<GuardProfile>> _readGuards() async {
    final file = await _guardsFile();
    if (!await file.exists()) return [];

    try {
      final decoded = jsonDecode(await file.readAsString());
      final raw = decoded is Map<String, dynamic>
          ? decoded['guards'] as List<dynamic>? ?? const []
          : decoded as List<dynamic>;

      final guards = <GuardProfile>[];
      for (final entry in raw) {
        try {
          guards.add(
            GuardProfile.fromJson(Map<String, dynamic>.from(entry as Map)),
          );
        } catch (_) {
          // Un perfil ilegible no puede tumbar a los otros veintinueve.
          continue;
        }
      }
      return guards;
    } on FormatException {
      return [];
    }
  }

  Future<void> _writeGuards(List<GuardProfile> guards) async {
    final file = await _guardsFile();
    final payload = jsonEncode({
      'version': schemaVersion,
      'guards': guards.map((g) => g.toJson()).toList(),
    });

    final temp = File('${file.path}.tmp');
    await temp.writeAsString(payload, flush: true);
    await temp.rename(file.path);
  }

  /// Por antigüedad de alta: el orden en que la investigadora los fue
  /// inscribiendo es el que espera ver en la lista.
  static List<GuardProfile> _sortGuards(List<GuardProfile> guards) =>
      guards..sort((a, b) => a.enrolledAt.compareTo(b.enrolledAt));

  // --- Sesiones --------------------------------------------------------------

  @override
  Future<List<TestSession>> loadSessions() => _serialize(_readIndex);

  Future<List<TestSession>> _readIndex() async {
    final file = await _indexFile();
    if (!await file.exists()) return [];

    try {
      final decoded = jsonDecode(await file.readAsString());
      final raw = decoded is Map<String, dynamic>
          ? decoded['sessions'] as List<dynamic>? ?? const []
          : decoded as List<dynamic>;

      final sessions = <TestSession>[];
      for (final entry in raw) {
        try {
          sessions.add(
            TestSession.fromJson(Map<String, dynamic>.from(entry as Map)),
          );
        } catch (_) {
          // Una cabecera ilegible no puede tumbar las otras siete. Se salta y
          // el resto del estudio sigue disponible.
          continue;
        }
      }

      sessions.sort((a, b) => b.startedAt.compareTo(a.startedAt));
      return sessions;
    } on FormatException {
      return [];
    }
  }

  Future<void> _writeIndex(List<TestSession> sessions) async {
    final file = await _indexFile();
    final payload = jsonEncode({
      'version': schemaVersion,
      'sessions': sessions.map((s) => s.toJson()).toList(),
    });

    final temp = File('${file.path}.tmp');
    await temp.writeAsString(payload, flush: true);
    await temp.rename(file.path);
  }

  @override
  Future<void> saveSession(TestSession session) => _serialize(() async {
    final sessions = await _readIndex();
    final index = sessions.indexWhere((s) => s.id == session.id);
    if (index >= 0) {
      sessions[index] = session;
    } else {
      sessions.add(session);
    }
    sessions.sort((a, b) => b.startedAt.compareTo(a.startedAt));
    await _writeIndex(sessions);
  });

  @override
  Future<void> appendSamples(
    String sessionId,
    List<ThermalSample> samples,
  ) async {
    if (samples.isEmpty) return;

    await _serialize(() async {
      final file = await _samplesFile(sessionId);
      final lines = samples.map((s) => jsonEncode(s.toJson())).join('\n');
      await file.writeAsString(
        '$lines\n',
        mode: FileMode.append,
        flush: true,
      );
    });
  }

  @override
  Future<List<ThermalSample>> loadSamples(String sessionId) =>
      _serialize(() async {
        final file = await _samplesFile(sessionId);
        if (!await file.exists()) return <ThermalSample>[];

        final samples = <ThermalSample>[];
        for (final line in await file.readAsLines()) {
          if (line.trim().isEmpty) continue;
          try {
            samples.add(
              ThermalSample.fromJson(
                Map<String, dynamic>.from(jsonDecode(line) as Map),
              ),
            );
          } catch (_) {
            // Última línea a medio escribir por un cierre forzado: se descarta
            // esa muestra, no las once horas anteriores.
            continue;
          }
        }
        return samples;
      });

  @override
  Future<void> deleteSession(String sessionId) => _serialize(() async {
    final sessions = await _readIndex()
      ..removeWhere((s) => s.id == sessionId);
    await _writeIndex(sessions);

    final file = await _samplesFile(sessionId);
    if (await file.exists()) await file.delete();
  });
}
