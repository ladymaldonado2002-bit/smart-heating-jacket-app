/// Un wearable descubierto durante el escaneo.
///
/// Entidad pura: no expone tipos de flutter_blue_plus, de modo que los
/// Providers y la UI puedan usarla sin conocer el SDK de Bluetooth.
class ChompaDevice {
  /// Identificador de la radio (MAC en Android, UUID en iOS).
  final String id;

  final String name;

  /// Intensidad de señal en dBm. Menos negativo = más cerca.
  final int rssi;

  const ChompaDevice({
    required this.id,
    required this.name,
    required this.rssi,
  });

  /// Barras de señal (0-4) para representar la cercanía sin mostrar dBm.
  int get signalBars {
    if (rssi >= -60) return 4;
    if (rssi >= -70) return 3;
    if (rssi >= -80) return 2;
    if (rssi >= -90) return 1;
    return 0;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is ChompaDevice && other.id == id);

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'ChompaDevice($name, $id, $rssi dBm)';
}
