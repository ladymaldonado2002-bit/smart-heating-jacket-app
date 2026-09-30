import 'dart:async';

import 'package:chompa_app/domain/entities/chompa_device.dart';
import 'package:chompa_app/domain/entities/connection_status.dart';
import 'package:chompa_app/domain/repositories/chompa_repository.dart';

/// Doble en memoria de [ChompaRepository].
///
/// Es la razón de ser de la abstracción del dominio: permite probar las
/// pantallas completas sin radio Bluetooth ni hardware conectado.
class FakeChompaRepository implements ChompaRepository {
  final _status = StreamController<ConnectionStatus>.broadcast();
  final _temperature = StreamController<double>.broadcast();
  final _heating = StreamController<bool>.broadcast();
  final _telemetryLive = StreamController<bool>.broadcast();

  ChompaDevice? _connected;

  /// Comandos que habrían viajado al ESP32, en orden.
  final List<bool> sentCommands = [];

  @override
  Stream<ConnectionStatus> get connectionStatus => _status.stream;

  @override
  Stream<double> get temperature => _temperature.stream;

  @override
  Stream<bool> get heating => _heating.stream;

  @override
  Stream<bool> get isTelemetryLive => _telemetryLive.stream;

  @override
  ChompaDevice? get connectedDevice => _connected;

  @override
  Future<List<ChompaDevice>> scanForChompas() async => const [
    ChompaDevice(id: 'AA:BB:CC:DD:EE:FF', name: 'Chompa_Guardia', rssi: -52),
  ];

  @override
  Future<ChompaDevice> autoConnect() async {
    final device = (await scanForChompas()).first;
    await connect(device);
    return device;
  }

  @override
  Future<void> connect(ChompaDevice device) async {
    _connected = device;
    _status.add(ConnectionStatus.connected);
    _heating.add(false);
  }

  @override
  Future<void> disconnect() async {
    _connected = null;
    _heating.add(false);
    _status.add(ConnectionStatus.idle);
  }

  @override
  Future<void> setHeating(bool enabled) async {
    sentCommands.add(enabled);
    _heating.add(enabled);
  }

  void emitTemperature(double celsius) => _temperature.add(celsius);

  /// Simula la llegada (o la pérdida) de lecturas reales del sensor.
  void emitTelemetryLive(bool isLive) => _telemetryLive.add(isLive);

  @override
  Future<void> dispose() async {
    await _status.close();
    await _temperature.close();
    await _heating.close();
    await _telemetryLive.close();
  }
}
