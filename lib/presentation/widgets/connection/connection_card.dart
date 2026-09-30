import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import 'scan_pulse.dart';
import '../../../domain/entities/connection_status.dart';
import '../foundation/glass_card.dart';
import '../foundation/status_pill.dart';

/// Tarjeta de estado del enlace Bluetooth.
///
/// Es lo primero que mira el guardia al sacar el teléfono, así que va arriba
/// del Dashboard. Durante el escaneo el ícono emite ondas concéntricas, que
/// comunican "buscando" mejor que un spinner genérico.
class ConnectionCard extends StatelessWidget {
  const ConnectionCard({
    super.key,
    required this.status,
    required this.label,
    this.deviceId,
    this.trailing,
  });

  final ConnectionStatus status;
  final String label;
  final String? deviceId;
  final Widget? trailing;

  /// Toma `context` porque el color del estado sale de los tokens del tema.
  Color _color(BuildContext context) => switch (status) {
    ConnectionStatus.connected => context.colors.success,
    ConnectionStatus.idle => context.colors.neutral,
    _ => context.colors.info,
  };

  IconData get _icon => switch (status) {
    ConnectionStatus.connected => Icons.bluetooth_connected_rounded,
    ConnectionStatus.idle => Icons.bluetooth_disabled_rounded,
    ConnectionStatus.scanning => Icons.bluetooth_searching_rounded,
    _ => Icons.bluetooth_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final color = _color(context);

    final icon = Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: 0.14),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Icon(_icon, color: color, size: 26),
    );

    return Semantics(
      liveRegion: true,
      label: 'Estado de conexión: $label',
      child: ExcludeSemantics(
        child: GlassCard(
          glowColor: status.isConnected ? context.colors.success : null,
          padding: const EdgeInsets.all(AppSizing.space16),
          child: Row(
            children: [
              // Buscando: ondas concéntricas saliendo del ícono. Un latido
              // dice "ocupado"; una onda que sale dice "buscando ahí afuera",
              // que es lo que de verdad está pasando con la radio.
              ScanPulse(
                isScanning: status.isBusy,
                color: color,
                child: icon,
              ),

              const SizedBox(width: AppSizing.space16),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('CONEXIÓN', style: context.type.overline),
                    const SizedBox(height: 3),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.type.cardTitle,
                    ),
                    if (deviceId != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        deviceId!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.type.caption,
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(width: AppSizing.space8),
              trailing ??
                  StatusPill(
                    label: status.isConnected ? 'ACTIVA' : 'INACTIVA',
                    color: color,
                    dense: true,
                    pulsing: status.isBusy,
                  ),
            ],
          ),
        ),
      ),
    );
  }
}
