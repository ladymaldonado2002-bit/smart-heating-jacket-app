import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../content/project_content.dart';
import '../../widgets/foundation/alert_banner.dart';
import '../../widgets/foundation/glass_card.dart';
import '../../widgets/foundation/section_header.dart';
import 'info_scaffold.dart';

/// Seguridad y uso, organizado por momento de la jornada.
///
/// Cada bloque agrupa lo que hay que hacer en un momento concreto —antes,
/// durante, ante una alerta— en lugar de mezclar recomendaciones sueltas: así
/// el usuario encuentra la que necesita cuando la necesita. Lo crítico se
/// destaca con avisos que usan los colores de alerta del tema.
class SafetyScreen extends StatelessWidget {
  const SafetyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return InfoScaffold(
      title: 'Seguridad y uso',
      accent: colors.success,
      icon: Icons.health_and_safety_rounded,
      lead:
          'Procedimiento de uso del prototipo durante una jornada completa y '
          'límites de seguridad que aplica el propio sistema.',
      children: [
        const SectionHeader(title: 'Protocolo de uso'),

        for (final block in ProjectContent.safety)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSizing.space12),
            child: _SafetyCard(block: block),
          ),

        const SizedBox(height: AppSizing.space12),
        const SectionHeader(title: 'Avisos críticos'),

        // Sobrecalentamiento: el límite duro de la norma de uso del prototipo.
        const AlertBanner(
          severity: AlertSeverity.danger,
          title: 'Sobrecalentamiento por encima de 40 ºC',
          message:
              'Es el límite de seguridad del prototipo. Si la aplicación '
              'muestra la alerta roja, reduzca el nivel de calor durante unos '
              'minutos hasta que la lectura vuelva al rango controlado.',
        ),

        const SizedBox(height: AppSizing.space12),

        const AlertBanner(
          severity: AlertSeverity.warning,
          title: 'Batería baja',
          message:
              'Al descender la carga del power bank, la aplicación avisa con '
              'antelación suficiente para reemplazarlo. Sin alimentación, la '
              'prenda deja de calentar aunque el enlace siga activo.',
        ),

        const SizedBox(height: AppSizing.space12),

        // Advertencia de seguridad del propio prototipo: la app no puede ser la
        // única protección térmica, y decirlo es parte de un uso responsable.
        const AlertBanner(
          severity: AlertSeverity.info,
          title: 'La aplicación no sustituye al corte por hardware',
          message:
              'Si el teléfono se apaga o sale de alcance, la aplicación deja '
              'de poder intervenir. El límite de temperatura lo aplica el '
              'ESP32 en la propia prenda; use siempre el switch físico para '
              'apagar el sistema al terminar el turno.',
        ),
      ],
    );
  }
}

/// Bloque de recomendaciones: ícono, título y puntos.
class _SafetyCard extends StatelessWidget {
  const _SafetyCard({required this.block});

  final SafetyBlock block;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  color: colors.success.withValues(alpha: 0.12),
                  border: Border.all(
                    color: colors.success.withValues(alpha: 0.28),
                  ),
                ),
                child: Icon(block.icon, size: 22, color: colors.success),
              ),
              const SizedBox(width: AppSizing.space16),
              Expanded(
                child: Text(block.title, style: context.type.cardTitle),
              ),
            ],
          ),
          const SizedBox(height: AppSizing.space16),
          for (var i = 0; i < block.items.length; i++)
            Padding(
              padding: EdgeInsets.only(
                bottom: i == block.items.length - 1 ? 0 : AppSizing.space12,
              ),
              child: _Bullet(text: block.items[i]),
            ),
        ],
      ),
    );
  }
}

/// Punto de lista con viñeta alineada a la primera línea del texto.
class _Bullet extends StatelessWidget {
  const _Bullet({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          // El margen superior centra la viñeta con la altura de línea del
          // cuerpo de texto, en vez de dejarla pegada al borde superior.
          margin: const EdgeInsets.only(top: 7),
          width: 5,
          height: 5,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: context.colors.success,
          ),
        ),
        const SizedBox(width: AppSizing.space12),
        Expanded(child: Text(text, style: context.type.body)),
      ],
    );
  }
}
