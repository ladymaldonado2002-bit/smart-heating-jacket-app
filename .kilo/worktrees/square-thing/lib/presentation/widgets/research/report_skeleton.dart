import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../foundation/glass_card.dart';
import '../foundation/shimmer_box.dart';

/// Silueta del panel de resultados, mientras se relee el estudio del disco.
///
/// Vive al lado del panel que imita por el mismo motivo que
/// [GuardListSkeleton]: un esqueleto que no coincide con lo que lo sustituye
/// produce un salto de composición, y la única defensa contra eso es que las
/// dos cosas se editen juntas.
///
/// Respeta el orden de lectura del panel —cifra global, mapa de calor, tabla
/// por ítem, comportamiento térmico— porque el esqueleto no sólo dice "espera":
/// dice **qué va a aparecer y en qué orden**, y esa promesa se rompe si las
/// siluetas van en otra secuencia que el contenido.
class ReportSkeleton extends StatelessWidget {
  const ReportSkeleton({super.key});

  /// Ítems de la encuesta, que es lo que tiene la tabla de resumen.
  static const int _items = 4;

  @override
  Widget build(BuildContext context) {
    return ListView(
      // Arrastrable aunque no haya nada que leer: va dentro de un
      // `RefreshIndicator`, y un hijo que no desplaza se come el gesto y deja
      // el indicador muerto. Aquí además sirve para que la barra de recarga
      // siga visible mientras dura la lectura.
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppSizing.screenPadding,
        AppSizing.space8,
        AppSizing.screenPadding,
        AppSizing.space32,
      ),
      children: [
        // Cabecera: rótulo, cifra grande y línea de contexto.
        const GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ShimmerBox(width: 140, height: 12),
              SizedBox(height: AppSizing.space12),
              ShimmerBox(width: 120, height: 40),
              SizedBox(height: AppSizing.space12),
              ShimmerBox.line(width: 220),
            ],
          ),
        ),

        const SizedBox(height: AppSizing.space24),
        const _SectionLabel(width: 180),
        const SizedBox(height: AppSizing.space12),

        // Mapa de calor: un bloque alto, que es como se lee la rejilla.
        const GlassCard(
          padding: EdgeInsets.all(AppSizing.space16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ShimmerBox(width: double.infinity, height: 132),
              SizedBox(height: AppSizing.space12),
              ShimmerBox.line(),
              SizedBox(height: AppSizing.space8),
              ShimmerBox.line(width: 200),
            ],
          ),
        ),

        const SizedBox(height: AppSizing.space24),
        const _SectionLabel(width: 160),
        const SizedBox(height: AppSizing.space12),

        // Tabla de resumen: una fila por ítem, con su divisoria.
        GlassCard(
          padding: const EdgeInsets.all(AppSizing.space16),
          child: Column(
            children: [
              for (var i = 0; i < _items; i++) ...[
                if (i > 0) ...[
                  const SizedBox(height: AppSizing.space12),
                  Divider(color: context.colors.border, height: 1),
                  const SizedBox(height: AppSizing.space12),
                ],
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Los nombres de dimensión no miden todos igual.
                          ShimmerBox.line(width: i.isEven ? 130 : 105),
                          const SizedBox(height: AppSizing.space8),
                          ShimmerBox.line(width: i.isEven ? 170 : 150),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSizing.space16),
                    const ShimmerBox(width: 56, height: 28),
                  ],
                ),
              ],
            ],
          ),
        ),

        const SizedBox(height: AppSizing.space24),
        const _SectionLabel(width: 190),
        const SizedBox(height: AppSizing.space12),

        const GlassCard(
          padding: EdgeInsets.all(AppSizing.space16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ShimmerBox(width: double.infinity, height: 72),
              SizedBox(height: AppSizing.space12),
              ShimmerBox.line(width: 240),
            ],
          ),
        ),
      ],
    );
  }
}

/// Silueta de un [SectionHeader].
///
/// Anclada a la izquierda a propósito: los hijos de un `ListView` reciben el
/// ancho ajustado del viewport, y un `ShimmerBox` suelto se estiraría de borde
/// a borde —una barra de ese tamaño no se lee como un rótulo de sección, sino
/// como un bloque de contenido que luego no aparece—.
class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.width});

  final double width;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: ShimmerBox(width: width, height: 14),
    );
  }
}
