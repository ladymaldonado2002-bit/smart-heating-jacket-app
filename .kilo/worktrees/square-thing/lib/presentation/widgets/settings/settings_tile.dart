import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_theme.dart';
import '../foundation/icon_tile.dart';

/// Fila estándar de Configuración.
///
/// Todas las opciones de la pantalla se componen con este widget, sea un
/// interruptor, un dato de sólo lectura, un enlace a otra pantalla o una
/// acción. Es el cambio que convierte Configuración en un panel de ajustes en
/// vez de una colección de tarjetas parecidas: el ojo aprende una sola vez
/// dónde está el título, dónde la explicación y dónde el control, y a partir
/// de ahí recorre la lista sin releer.
///
/// Anatomía: `[tile de ícono] título / subtítulo … [control]`, y por debajo un
/// control ancho opcional ([SettingsTile.control]) para los segmentados, que
/// no caben a la derecha en un teléfono.
///
/// ## Objetivo táctil
///
/// La fila entera es el objetivo, no el interruptor: el usuario lleva guantes
/// y `AppSizing.touchMin` (64 dp) es el mínimo de la app. Por eso el `Switch`
/// no recibe un gesto propio — responde al toque de toda la fila.
class SettingsTile extends StatelessWidget {
  /// Fila con interruptor. Toda la fila alterna el valor.
  const SettingsTile.toggle({
    super.key,
    required this.icon,
    required this.accent,
    required this.title,
    required bool value,
    required ValueChanged<bool>? onChanged,
    this.subtitle,
  }) : _value = value,
       _onChanged = onChanged,
       _onTap = null,
       _trailingText = null,
       _control = null,
       _isDestructive = false,
       _kind = _TileKind.toggle;

  /// Fila que navega a otra pantalla. Termina en chevron.
  const SettingsTile.navigation({
    super.key,
    required this.icon,
    required this.accent,
    required this.title,
    required VoidCallback? onTap,
    this.subtitle,
    String? value,
  }) : _value = false,
       _onChanged = null,
       _onTap = onTap,
       _trailingText = value,
       _control = null,
       _isDestructive = false,
       _kind = _TileKind.navigation;

  /// Dato de sólo lectura: estado de conexión, versión, autoría.
  const SettingsTile.value({
    super.key,
    required this.icon,
    required this.accent,
    required this.title,
    String? value,
    this.subtitle,
  }) : _value = false,
       _onChanged = null,
       _onTap = null,
       _trailingText = value,
       _control = null,
       _isDestructive = false,
       _kind = _TileKind.value;

  /// Acción inmediata (reconectar, limpiar, exportar).
  ///
  /// Con [isDestructive] el título y el ícono pasan al color de peligro: quien
  /// recorre la lista ve, antes de leer, que esa fila no es reversible.
  const SettingsTile.action({
    super.key,
    required this.icon,
    required this.accent,
    required this.title,
    required VoidCallback? onTap,
    this.subtitle,
    bool isDestructive = false,
  }) : _value = false,
       _onChanged = null,
       _onTap = onTap,
       _trailingText = null,
       _control = null,
       _isDestructive = isDestructive,
       _kind = _TileKind.action;

  /// Fila con un control ancho debajo del encabezado (segmentados).
  ///
  /// Un segmentado de tres opciones no cabe a la derecha del subtítulo en un
  /// teléfono, pero sacarlo de la fila rompería la retícula. Se mantiene la
  /// cabecera de ícono + título + subtítulo y el control ocupa el ancho
  /// completo justo debajo.
  const SettingsTile.control({
    super.key,
    required this.icon,
    required this.accent,
    required this.title,
    required Widget control,
    this.subtitle,
  }) : _value = false,
       _onChanged = null,
       _onTap = null,
       _trailingText = null,
       _control = control,
       _isDestructive = false,
       _kind = _TileKind.control;

  final IconData icon;
  final Color accent;
  final String title;
  final String? subtitle;

  final _TileKind _kind;
  final bool _value;
  final ValueChanged<bool>? _onChanged;
  final VoidCallback? _onTap;
  final String? _trailingText;
  final Widget? _control;
  final bool _isDestructive;

