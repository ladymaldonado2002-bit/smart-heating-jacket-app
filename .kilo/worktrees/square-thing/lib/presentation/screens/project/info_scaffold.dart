import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/motion.dart';
import '../../widgets/foundation/ambient_backdrop.dart';

/// Andamiaje común de las sub-pantallas de información.
///
/// Unifica cabecera, fondo con veladura y entrada escalonada del contenido, de
/// forma que las cuatro pantallas de Proyecto se sientan como un mismo
/// documento y no como cuatro páginas sueltas.
class InfoScaffold extends StatelessWidget {
  const InfoScaffold({
    super.key,
    required this.title,
    required this.accent,
    required this.icon,
    required this.lead,
    required this.children,
  });

  final String title;
  final Color accent;
  final IconData icon;

  /// Párrafo de entrada bajo el título.
  final String lead;

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(titleSpacing: 0, title: Text(title)),
      body: AmbientBackdrop(
        accent: accent,
        showHalo: false,
        child: SafeArea(
          top: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSizing.screenPadding,
              AppSizing.space8,
              AppSizing.screenPadding,
              AppSizing.space48,
            ),
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppSizing.radiusSmall),
                  color: accent.withValues(alpha: 0.14),
                  border: Border.all(color: accent.withValues(alpha: 0.32)),
                ),
                child: Icon(icon, color: accent, size: 30),
              ),
              const SizedBox(height: AppSizing.space16),
              Text(lead, style: context.type.bodyLarge),
              const SizedBox(height: AppSizing.space24),
              ...children,
            ].animate(interval: AppMotion.stagger).fadeIn(duration: AppMotion.base).slideY(
              begin: 0.08,
              curve: AppMotion.standard,
            ),
          ),
        ),
      ),
    );
  }
}

/// Bloque de texto con título, reutilizado por las pantallas de información.
class InfoBlock extends StatelessWidget {
  const InfoBlock({
    super.key,
    required this.title,
    required this.body,
    this.icon,
    this.accent,
  });

  final String title;
  final String body;
  final IconData? icon;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final color = accent ?? context.colors.textSecondary;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSizing.space24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: color),
                const SizedBox(width: AppSizing.space8),
              ],
              Expanded(
                child: Text(
                  title.toUpperCase(),
                  style: context.type.overline.copyWith(color: color),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSizing.space8),
          Text(body, style: context.type.body),
        ],
      ),
    );
  }
}
