import 'dart:convert';
import 'dart:io';

import 'package:chompa_app/data/research/research_local_store.dart';
import 'package:chompa_app/domain/entities/research/guard_profile.dart';
import 'package:flutter_test/flutter_test.dart';

/// Migración del estudio del esquema 1 (guardia copiado dentro de cada sesión)
/// al 2 (tabla de guardias con `guardId`).
///
/// Importa más de lo que parece: cuando esto corra de verdad, el teléfono ya
/// tendrá noches reales de trabajo de campo dentro. Una migración que se lleve
/// por delante la relación entre un guardia y sus turnos no se nota al abrir la
/// app —las sesiones siguen ahí— sino semanas después, al exportar y descubrir
/// que no hay forma de saber cuáles eran del mismo participante.
void main() {
  late Directory root;
  late ResearchLocalStore store;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('thermojacket_migracion_');
    store = ResearchLocalStore(root: root);
  });

  tearDown(() async {
    if (await root.exists()) await root.delete(recursive: true);
  });

  /// Escribe un `sessions.json` con la forma que producía el esquema 1: sin
  /// `guardId` por ninguna parte.
  Future<void> writeLegacyIndex(List<Map<String, dynamic>> sessions) async {
    await File(
      '${root.path}/sessions.json',
    ).writeAsString(jsonEncode({'version': 1, 'sessions': sessions}));
  }

  Map<String, dynamic> legacySession({
    required String id,
    required String code,
    required String name,
    required int startedAt,
  }) => {
    'id': id,
    'participant': {
      'code': code,
      'name': name,
      'date': DateTime(2026, 9, 18).millisecondsSinceEpoch,
      'start': {'h': 19, 'm': 0},
    },
    'startedAt': startedAt,
    'endedAt': startedAt + const Duration(hours: 11).inMilliseconds,
    'status': 'completada',
    'metrics': const <String, dynamic>{},
    'survey': {
      'answers': const {
        'confort_termico': 4,
        'usabilidad': 5,
        'comodidad': 3,
        'seguridad': 4,
      },
      'comment': null,
      'at': startedAt,
    },
    'appVersion': '1.0.0',
  };

  test('una sesión del esquema 1 se lee con guardId derivado de su código', () async {
    await writeLegacyIndex([
      legacySession(
        id: 's1',
        code: 'G3',
        name: 'Ana Luna',
        startedAt: DateTime(2026, 9, 18, 19).millisecondsSinceEpoch,
      ),
    ]);

    final session = (await store.loadSessions()).single;

    expect(session.guardId, GuardProfile.migratedId('G3'));
    expect(session.participant.code, 'G3');
  });

  test('dos noches del mismo código quedan bajo el mismo guardia', () async {
    await writeLegacyIndex([
      legacySession(
        id: 's1',
        code: 'G3',
        name: 'Ana Luna',
        startedAt: DateTime(2026, 9, 18, 19).millisecondsSinceEpoch,
      ),
      legacySession(
        id: 's2',
        code: 'G3',
        name: 'Ana Luna',
        startedAt: DateTime(2026, 9, 25, 19).millisecondsSinceEpoch,
      ),
      legacySession(
        id: 's3',
        code: 'G4',
        name: 'Luis Vera',
        startedAt: DateTime(2026, 9, 19, 19).millisecondsSinceEpoch,
      ),
    ]);

    final sessions = await store.loadSessions();
    final guards = await store.loadGuards();

    expect(sessions.map((s) => s.guardId).toSet(), hasLength(2));
    expect(guards.map((g) => g.code), ['G3', 'G4']);
    expect(guards.first.fullName, 'Ana Luna');
    expect(guards.first.notes, contains('Reconstruido'));
  });

  test('reconstruir los perfiles es idempotente', () async {
    await writeLegacyIndex([
      legacySession(
        id: 's1',
        code: 'G3',
        name: 'Ana Luna',
        startedAt: DateTime(2026, 9, 18, 19).millisecondsSinceEpoch,
      ),
    ]);

    // Tres pasadas: el identificador derivado es determinista, así que la
    // segunda y la tercera reenganchan en lugar de crear un guardia nuevo.
    await store.loadGuards();
    await store.loadGuards();
    final guards = await store.loadGuards();

    expect(guards, hasLength(1));
    expect(guards.single.id, GuardProfile.migratedId('G3'));
  });

  test('los perfiles reconstruidos quedan escritos en disco', () async {
    await writeLegacyIndex([
      legacySession(
        id: 's1',
        code: 'G3',
        name: 'Ana Luna',
        startedAt: DateTime(2026, 9, 18, 19).millisecondsSinceEpoch,
      ),
    ]);

    await store.loadGuards();

    final file = File('${root.path}/guards.json');
    expect(await file.exists(), isTrue);

    // Se relee con otra instancia para descartar que el resultado viviera sólo
    // en la memoria de la primera.
    final reopened = await ResearchLocalStore(root: root).loadGuards();
    expect(reopened.single.code, 'G3');
  });

  test('guarda, actualiza y borra guardias', () async {
    final guard = GuardProfile(
      id: 'g1',
      code: 'G1',
      fullName: 'Juan Pérez',
      shift: GuardShift.noche,
      enrolledAt: DateTime(2026, 9, 1),
    );

    await store.saveGuard(guard);
    expect((await store.loadGuards()).single.fullName, 'Juan Pérez');

    await store.saveGuard(guard.copyWith(fullName: 'Juan Peréz', isArchived: true));
    final updated = (await store.loadGuards()).single;
    expect(updated.fullName, 'Juan Peréz');
    expect(updated.isArchived, isTrue);
    expect(updated.shift, GuardShift.noche);

    await store.deleteGuard('g1');
    expect(await store.loadGuards(), isEmpty);
  });

  test('borrar un guardia no borra sus sesiones', () async {
    // Archivar es la vía para sacar a alguien del estudio; borrar el perfil no
    // puede llevarse por delante once horas de datos térmicos.
    await writeLegacyIndex([
      legacySession(
        id: 's1',
        code: 'G3',
        name: 'Ana Luna',
        startedAt: DateTime(2026, 9, 18, 19).millisecondsSinceEpoch,
      ),
    ]);

    await store.loadGuards();
    await store.deleteGuard(GuardProfile.migratedId('G3'));

    expect(await store.loadSessions(), hasLength(1));
  });

  test('un guards.json corrupto no impide arrancar', () async {
    await File('${root.path}/guards.json').writeAsString('{no es json');

    expect(await store.loadGuards(), isEmpty);
  });
}
