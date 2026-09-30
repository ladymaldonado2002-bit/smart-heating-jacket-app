import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Diálogo de confirmación de una acción irreversible.
///
/// Devuelve `true` sólo si el usuario pulsa el botón de confirmar; cerrar por
/// fuera o cancelar devuelven `false`, nunca `null`, para que quien llama no
/// tenga que distinguir entre "dijo que no" y "se fue".
///
/// Existe como función y no copiado en cada pantalla porque el detalle que se
/// olvida al copiar es [isDestructive]: el botón de confirmar tiene que ir en
/// el color de peligro del tema activo, y el rojo del modo oscuro no es el del
/// modo claro. Con el `AlertDialog` escrito a mano en cada sitio, uno de ellos
/// acaba con el rojo del otro tema.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = 'Cancelar',
  bool isDestructive = true,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(cancelLabel),
        ),
        TextButton(
          style: TextButton.styleFrom(
            foregroundColor: isDestructive
                ? dialogContext.colors.danger
                : dialogContext.colors.brandAlt,
          ),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );

  return confirmed ?? false;
}
