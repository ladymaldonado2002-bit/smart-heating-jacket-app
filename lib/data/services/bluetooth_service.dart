import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;

// Se importa con prefijo porque flutter_blue_plus también exporta un tipo
// llamado `BluetoothService` (el servicio GATT). El prefijo evita la colisión
// y deja claro qué línea habla con el SDK.
import 'package:flutter_blue_plus/flutter_blue_plus.dart' as fbp;

import '../../core/constants/ble_constants.dart';
import '../../domain/entities/chompa_device.dart';
import '../../domain/entities/chompa_failure.dart';
import '../../domain/entities/connection_status.dart';
import '../../domain/repositories/chompa_repository.dart';
import 'permission_service.dart';
import 'replay_controller.dart';

/// Implementación de [ChompaRepository] sobre flutter_blue_plus.
///
/// Responsabilidades:
///   1. Permisos + estado del adaptador antes de cualquier operación.
///   2. Escaneo filtrado por el nombre `Chompa_Guardia`.
///   3. Conexión, descubrimiento de servicios GATT y cacheo de características.
///   4. Envío de los comandos de texto '1' / '0'.
///   5. Publicación de la temperatura **real** que notifica el ESP32.
///
/// Aquí ya no hay ningún modelo térmico simulado: la única fuente de
/// temperatura es la característica de telemetría del wearable. Mientras no
/// llegue la primera muestra, [isTelemetryLive] emite `false` y la UI muestra
/// el estado "sin lectura" en lugar de un número inventado.
///
/// Todo error del SDK se traduce a [ChompaFailure]; hacia arriba no se filtra
/// ni una excepción de flutter_blue_plus.
class BluetoothService implements ChompaRepository {
  BluetoothService({
    PermissionService permissionService = const PermissionService(),
  }) : _permissions = permissionService;

  final PermissionService _permissions;

  final _status = ReplayController<ConnectionStatus>(ConnectionStatus.idle);
  final _temperature = ReplayController<double>(_restingTemperature);
  final _heating = ReplayController<bool>(false);
  final _telemetryLive = ReplayController<bool>(false);

  fbp.BluetoothDevice? _device;
  ChompaDevice? _connectedDevice;

  /// app → chompa. Recibe '1' / '0'. `null` si el firmware no expone canal de
  /// escritura: en ese caso la app queda como monitor de temperatura.
  fbp.BluetoothCharacteristic? _commandCharacteristic;

  /// chompa → app. Publica la temperatura medida.
  fbp.BluetoothCharacteristic? _telemetryCharacteristic;

  StreamSubscription<fbp.BluetoothConnectionState>? _connectionSubscription;
  StreamSubscription<List<int>>? _telemetrySubscription;

  bool _disposed = false;

  /// Valor en reposo del indicador mientras no hay ninguna lectura real.
  ///
  /// No es una simulación: es un valor fijo y neutro que sólo evita que el
  /// medidor arranque vacío. La UI lo distingue con [isTelemetryLive].
  static const double _restingTemperature = 16.0;

  /// Ventana de silencio tras el último hallazgo para dar por cerrado el
  /// escaneo antes del timeout completo. Acorta la espera del guardia.
  static const Duration _scanSettleWindow = Duration(milliseconds: 1800);

  // --- Streams públicos -----------------------------------------------------

  @override
  Stream<ConnectionStatus> get connectionStatus => _status.stream;

  @override
  Stream<double> get temperature => _temperature.stream;

  @override
  Stream<bool> get heating => _heating.stream;

  @override
  Stream<bool> get isTelemetryLive => _telemetryLive.stream;

  @override
  ChompaDevice? get connectedDevice => _connectedDevice;

  // --- Escaneo --------------------------------------------------------------

