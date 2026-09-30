import '../entities/chompa_device.dart';
import '../entities/connection_status.dart';

/// Contrato que la capa de presentación conoce.
///
/// `BluetoothService` (capa de datos) es la implementación real sobre
/// flutter_blue_plus. Al depender de esta abstracción, los Providers se pueden
/// testear con un fake en memoria y el día que el hardware cambie de transporte
/// (BLE clásico, Wi-Fi, USB) no hay que tocar la UI.
abstract class ChompaRepository {
  /// Estado del enlace. Repite el último valor a cada nuevo suscriptor.
  Stream<ConnectionStatus> get connectionStatus;

  /// Temperatura en ºC medida por el sensor de la chompa.
  ///
  /// Mientras no haya llegado ninguna muestra real emite un valor en reposo;
  /// [isTelemetryLive] es lo que distingue ambos casos.
  Stream<double> get temperature;

  /// Estado confirmado de la resistencia. Se emite `false` de forma defensiva
  /// ante cualquier desconexión.
  Stream<bool> get heating;

  /// `true` desde que llega la primera lectura real del sensor.
  Stream<bool> get isTelemetryLive;

  /// Dispositivo actualmente conectado, o `null`.
  ChompaDevice? get connectedDevice;

  /// Pide permisos, verifica el adaptador y escanea filtrando por nombre.
  ///
  /// Lanza [ChompaFailure] si algún requisito previo falla.
  Future<List<ChompaDevice>> scanForChompas();

  /// Escanea y se conecta sin intervención del usuario con la chompa de señal
  /// más fuerte.
  ///
  /// Es el camino por defecto: el guardia lleva su propia prenda y no debería
  /// tener que elegirla de una lista. El selector manual sólo aparece cuando
  /// hay varias al alcance y se llama explícitamente a [scanForChompas].
  ///
  /// Devuelve el dispositivo conectado; lanza [ChompaFailure] si no encuentra
  /// ninguna o si el enlace no llega a abrirse.
  Future<ChompaDevice> autoConnect();

  Future<void> connect(ChompaDevice device);

  Future<void> disconnect();

  /// Envía '1' o '0' a la característica de comandos.
  Future<void> setHeating(bool enabled);

  Future<void> dispose();
}
