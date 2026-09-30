/// Contrato BLE acordado con el firmware del ESP32.
///
/// Se mantienen como `String` (y no como `Guid` de flutter_blue_plus) para que
/// la capa `core` no dependa del SDK de hardware. La conversión ocurre en
/// `data/services/bluetooth_service.dart`.
class BleConstants {
  const BleConstants._();

  /// Nombre exacto que anuncia el wearable (`BLEDevice::init("Chompa_Guardia")`).
  static const String targetDeviceName = 'Chompa_Guardia';

  /// Servicio GATT que publica el ESP32.
  static const String serviceUuid = '4fafc201-1fb5-459e-8fcc-c5c9c331914b';

  /// Característica de telemetría (chompa → app): Read + Notify.
  ///
  /// El firmware escribe la temperatura como texto plano (`"25.50"`), así que
  /// el payload llega en UTF-8 y no como float binario.
  static const String telemetryCharacteristicUuid =
      'beb5483e-36e1-4688-b7f5-ea07361b26a8';

  /// Característica de escritura (app → chompa). Recibiría los comandos.
  ///
  /// El firmware actual **sólo** publica la de telemetría, por eso queda en
  /// `null`: no se inventa un UUID que el ESP32 no expone. Mientras tanto
  /// `BluetoothService` usa como canal de comandos la primera característica
  /// escribible que descubra, y si no hay ninguna el fallo se reporta al pulsar
  /// el interruptor, no al conectar (la temperatura debe seguir llegando).
  ///
  /// Cuando el firmware añada el canal, basta con poner aquí su UUID.
  static const String? commandCharacteristicUuid = null;

  /// Comandos de texto plano hacia la resistencia calefactora.
  static const String commandHeatOn = '1';
  static const String commandHeatOff = '0';

  static const Duration scanTimeout = Duration(seconds: 12);
  static const Duration connectTimeout = Duration(seconds: 20);

  /// Cadencia con la que el ESP32 notifica la temperatura. Sólo se usa como
  /// referencia para detectar lecturas obsoletas.
  static const Duration telemetryTick = Duration(seconds: 1);

  /// Límites del termostato usados por el indicador visual.
  static const double minTemperature = 10.0;
  static const double maxTemperature = 50.0;

  /// Umbral a partir del cual la UI advierte de sobrecalentamiento.
  static const double warningTemperature = 45.0;
}