  @override
  Future<List<ChompaDevice>> scanForChompas() async {
    if (_status.value.isBusy) return const [];

    await _permissions.ensureBluetoothPermissions();
    await _ensureAdapterReady();

    _status.add(ConnectionStatus.scanning);

    final found = <String, ChompaDevice>{};
    final settled = Completer<void>();
    Timer? settleTimer;
    StreamSubscription<List<fbp.ScanResult>>? subscription;

    try {
      subscription = fbp.FlutterBluePlus.scanResults.listen((results) {
        var discoveredSomethingNew = false;

        for (final result in results) {
          final device = _toChompaDevice(result);
          if (device == null) continue;
          discoveredSomethingNew |= !found.containsKey(device.id);
          found[device.id] = device;
        }

        // Reinicia la ventana de silencio cada vez que aparece uno nuevo, para
        // no cortar el escaneo mientras siguen llegando chompas.
        if (discoveredSomethingNew) {
          settleTimer?.cancel();
          settleTimer = Timer(_scanSettleWindow, () {
            if (!settled.isCompleted) settled.complete();
          });
        }
      });

      await fbp.FlutterBluePlus.startScan(
        // Filtro nativo por nombre: en Android lo aplica el propio stack BLE,
        // así el teléfono ni despierta la app por los demás anuncios.
        //
        // Se filtra por nombre y no por `withServices`: el ESP32 sólo mete el
        // UUID del servicio en el paquete de anuncio si el sketch llama a
        // `advertising->addServiceUUID(...)`, y filtrar por algo que puede no
        // venir anunciado dejaría el escaneo permanentemente vacío. El UUID sí
        // se verifica tras conectar, en `_discoverCharacteristics`.
        withNames: const [BleConstants.targetDeviceName],
        timeout: BleConstants.scanTimeout,
      );

      // Lo que ocurra primero: ventana de silencio o fin del timeout.
      await Future.any([
        settled.future,
        fbp.FlutterBluePlus.isScanning.where((scanning) => !scanning).first,
      ]);
    } on ChompaFailure {
      rethrow;
    } catch (error, stackTrace) {
      _log('scanForChompas falló', error, stackTrace);
      throw _mapScanError(error);
    } finally {
      settleTimer?.cancel();
      await subscription?.cancel();
      await _stopScanQuietly();
      if (_status.value == ConnectionStatus.scanning) {
        _status.add(ConnectionStatus.idle);
      }
    }

    if (found.isEmpty) {
      throw const ChompaFailure(
        ChompaFailureKind.deviceNotFound,
        'No se encontró ninguna chompa cerca. Verifica que esté encendida y '
        'a menos de 10 metros.',
      );
    }

    // La más cercana primero: es casi siempre la que lleva puesta el guardia.
    final devices = found.values.toList()
      ..sort((a, b) => b.rssi.compareTo(a.rssi));
    return devices;
  }

  /// Convierte un resultado del SDK en entidad de dominio, o `null` si el
  /// anuncio no corresponde a una chompa.
  ChompaDevice? _toChompaDevice(fbp.ScanResult result) {
    final advertisedName = result.advertisementData.advName;
    final platformName = result.device.platformName;
    final name = advertisedName.isNotEmpty ? advertisedName : platformName;

    // Si el anuncio trae nombre, se revalida en Dart (el filtro nativo no
    // aplica igual en todas las plataformas). Si viene vacío se acepta: ya
    // pasó el filtro del sistema y el nombre real llegará tras conectar.
    if (name.isNotEmpty && name != BleConstants.targetDeviceName) return null;

    return ChompaDevice(
      id: result.device.remoteId.str,
      name: name.isNotEmpty ? name : BleConstants.targetDeviceName,
      rssi: result.rssi,
    );
  }

  // --- Conexión -------------------------------------------------------------

  @override
  Future<ChompaDevice> autoConnect() async {
    // `scanForChompas` ya devuelve la lista ordenada por señal y lanza
    // `deviceNotFound` si no hay ninguna, así que aquí sólo vive la política:
    // sin preguntar nada, se conecta con la chompa más cercana.
    final devices = await scanForChompas();
    final target = devices.first;
    await connect(target);
    return target;
  }

