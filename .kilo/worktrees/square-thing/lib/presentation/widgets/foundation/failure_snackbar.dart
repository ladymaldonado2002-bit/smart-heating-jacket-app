import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../domain/entities/chompa_failure.dart';
import '../../providers/bluetooth_provider.dart';

/// Muestra un [ChompaFailure] y lo consume.
///
/// [onConsumed] es el `clearFailure` del provider que lo reportó: se llama
/// siempre, aunque el fallo ya no se pueda mostrar, para que un error atendido
/// no reaparezca al volver a la pantalla.
///
/// Seis segundos y no los cuatro por defecto: estos mensajes explican qué
/// hacer ("enciende el Bluetooth", "acércate a la prenda") y se leen de noche,
/// a veces con el teléfono en la mano equivocada.
void showFailureSnackBar(
  BuildContext context,
  ChompaFailure? failure,
  VoidCallback onConsumed,
) {
  if (failure == null) return;
  onConsumed();

  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: Text(failure.message),
        duration: const Duration(seconds: 6),
        // "No volver a preguntar" en el diálogo de permisos deja la app sin
        // salida: el único camino es el panel de ajustes del sistema.
        action: failure.requiresSettings
            ? SnackBarAction(
                label: 'AJUSTES',
                onPressed: context.read<BluetoothProvider>().openSystemSettings,
              )
            : null,
      ),
    );
}
