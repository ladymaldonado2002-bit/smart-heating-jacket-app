import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../domain/entities/research/guard_profile.dart';

/// Círculo con las iniciales del guardia.
///
/// Con ocho participantes una lista de texto bastaba; con treinta, el nombre
/// completo obliga a leer palabra por palabra para encontrar a alguien. Un
/// disco con dos letras se reconoce de un vistazo, y el color —derivado del
/// código, no aleatorio— hace que el mismo guardia salga siempre del mismo tono
/// en todas las pantallas.
///
/// El color es la señal secundaria, nunca la única: las iniciales van escritas
/// dentro y el nombre completo al lado.
class GuardAvatar extends StatelessWidget {
  const GuardAvatar({super.key, required this.guard, this.size = 48});

  final GuardProfile guard;
  final double size;

  @override
  Widget build(BuildContext context) {
    final tint = _tintOf(context, guard.code);

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: tint.withValues(alpha: 0.18),
        border: Border.all(color: tint.withValues(alpha: 0.55), width: 1.5),
      ),
      child: Text(
        guard.initials,
        style: context.type.pill.copyWith(
          color: tint,
          fontSize: size * 0.32,
        ),
      ),
    );
  }

  /// Tono estable a partir del código.
  ///
  /// Se eligen de la paleta de estado del tema en lugar de generar un color
  /// cualquiera: son los cinco tonos que ya están validados contra los dos
  /// fondos de la app, así que ninguno se convierte en ilegible al pasar a modo
  /// claro.
  static Color _tintOf(BuildContext context, String code) {
    final colors = context.colors;
    final palette = [
      colors.brand,
      colors.info,
      colors.success,
      colors.warning,
      colors.brandAlt,
    ];
    final seed = code.codeUnits.fold<int>(0, (sum, unit) => sum + unit);
    return palette[seed % palette.length];
  }
}
