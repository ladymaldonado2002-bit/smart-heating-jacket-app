import 'package:chompa_app/domain/entities/research/guard_profile.dart';
import 'package:chompa_app/domain/entities/research/test_session.dart';
import 'package:chompa_app/domain/entities/thermal_sample.dart';
import 'package:chompa_app/domain/repositories/research_repository.dart';

/// Almacén del estudio en memoria.
///
/// `ResearchLocalStore` necesita `path_provider`, que en un test de widget no
/// tiene plataforma detrás. Este fake cumple el mismo contrato sin tocar disco,
/// que es justamente para lo que existe la abstracción.
class FakeResearchStore implements ResearchRepository {
  final List<TestSession> sessions = [];
  final List<GuardProfile> guards = [];
  final Map<String, List<ThermalSample>> samples = {};

  @override
  Future<List<GuardProfile>> loadGuards() async =>
      List<GuardProfile>.of(guards);

  @override
  Future<void> saveGuard(GuardProfile guard) async {
    final index = guards.indexWhere((g) => g.id == guard.id);
    if (index >= 0) {
      guards[index] = guard;
    } else {
      guards.add(guard);
    }
  }

  @override
  Future<void> deleteGuard(String guardId) async {
    guards.removeWhere((g) => g.id == guardId);
  }

  @override
  Future<List<TestSession>> loadSessions() async =>
      List<TestSession>.of(sessions)
        ..sort((a, b) => b.startedAt.compareTo(a.startedAt));

  @override
  Future<void> saveSession(TestSession session) async {
    final index = sessions.indexWhere((s) => s.id == session.id);
    if (index >= 0) {
      sessions[index] = session;
    } else {
      sessions.add(session);
    }
  }

  @override
  Future<void> appendSamples(
    String sessionId,
    List<ThermalSample> batch,
  ) async {
    samples.putIfAbsent(sessionId, () => []).addAll(batch);
  }

  @override
  Future<List<ThermalSample>> loadSamples(String sessionId) async =>
      List<ThermalSample>.of(samples[sessionId] ?? const []);

  @override
  Future<void> deleteSession(String sessionId) async {
    sessions.removeWhere((s) => s.id == sessionId);
    samples.remove(sessionId);
  }
}