  bool get _isEnabled => switch (_kind) {
    _TileKind.toggle => _onChanged != null,
    _TileKind.navigation || _TileKind.action => _onTap != null,
    _TileKind.value || _TileKind.control => true,
  };

  VoidCallback? _tapHandler() {
    if (!_isEnabled) return null;
    return switch (_kind) {
      _TileKind.toggle => () => _onChanged!(!_value),
      _TileKind.navigation || _TileKind.action => _onTap,
      _TileKind.value || _TileKind.control => null,
    };
  }

  /// Lectura para el lector de pantalla: la fila se anuncia entera y sus
  /// piezas quedan excluidas, para no oír tres nodos por cada opción.
  String get _semanticLabel => [
    title,
    if (subtitle != null) subtitle!,
    if (_trailingText != null) _trailingText,
  ].join('. ');

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final enabled = _isEnabled;
    final tone = _isDestructive ? colors.danger : accent;

    // Deshabilitada gana a destructiva: una fila en rojo que no hace nada al
    // tocarla se lee como una advertencia activa, y aquí sólo significa que
    // todavía no hay nada que borrar.
    final titleColor = !enabled
        ? colors.textMuted
        : (_isDestructive ? colors.danger : colors.textPrimary);

    final header = Row(
      children: [
        IconTile(
          icon: icon,
          accent: enabled ? tone : colors.neutral,
          size: 44,
        ),
        const SizedBox(width: AppSizing.space16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: context.type.bodyLarge.copyWith(
                  color: titleColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  style: context.type.bodySmall.copyWith(
                    color: colors.textMuted,
                  ),
                ),
              ],
            ],
          ),
        ),
        ..._trailing(context),
      ],
    );

    final content = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSizing.space16,
        vertical: AppSizing.space12,
      ),
      child: ConstrainedBox(
        // El mínimo de la app, no el de Material: 64 dp es lo que acierta un
        // dedo con guante grueso.
        constraints: const BoxConstraints(minHeight: AppSizing.touchMin),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            header,
            if (_control != null) ...[
              const SizedBox(height: AppSizing.space12),
              _control,
            ],
          ],
        ),
      ),
    );

    final onTap = _tapHandler();

    return Semantics(
      label: _semanticLabel,
      button: onTap != null && _kind != _TileKind.toggle,
      toggled: _kind == _TileKind.toggle ? _value : null,
      enabled: enabled,
      // El control ancho conserva su propia semántica: es un grupo de botones
      // con estado, no algo que quepa en la etiqueta de la fila.
      excludeSemantics: _control == null,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap == null
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  onTap();
                },
          child: content,
        ),
      ),
    );
  }

  List<Widget> _trailing(BuildContext context) {
    final colors = context.colors;

    return switch (_kind) {
      _TileKind.toggle => [
        const SizedBox(width: AppSizing.space8),
        // `IgnorePointer` para que el interruptor no se coma el toque en su
        // propia caja y deje esos 40 dp fuera del objetivo de la fila.
        IgnorePointer(
          child: Switch(
            value: _value,
            onChanged: _onChanged == null ? null : (_) {},
          ),
        ),
      ],
      _TileKind.navigation => [
        if (_trailingText != null) ...[
          const SizedBox(width: AppSizing.space8),
          Text(
            _trailingText,
            style: context.type.bodySmall.copyWith(color: colors.textMuted),
          ),
        ],
        const SizedBox(width: AppSizing.space4),
        Icon(
          Icons.chevron_right_rounded,
          size: 24,
          color: _isEnabled ? colors.textMuted : colors.neutral,
        ),
      ],
      _TileKind.value => [
        if (_trailingText != null) ...[
          const SizedBox(width: AppSizing.space12),
          Flexible(
            child: Text(
              _trailingText,
              textAlign: TextAlign.end,
              style: context.type.bodySmall.copyWith(
                color: colors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ],
      _TileKind.action => [
        const SizedBox(width: AppSizing.space8),
        Icon(
          Icons.arrow_forward_rounded,
          size: 20,
          color: _isEnabled
              ? (_isDestructive ? colors.danger : colors.brandAlt)
              : colors.neutral,
        ),
      ],
      _TileKind.control => const <Widget>[],
    };
  }
}

enum _TileKind { toggle, navigation, value, action, control }
