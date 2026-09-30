import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/services/permission_service.dart';
import '../../domain/entities/chompa_device.dart';
import '../../domain/entities/chompa_failure.dart';
import '../../domain/entities/connection_status.dart';
import '../../domain/repositories/chompa_repository.dart';

/// Estado del enlace Bluetooth para la UI.
///
/// Regla del provider: **nunca lanza**. Todo [ChompaFailure] se captura y se
/// expone en [failure] para que la pantalla decida cómo mostrarlo. Así ningún
/// widget necesita un try/catch.
class BluetoothProvider extends ChangeNotifier {
  BluetoothProvider({
    required ChompaRepository repository,
    PermissionService permissionService = const PermissionService(),
  }) : _repository = repository,
       _permissions = permissionService {
    _statusSubscription = _repository.connectionStatus.listen((status) {
      _status = status;
      if (status == ConnectionStatus.idle) _discoveredDevices = const [];
      notifyListeners();
    });
  }

  final ChompaRepository _repository;
  final PermissionService _permissions;
  StreamSubscription<ConnectionStatus>? _statusSubscription;

  ConnectionStatus _status = ConnectionStatus.idle;
  List<ChompaDevice> _discoveredDevices = const [];
  ChompaFailure? _failure;

  /// Cerrojo del auto-conectado. Ver [autoConnect].
  bool _isAutoConnecting = false;

  ConnectionStatus get status => _status;
  bool get isConnected => _status.isConnected;
  bool get isBusy => _status.isBusy;

  /// Resultado del último escaneo, ordenado de la más cercana a la más lejana.
  List<ChompaDevice> get discoveredDevices => _discoveredDevices;

  ChompaDevice? get connectedDevice => _repository.connectedDevice;

  /// Último fallo sin atender. La pantalla lo consume y llama a [clearFailure].
  ChompaFailure? get failure => _failure;

  /// Texto de estado para el encabezado.
  String get statusLabel {
    if (_status.isConnected) {
      final name = connectedDevice?.name;
      return name == null ? _status.label : 'Conectado a $name';
    }
    return _status.label;
  }

  /// Busca chompas cercanas. Devuelve lista vacía si algo falló ([failure]).
  Future<List<ChompaDevice>> scan() async {
    clearFailure();
    try {
      _discoveredDevices = await _repository.scanForChompas();
      notifyListeners();
      return _discoveredDevices;
    } on ChompaFailure catch (failure) {
      _fail(failure);
      return const [];
    } catch (error) {
      _fail(
        ChompaFailure(
          ChompaFailureKind.unknown,
          'Error inesperado durante la búsqueda.',
          cause: error,
        ),
      );
      return const [];
    }
  }

  /// Conecta con un dispositivo concreto. `true` si el enlace quedó abierto.
  Future<bool> connectTo(ChompaDevice device) async {
    clearFailure();
    try {
      await _repository.connect(device);
      // Se consulta el repositorio y no `_status`: éste llega por stream, que
      // se entrega en un microtask posterior y aún podría valer `connecting`.
      return _repository.connectedDevice != null;
    } on ChompaFailure catch (failure) {
      _fail(failure);
      return false;
    } catch (error) {
      _fail(
        ChompaFailure(
          ChompaFailureKind.connectionFailed,
          'Error inesperado al conectar.',
          cause: error,
        ),
      );
      return false;
    }
  }

  /// Camino por defecto de la app: buscar y enlazar la chompa sin preguntar
  /// nada al guardia, que lleva puesta la suya y suele tener guantes.
  ///
  /// [silent] se usa en el intento automático del arranque: si todavía no se
  /// ha puesto la prenda, "no se encontró ninguna chompa" no es un error que
  /// merezca un mensaje, es el estado normal de la app recién abierta. Al
  /// pulsar el botón de conectar se llama con `silent: false` y ahí sí se
  /// reporta.
  ///
  /// Devuelve `true` si el enlace quedó abierto.
  Future<bool> autoConnect({bool silent = false}) async {
    // El escaneo tarda segundos: sin este cerrojo, volver a la pestaña de
    // Inicio mientras se busca dispararía un segundo escaneo en paralelo.
    if (_isAutoConnecting || isBusy || isConnected) return isConnected;

    _isAutoConnecting = true;
    clearFailure();
    try {
      await _repository.autoConnect();
      // Se consulta el repositorio y no `_status`: éste llega por stream, que
      // se entrega en un microtask posterior y aún podría valer `connecting`.
      return _repository.connectedDevice != null;
    } on ChompaFailure catch (failure) {
      if (!silent) _fail(failure);
      return false;
    } catch (error) {
      if (!silent) {
        _fail(
          ChompaFailure(
            ChompaFailureKind.connectionFailed,
            'Error inesperado al conectar con la chompa.',
            cause: error,
          ),
        );
      }
      return false;
    } finally {
      _isAutoConnecting = false;
    }
  }

  Future<void> disconnect() async {
    clearFailure();
    try {
      await _repository.disconnect();
    } on ChompaFailure catch (failure) {
      _fail(failure);
    }
  }

  /// Atajo del caso "No volver a preguntar": lleva a los ajustes de la app.
  Future<void> openSystemSettings() => _permissions.openSettings();

  void clearFailure() {
    if (_failure == null) return;
    _failure = null;
    notifyListeners();
  }

  void _fail(ChompaFailure failure) {
    _failure = failure;
    notifyListeners();
  }

  @override
  void dispose() {
    _statusSubscription?.cancel();
    super.dispose();
  }
}
