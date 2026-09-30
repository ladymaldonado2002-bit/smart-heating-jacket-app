/// Tipos de fallo que la UI necesita distinguir para ofrecer la acción correcta.
enum ChompaFailureKind {
  /// El usuario negó un permiso, pero se le puede volver a preguntar.
  permissionDenied,

  /// Negado permanentemente ("No volver a preguntar"): hay que ir a Ajustes.
  permissionPermanentlyDenied,

  /// El adaptador Bluetooth del teléfono está apagado.
  bluetoothOff,

  /// El GPS del sistema está apagado (lo exige el escaneo BLE en Android ≤ 11).
  locationServicesOff,

  /// El escaneo terminó sin encontrar ninguna Chompa_Guardia.
  deviceNotFound,

  /// Falló el emparejamiento o se perdió el enlace.
  connectionFailed,

  /// El dispositivo conectado no expone una característica escribible.
  incompatibleFirmware,

  /// No se pudo enviar el comando de calefacción.
  commandFailed,

  /// El teléfono no tiene hardware BLE.
  unsupportedDevice,

  unknown,
}

/// Error de dominio con mensaje ya listo para mostrar al guardia.
class ChompaFailure implements Exception {
  final ChompaFailureKind kind;
  final String message;

  /// Causa original, sólo para logs.
  final Object? cause;

  const ChompaFailure(this.kind, this.message, {this.cause});

  /// `true` si la UI debe ofrecer un botón "Abrir ajustes".
  bool get requiresSettings =>
      kind == ChompaFailureKind.permissionPermanentlyDenied;

  @override
  String toString() => 'ChompaFailure(${kind.name}): $message';
}