  @override
  Future<void> connect(ChompaDevice device) async {
    if (_status.value.isBusy) return;

    await _permissions.ensureBluetoothPermissions();
    await _ensureAdapterReady();

    _status.add(ConnectionStatus.connecting);
    final target = fbp.BluetoothDevice.fromId(device.id);

    try {
      await _stopScanQuietly();

      await target.connect(
        // flutter_blue_plus 2.x exige declarar la licencia de uso.
        // `nonprofit` cubre desarrollo, prototipos y uso educativo; para
        // distribuir la chompa comercialmente hay que pasar a
        // `License.commercial` y adquirir la licencia del paquete.
        license: fbp.License.nonprofit,
        timeout: BleConstants.connectTimeout,
        mtu: 512,
      );

      _device = target;
      _connectedDevice = device;

      // Escucha de caídas del enlace: un guardia no puede quedarse creyendo
      // que la calefacción sigue encendida cuando el cable ya se soltó.
      await _connectionSubscription?.cancel();
      _connectionSubscription = target.connectionState.listen((state) {
        if (state == fbp.BluetoothConnectionState.disconnected) {
          _handleUnexpectedDisconnect();
        }
      });

      await _discoverCharacteristics(target);

      _status.add(ConnectionStatus.connected);
      _heating.add(false);

      // `_discoverCharacteristics` garantiza que la telemetría existe: si no,
      // ya habría lanzado `incompatibleFirmware`.
      await _subscribeToTelemetry(_telemetryCharacteristic!);
    } on ChompaFailure {
      await _tearDown();
      _status.add(ConnectionStatus.idle);
      rethrow;
    } catch (error, stackTrace) {
      _log('connect falló', error, stackTrace);
      await _tearDown();
      _status.add(ConnectionStatus.idle);
      throw ChompaFailure(
        ChompaFailureKind.connectionFailed,
        'No se pudo conectar con la chompa. Acércate al dispositivo e '
        'inténtalo de nuevo.',
        cause: error,
      );
    }
  }

  /// Localiza las características del contrato dentro del servicio del ESP32.
  ///
  /// La **telemetría es obligatoria**: sin ella la app no tiene nada que
  /// mostrar y conectar no aporta valor. El canal de comandos es opcional,
  /// porque el firmware actual sólo publica temperatura; si falta, la app
  /// queda como monitor y el fallo se reporta al intentar encender, no aquí.
  Future<void> _discoverCharacteristics(fbp.BluetoothDevice device) async {
    final services = await device.discoverServices();

    final serviceUuid = fbp.Guid(BleConstants.serviceUuid);
    final telemetryUuid = fbp.Guid(BleConstants.telemetryCharacteristicUuid);
    final commandUuidText = BleConstants.commandCharacteristicUuid;
    final commandUuid = commandUuidText == null
        ? null
        : fbp.Guid(commandUuidText);

    // El servicio del contrato se recorre primero para que, si el ESP32 expone
    // además servicios genéricos, los fallbacks salgan siempre del nuestro.
    final ordered = [
      ...services.where((service) => service.uuid == serviceUuid),
      ...services.where((service) => service.uuid != serviceUuid),
    ];

    fbp.BluetoothCharacteristic? telemetry;
    fbp.BluetoothCharacteristic? command;
    fbp.BluetoothCharacteristic? notifiableFallback;
    fbp.BluetoothCharacteristic? writableFallback;

    for (final service in ordered) {
      for (final characteristic in service.characteristics) {
        final properties = characteristic.properties;

        if (characteristic.uuid == telemetryUuid) telemetry ??= characteristic;
        if (commandUuid != null && characteristic.uuid == commandUuid) {
          command ??= characteristic;
        }

        if (properties.notify || properties.indicate) {
          notifiableFallback ??= characteristic;
        }
        if (properties.write || properties.writeWithoutResponse) {
          writableFallback ??= characteristic;
        }
      }
    }

    _telemetryCharacteristic = telemetry ?? notifiableFallback;
    _commandCharacteristic = command ?? writableFallback;

    if (_telemetryCharacteristic == null) {
      throw const ChompaFailure(
        ChompaFailureKind.incompatibleFirmware,
        'El dispositivo no publica la temperatura. Revisa la versión del '
        'firmware de la chompa.',
      );
    }

    if (telemetry == null) {
      _log(
        'UUID de telemetría no encontrada; usando fallback '
        '${_telemetryCharacteristic!.uuid}',
      );
    }
    if (_commandCharacteristic == null) {
      _log('El firmware no expone canal de comandos: modo sólo lectura.');
    }
  }

  @override
  Future<void> disconnect() async {
    if (_device == null) return;

    _status.add(ConnectionStatus.disconnecting);
    try {
      // Apagado defensivo: nunca dejar la resistencia activa sin supervisión.
      if (_heating.value) {
        await _writeCommand(BleConstants.commandHeatOff);
      }
      await _device?.disconnect();
    } catch (error, stackTrace) {
      _log('disconnect falló', error, stackTrace);
    } finally {
      await _tearDown();
      _status.add(ConnectionStatus.idle);
    }
  }

