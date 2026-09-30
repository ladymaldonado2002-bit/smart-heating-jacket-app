import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../content/project_content.dart';
import '../../widgets/foundation/glass_card.dart';
import '../../widgets/foundation/section_header.dart';
import '../../widgets/project/step_item.dart';
import '../../widgets/thermal/thermal_scale.dart';
import 'info_scaffold.dart';

/// Cómo funciona el sistema, explicado como cadena de calor.
///
/// Los cinco pasos van numerados y unidos por una línea vertical: forman la
/// secuencia energía → calor → medición → regulación → control, que se entiende
/// como proceso sin leer todo el texto. Debajo, la escala térmica sitúa los
/// rangos de operación sobre la misma rampa de color del medidor.
class HowItWorksScreen extends StatelessWidget {
  const HowItWorksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final steps = ProjectContent.heatChain;

    return InfoScaffold(
      title: '¿Cómo funciona?',
      accent: context.colors.brand,
      icon: Icons.settings_suggest_rounded,
      lead:
          'La prenda convierte energía eléctrica en calor, mide su propia '
          'temperatura y ajusta la potencia entregada para mantener al usuario '
          'dentro del rango seguro.',
      children: [
        const SectionHeader(title: 'Cadena de calor'),

        for (var i = 0; i < steps.length; i++)
          StepItem(
            index: i + 1,
            icon: steps[i].icon,
            title: steps[i].title,
            description: steps[i].description,
            formula: steps[i].formula,
            isLast: i == steps.length - 1,
          ),

        const SizedBox(height: AppSizing.space32),
        const SectionHeader(title: 'Rangos de temperatura'),

        const GlassCard(child: ThermalScale()),
      ],
    );
  }
}
