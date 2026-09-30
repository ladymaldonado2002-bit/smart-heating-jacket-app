import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/motion.dart';

@immutable
class NavDestination {
  final IconData icon;
  final IconData activeIcon;
  final String label;

  const NavDestination({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });
}

/// Barra de navegación inferior sobre vidrio.
///
/// El ítem activo se marca con tres señales a la vez: ícono relleno, etiqueta
/// en color y un halo difuso detrás. Cada destino ocupa el ancho completo de su
/// celda como objetivo táctil (no sólo el ícono), lo que da unos 90x76dp por
/// destino — suficiente con guantes.
class GlowNavBar extends StatelessWidget {
  const GlowNavBar({
    super.key,
    required this.destinations,
    required this.currentIndex,
    required this.onSelected,
    this.accent,
  });

  final List<NavDestination> destinations;
  final int currentIndex;
  final ValueChanged<int> onSelected;

  /// Color del ítem activo. El Dashboard lo tiñe con la rampa térmica, así que
  /// la barra también "sube de temperatura" con la prenda. `null` usa el
  /// naranja de marca del tema activo.
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final accent = this.accent ?? colors.brand;
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: Container(
          padding: EdgeInsets.only(bottom: bottomInset),
          decoration: BoxDecoration(
            // Fondo translúcido para que el contenido se intuya al pasar por
            // debajo (la app usa `extendBody`). Deriva del token en lugar de
            // ser un literal: en claro queda blanco velado, en oscuro negro.
            color: colors.background.withValues(alpha: 0.90),
            border: Border(top: BorderSide(color: colors.border)),
          ),
          child: SizedBox(
            height: AppSizing.navBarHeight,
            child: Row(
              children: [
                for (var i = 0; i < destinations.length; i++)
                  Expanded(
                    child: _NavItem(
                      destination: destinations[i],
                      isActive: i == currentIndex,
                      accent: accent,
                      onTap: () {
                        if (i == currentIndex) return;
                        HapticFeedback.selectionClick();
                        onSelected(i);
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.destination,
    required this.isActive,
    required this.accent,
    required this.onTap,
  });

  final NavDestination destination;
  final bool isActive;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = isActive ? accent : context.colors.textMuted;

    return Semantics(
      button: true,
      selected: isActive,
      label: destination.label,
      child: ExcludeSemantics(
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedContainer(
                  duration: AppMotion.base,
                  curve: AppMotion.standard,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: isActive
                        ? accent.withValues(alpha: 0.15)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(AppSizing.radiusPill),
                    boxShadow: isActive
                        ? [
                            BoxShadow(
                              color: accent.withValues(alpha: 0.32),
                              blurRadius: 18,
                              spreadRadius: -2,
                            ),
                          ]
                        : null,
                  ),
                  child: Icon(
                    isActive ? destination.activeIcon : destination.icon,
                    size: 23,
                    color: color,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  destination.label,
                  style: context.type.navLabel.copyWith(color: color),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