  /// El enlace cayó sin que el usuario lo pidiera (fuera de rango, batería).
  void _handleUnexpectedDisconnect() {
    if (_disposed || _status.value == ConnectionStatus.disconnecting) return;
    unawaited(_tearDown());
    _status.add(ConnectionStatus.idle);
  }

  /// Libera radio, suscripciones y estado, dejando la instancia lista para
  /// reconectar.
  Future<void> _tearDown() async {
    await _connectionSubscription?.cancel();
    _connectionSubscription = null;
    await _telemetrySubscription?.cancel();
    _telemetrySubscription = null;

    _commandCharacteristic = null;
    _telemetryCharacteristic = null;
    _device = null;
    _connectedDevice = null;

    _heating.add(false);
    // La telemetría se marca como no viva ANTES de reponer el valor en reposo,
    // para que la UI nunca llegue a pintar los 16 ºC como si fueran lectura.
    _telemetryLive.add(false);
    _temperature.add(_restingTemperature);
  }

  // --- Comandos -------------------------------------------------------------

  @override
  Future<void> setHeating(bool enabled) async {
    if (!_status.value.isConnected) {
      throw const ChompaFailure(
        ChompaFailureKind.connectionFailed,
        'Conecta la chompa antes de encender la calefacción.',
      );
    }

    if (_commandCharacteristic == null) {
      throw const ChompaFailure(
        ChompaFailureKind.incompatibleFirmware,
        'Esta chompa sólo está enviando temperatura: su firmware todavía no '
        'acepta comandos de encendido.',
      );
    }

    final command = enabled
        ? BleConstants.commandHeatOn
        : BleConstants.commandHeatOff;

    try {
      await _writeCommand(command);
      _heating.add(enabled);
    } catch (error, stackTrace) {
      _log('setHeating($enabled) falló', error, stackTrace);
      throw ChompaFailure(
        ChompaFailureKind.commandFailed,
        enabled
            ? 'No se pudo encender la calefacción. Revisa la conexión.'
            : 'No se pudo apagar la calefacción. Revisa la conexión.',
        cause: error,
      );
    }
  }

  /// Escribe el comando como texto UTF-8, tal como lo lee el ESP32.
  Future<void> _writeCommand(String command) async {
    final characteristic = _commandCharacteristic;
    if (characteristic == null) return;

    final properties = characteristic.properties;
    // Con respuesta cuando el firmware lo soporta: confirma que el ESP32 lo
    // recibió, lo que importa al apagar una resistencia.
    final withoutResponse =
        !properties.write && properties.writeWithoutResponse;

    await characteristic.write(
      utf8.encode(command),
      withoutResponse: withoutResponse,
    );
  }

  // --- Temperatura ----------------------------------------------------------

  /// Abre el canal de telemetría: una lectura inicial y luego notificaciones.
  Future<void> _subscribeToTelemetry(
    fbp.BluetoothCharacteristic characteristic,
  ) async {
    // La característica es Read + Notify. Se lee una vez al conectar para que
    // el medidor muestre un valor real de inmediato, sin el hueco de hasta un
    // segundo que hay hasta la primera notificación.
    if (characteristic.properties.read) {
      try {
        _publishReading(await characteristic.read());
      } catch (error, stackTrace) {
        _log('Lectura inicial de telemetría falló', error, stackTrace);
      }
    }

    try {
      await characteristic.setNotifyValue(true);
      await _telemetrySubscription?.cancel();
      _telemetrySubscription = characteristic.onValueReceived.listen(
        _publishReading,
      );
    } catch (error, stackTrace) {
      // Sin notificaciones el valor se quedaría congelado en la lectura
      // inicial, así que conviene que quede en el log.
      _log('No se pudo suscribir a la telemetría', error, stackTrace);
    }
  }

