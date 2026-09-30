import 'dart:io';

import 'package:permission_handler/permission_handler.dart';

import '../../domain/entities/chompa_failure.dart';

/// Gestiona los permisos de radio antes de tocar el adaptador.
///
/// Estrategia (Android):
///   - BLUETOOTH_SCAN y BLUETOOTH_CONNECT son **obligatorios**. En Android ≤ 11
///     no existen como permisos runtime y permission_handler los reporta como
///     concedidos automáticamente, así que exigirlos es seguro en todas las
///     versiones.
///   - ACCESS_FINE_LOCATION se pide como **best-effort**: es imprescindible en
///     Android ≤ 11 pero innecesario en 12+ (allí basta BLUETOOTH_SCAN). Si el
///     guardia lo niega en un teléfono moderno la app sigue funcionando; si el
///     teléfono es antiguo, el escaneo fallará y `BluetoothService` traducirá
///     ese error a un mensaje concreto.
///
/// Así evitamos bloquear a la mayoría de usuarios por un permiso que su versión
/// de Android ya no necesita.
class PermissionService {
  const PermissionService();

  /// Permisos sin los cuales no se puede ni escanear ni conectar.
  List<Permission> get _required {
    if (Platform.isAndroid) {
      return const [Permission.bluetoothScan, Permission.bluetoothConnect];
    }
    if (Platform.isIOS) {
      return const [Permission.bluetooth];
    }
    return const [];
  }

  /// Permisos que mejoran la compatibilidad pero no bloquean el flujo.
  List<Permission> get _optional =>
      Platform.isAndroid ? const [Permission.locationWhenInUse] : const [];

  /// Solicita los permisos y lanza [ChompaFailure] si falta alguno obligatorio.
  ///
  /// Se piden en un solo lote para que Android muestre un único diálogo
  /// encadenado en lugar de tres interrupciones seguidas.
  Future<void> ensureBluetoothPermissions() async {
    final required = _required;
    if (required.isEmpty) return;

    final statuses = await [...required, ..._optional].request();

    final missing = required
        .where((p) => !(statuses[p]?.isGranted ?? false))
        .toList();

    if (missing.isEmpty) return;

    final permanentlyDenied = missing.any(
      (p) => statuses[p]?.isPermanentlyDenied ?? false,
    );

    if (permanentlyDenied) {
      throw const ChompaFailure(
        ChompaFailureKind.permissionPermanentlyDenied,
        'Los permisos de Bluetooth están bloqueados. Actívalos en los ajustes '
        'del sistema para poder buscar la chompa.',
      );
    }

    throw const ChompaFailure(
      ChompaFailureKind.permissionDenied,
      'Se necesitan los permisos de Bluetooth para buscar la chompa.',
    );
  }

  /// Abre la pantalla de ajustes de la app (caso "No volver a preguntar").
  Future<bool> openSettings() => openAppSettings();
}
