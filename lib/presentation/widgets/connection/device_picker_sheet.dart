import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../domain/entities/chompa_device.dart';
import '../foundation/section_header.dart';

/// Selector para cuando hay varias chompas al alcance (turno con varios
/// guardias juntos). Con una sola encontrada no aparece: la app conecta
/// directamente, que es lo que se quiere con guantes.
class DevicePickerSheet extends StatelessWidget {
  const DevicePickerSheet({super.key, required this.devices});

  final List<ChompaDevice> devices;

  static Future<ChompaDevice?> show(
    BuildContext context,
    List<ChompaDevice> devices,
  ) {
    return showModalBottomSheet<ChompaDevice>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => DevicePickerSheet(devices: devices),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSizing.space20,
          AppSizing.space8,
          AppSizing.space20,
          AppSizing.space24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionHeader(title: 'Chompas encontradas'),
            Text(
              'Elige la tuya. La primera es la de señal más fuerte.',
              style: context.type.body,
            ),
            const SizedBox(height: AppSizing.space20),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: devices.length,
                separatorBuilder: (_, __) =>
                    const SizedBox(height: AppSizing.space12),
                itemBuilder: (context, index) => _DeviceTile(
                  device: devices[index],
                  isStrongest: index == 0,
                  onTap: () => Navigator.of(context).pop(devices[index]),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DeviceTile extends StatelessWidget {
  const _DeviceTile({
    required this.device,
    required this.isStrongest,
    required this.onTap,
  });

  final ChompaDevice device;
  final bool isStrongest;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = isStrongest ? context.colors.success : context.colors.textMuted;

    return Semantics(
      button: true,
      label:
          '${device.name}, señal ${device.signalBars} de 4, '
          'identificador ${device.id}',
      child: ExcludeSemantics(
        child: Material(
          color: context.colors.surfaceGlass.withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(AppSizing.radiusCard),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(AppSizing.radiusCard),
            child: Container(
              height: AppSizing.touchMin + 12,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSizing.space20,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppSizing.radiusCard),
                border: Border.all(
                  color: isStrongest
                      ? accent.withValues(alpha: 0.35)
                      : context.colors.border,
                ),
              ),
              child: Row(
                children: [
                  _SignalBars(bars: device.signalBars, color: accent),
                  const SizedBox(width: AppSizing.space16),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(device.name, style: context.type.cardTitle),
                        Text(
                          device.id,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.type.caption,
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded, size: 28),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SignalBars extends StatelessWidget {
  const _SignalBars({required this.bars, required this.color});

  final int bars;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: List.generate(4, (index) {
        final filled = index < bars;
        return Container(
          margin: const EdgeInsets.only(right: 3),
          width: 5,
          height: 8.0 + index * 5,
          decoration: BoxDecoration(
            color: filled ? color : context.colors.borderStrong,
            borderRadius: BorderRadius.circular(3),
          ),
        );
      }),
    );
  }
}
