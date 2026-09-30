import 'dart:async';

import 'package:chompa_app/domain/entities/research/guard_profile.dart';
import 'package:chompa_app/domain/entities/research/test_session.dart';

import 'fake_research_store.dart';

/// Almacén del estudio cuya lectura se puede retener a voluntad.
///
/// [FakeResearchStore] resuelve en el mismo microtask, así que los estados
/// intermedios —el esqueleto del panel mientras se relee el disco— no llegan a
/// pintarse nunca. Con esto se pueden observar.
///
/// La retención es opt-in ([holdNext]) para que la carga inicial del provider,
/// que ocurre en su constructor, siga siendo instantánea y no deje colgada a la
/// prueba antes de empezar.
class HoldableResearchStore extends FakeResearchStore {
  Completer<void>? _gate;

  /// Hace fallar la siguiente lectura, una sola vez.
  bool failNext = false;

  /// Deja en suspenso las lecturas siguientes hasta [release].
  void holdNext() => _gate ??= Completer<void>();

  void release() {
    _gate?.complete();
    _gate = null;
  }

  Future<void> _wait() async {
    final gate = _gate;
    if (gate != null) await gate.future;
    if (failNext) {
      failNext = false;
      throw StateError('disco ilegible');
    }
  }

  @override
  Future<List<GuardProfile>> loadGuards() async {
    await _wait();
    return super.loadGuards();
  }

  @override
  Future<List<TestSession>> loadSessions() async {
    await _wait();
    return super.loadSessions();
  }
}