  /// Convierte el payload del ESP32 y lo publica en el stream de temperatura.
  void _publishReading(List<int> bytes) {
    final reading = _parseTemperature(bytes);
    if (reading == null) {
      _log('Payload de telemetría no interpretable: $bytes');
      return;
    }

    // La primera muestra real es la que cambia el discurso de la UI: a partir
    // de aquí el número que se ve viene del sensor.
    if (!_telemetryLive.value) _telemetryLive.add(true);

    // Una décima basta para un termostato textil y evita repintar el medidor
    // por el ruido del sensor en la segunda decimal.
    _temperature.add(double.parse(reading.toStringAsFixed(1)));
  }

  /// Interpreta el payload del ESP32.
  ///
  /// El contrato es texto plano (`"25.50"`). Se aceptan además las variantes
  /// que suelen aparecer al iterar el firmware (`"T:25.5"`, `"25,5 C"`) y, como
  /// último recurso, dos bytes en centigrados x100 little-endian.
  double? _parseTemperature(List<int> bytes) {
    if (bytes.isEmpty) return null;

    try {
      final text = utf8.decode(bytes, allowMalformed: true);
      final match = RegExp(r'-?\d+([.,]\d+)?').firstMatch(text);
      if (match != null) {
        final value = double.tryParse(match.group(0)!.replaceAll(',', '.'));
        if (value != null && _isPlausible(value)) return value;
      }
    } catch (_) {
      // Payload binario: se intenta la ruta numérica.
    }

    if (bytes.length >= 2) {
      final raw = bytes[0] | (bytes[1] << 8);
      // Complemento a dos por si el sensor reporta bajo cero.
      final signed = raw > 0x7FFF ? raw - 0x10000 : raw;
      final value = signed / 100.0;
      if (_isPlausible(value)) return value;
    }

    return null;
  }

  bool _isPlausible(double celsius) => celsius > -40 && celsius < 150;

  // --- Utilidades -----------------------------------------------------------

  /// Verifica que el teléfono tenga BLE y el adaptador encendido.
  Future<void> _ensureAdapterReady() async {
    if (!await fbp.FlutterBluePlus.isSupported) {
      throw const ChompaFailure(
        ChompaFailureKind.unsupportedDevice,
        'Este teléfono no es compatible con Bluetooth de baja energía.',
      );
    }

    final state = await fbp.FlutterBluePlus.adapterState.first;
    if (state != fbp.BluetoothAdapterState.on) {
      throw const ChompaFailure(
        ChompaFailureKind.bluetoothOff,
        'El Bluetooth está apagado. Actívalo para buscar la chompa.',
      );
    }
  }

  Future<void> _stopScanQuietly() async {
    if (!fbp.FlutterBluePlus.isScanningNow) return;
    try {
      await fbp.FlutterBluePlus.stopScan();
    } catch (error, stackTrace) {
      _log('stopScan falló', error, stackTrace);
    }
  }

  /// Traduce los errores del SDK durante el escaneo a fallos de dominio.
  ChompaFailure _mapScanError(Object error) {
    final description = error is fbp.FlutterBluePlusException
        ? (error.description ?? '').toLowerCase()
        : error.toString().toLowerCase();

    if (description.contains('location') && description.contains('service')) {
      return ChompaFailure(
        ChompaFailureKind.locationServicesOff,
        'Activa la ubicación del teléfono: Android la exige para buscar '
        'dispositivos Bluetooth cercanos.',
        cause: error,
      );
    }

    if (description.contains('permission')) {
      return ChompaFailure(
        ChompaFailureKind.permissionDenied,
        'Faltan permisos de Bluetooth o de ubicación para poder escanear.',
        cause: error,
      );
    }

    if (description.contains('bluetooth must be turned on') ||
        description.contains('adapter')) {
      return ChompaFailure(
        ChompaFailureKind.bluetoothOff,
        'El Bluetooth está apagado. Actívalo para buscar la chompa.',
        cause: error,
      );
    }

    return ChompaFailure(
      ChompaFailureKind.unknown,
      'No se pudo completar la búsqueda. Inténtalo de nuevo.',
      cause: error,
    );
  }

  void _log(String message, [Object? error, StackTrace? stackTrace]) {
    developer.log(
      message,
      name: 'BluetoothService',
      error: error,
      stackTrace: stackTrace,
    );
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    await _stopScanQuietly();
    await _tearDown();
    await _status.close();
    await _temperature.close();
    await _heating.close();
    await _telemetryLive.close();
  }
}
