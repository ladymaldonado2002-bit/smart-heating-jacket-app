import 'dart:async';

/// `StreamController` de difusión que reemite el último valor a cada nuevo
/// suscriptor.
///
/// Evita traer rxdart sólo por un `BehaviorSubject`: es la única primitiva
/// reactiva que el MVP necesita, y sin ella un widget que se suscribe tarde se
/// quedaría con la pantalla en blanco hasta el siguiente evento.
class ReplayController<T> {
  final StreamController<T> _controller = StreamController<T>.broadcast();
  T _latest;

  ReplayController(T initialValue) : _latest = initialValue;

  T get value => _latest;

  Stream<T> get stream async* {
    yield _latest;
    yield* _controller.stream;
  }

  /// Emite sólo si el valor cambió, para no despertar la UI sin motivo.
  void add(T value) {
    if (_latest == value) return;
    _latest = value;
    if (!_controller.isClosed) _controller.add(value);
  }

  Future<void> close() => _controller.close();
}
