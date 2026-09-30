import 'package:chompa_app/data/research/research_local_store.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import '../test/support/study_mother.dart';

/// Herramienta de campo, no una prueba: siembra 35 guardias simulados en el
/// almacén **real** del teléfono para poder mirar el panel con volumen.
///
/// La prueba de estrés de `test/study_stress_test.dart` ya comprueba por código
/// que nada desborda. Esto cubre lo otro que pide una auditoría: abrir la app en
/// el teléfono y *ver* el mapa de calor lleno, la lista de treinta y cinco
/// nombres y el reporte exportado desde la hoja de compartición del sistema.
///
/// ## Siembra
///
/// ```
/// flutter test integration_test/seed_mock_study.dart -d <id> --plain-name sembrar
/// ```
///
/// ## Limpieza — obligatoria antes del trabajo de campo real
///
/// ```
/// flutter test integration_test/seed_mock_study.dart -d <id> --plain-name limpiar
/// ```
///
/// ## Por qué no contamina el estudio de verdad
///
/// Los códigos simulados llevan el prefijo `SIM` (`SIM1`…`SIM35`) y los
/// identificadores empiezan por `g_mock_` / `s_mock_`. Tres consecuencias:
/// no colisionan con los `G1`…`G8` de campo; no entran en el cálculo del
/// siguiente código libre, que sólo mira los que empiezan por `G`; y la
/// limpieza puede borrar exactamente lo sembrado sin tocar una sola noche real.
///
/// Aun así: **no se siembra en el teléfono que ya tiene datos de campo.** El
/// panel de la investigadora sumaría los simulados a sus medias mientras estén
/// puestos, y una captura de pantalla tomada en ese estado no es evidencia de
/// nada.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const mockGuardPrefix = 'g_mock_';
  const mockSessionPrefix = 's_mock_';

  testWidgets('sembrar estudio simulado de 35 guardias', (tester) async {
    final store = ResearchLocalStore();
    final study = StudyMother.build(guardCount: 35, codePrefix: 'SIM');

    await study.seedInto(store);

    final guards = await store.loadGuards();
    final sessions = await store.loadSessions();

    expect(
      guards.where((g) => g.id.startsWith(mockGuardPrefix)),
      hasLength(35),
    );
    expect(
      sessions.where((s) => s.id.startsWith(mockSessionPrefix)),
      hasLength(study.sessions.length),
    );

    debugPrint(
      'Sembrado: ${study.guards.length} guardias, '
      '${study.sessions.length} sesiones (${study.completedCount} completadas, '
      '${study.pendingCount} sin encuesta), ${study.sampleCount} muestras.\n'
      'Abre la app → Panel de la investigadora → VER RESULTADOS.',
    );
  });

  testWidgets('limpiar estudio simulado', (tester) async {
    final store = ResearchLocalStore();

    final sessions = await store.loadSessions();
    for (final session in sessions) {
      if (session.id.startsWith(mockSessionPrefix)) {
        await store.deleteSession(session.id);
      }
    }

    final guards = await store.loadGuards();
    for (final guard in guards) {
      if (guard.id.startsWith(mockGuardPrefix)) {
        await store.deleteGuard(guard.id);
      }
    }

    // Se relee para acreditar que no queda nada simulado y que lo real sigue.
    final remainingGuards = await store.loadGuards();
    final remainingSessions = await store.loadSessions();

    expect(remainingGuards.any((g) => g.id.startsWith(mockGuardPrefix)), isFalse);
    expect(
      remainingSessions.any((s) => s.id.startsWith(mockSessionPrefix)),
      isFalse,
    );

    debugPrint(
      'Limpieza completa. Quedan ${remainingGuards.length} guardias y '
      '${remainingSessions.length} sesiones reales.',
    );
  });
}
