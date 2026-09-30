/// Ciclo de vida del enlace con la chompa.
enum ConnectionStatus {
  /// Sin conexión y sin operaciones en curso.
  idle,

  scanning,
  connecting,
  connected,
  disconnecting;

  /// Hay una operación de radio en curso: la UI debe bloquear reintentos.
  bool get isBusy =>
      this == scanning || this == connecting || this == disconnecting;

  bool get isConnected => this == ConnectionStatus.connected;

  String get label => switch (this) {
    ConnectionStatus.idle => 'Desconectado',
    ConnectionStatus.scanning => 'Buscando chompa…',
    ConnectionStatus.connecting => 'Conectando…',
    ConnectionStatus.connected => 'Conectado',
    ConnectionStatus.disconnecting => 'Desconectando…',
  };
}
