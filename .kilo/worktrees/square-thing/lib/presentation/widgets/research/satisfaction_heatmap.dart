import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../domain/entities/research/study_statistics.dart';
import '../../../domain/entities/research/survey.dart';

/// Mapa de calor de la encuesta: cuatro ítems × cinco puntos de la escala.
///
/// Responde de un vistazo la pregunta que la tabla de medias no contesta: *cómo*
/// se repartieron las respuestas. Una media de 3,0 sale igual de ocho guardias
/// tibios que de cuatro encantados y cuatro descontentos, y esas dos situaciones
/// piden conclusiones opuestas sobre el prototipo.
///
/// ## Decisiones de codificación
///
/// **Un solo tono, no un arcoíris.** La celda codifica una magnitud (cuántas
/// respuestas), y una magnitud se codifica con una tonalidad que va de clara a
/// oscura. Un degradado multicolor obligaría a consultar la leyenda para cada
/// celda y sugeriría categorías donde sólo hay más y menos.
///
/// **El número va en tinta de texto, nunca en color de dato.** El naranja es del
/// relleno; la cifra encima usa `textPrimary`, que es lo que garantiza que se lea
/// igual en la celda más pálida y en la más intensa.
///
/// **La intensidad se normaliza contra el máximo global** ([StudyStatistics.maxCellCount])
/// y no fila por fila. Normalizando por fila, un ítem con tres respuestas se
/// vería tan oscuro como uno con treinta y la rejilla mentiría sobre el volumen.
///
/// **El color no es la única señal.** Cada celda con votos lleva el número
/// escrito, así que la rejilla se puede leer entera como una tabla — que es
/// además lo que la hace utilizable con daltonismo, a brillo mínimo y en una
/// impresión en blanco y negro del anexo.
class SatisfactionHeatmap extends StatelessWidget {
  const SatisfactionHeatmap({super.key, required this.stats});

  final StudyStatistics stats;

  /// Opacidad mínima de una celda con al menos una respuesta.
  ///
  /// No arranca en cero: una celda con un voto tiene que distinguirse de una
  /// vacía incluso antes de leer el número.
  static const double minIntensity = 0.16;

  /// Opacidad máxima.
  ///
  /// El tope no es estético. Con el naranja de marca al 0,70 sobre la tarjeta
  /// oscura, el número encima cae a 4,4:1 y se queda por debajo del 4,5:1 que
  /// pide la WCAG para texto normal. A 0,64 da 4,98:1 en oscuro y 9,0:1 en
  /// claro. Subirlo vuelve la rejilla más vistosa y menos legible, que es el
  /// intercambio que este panel no puede hacer.
  static const double maxIntensity = 0.64;

  /// Ancho de la columna de etiquetas.
  ///
  /// Fijo para que las cinco celdas queden alineadas entre filas: si cada
  /// etiqueta midiera lo suyo, las columnas se escalonarían y la comparación
  /// vertical —que es para lo que existe la rejilla— dejaría de funcionar.
  static const double labelWidth = 88;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _ScaleHeader(),
        const SizedBox(height: AppSizing.space8),
        for (final item in stats.items)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSizing.space8),
            child: HeatRow(item: item, maxCount: stats.maxCellCount),
          ),
        const SizedBox(height: AppSizing.space8),
        _HeatLegend(maxCount: stats.maxCellCount),
      ],
    );
  }

  /// Opacidad del relleno para un conteo dado.
  static double intensityFor(int count, int maxCount) {
    if (count <= 0 || maxCount <= 0) return 0;
    final ratio = (count / maxCount).clamp(0.0, 1.0);
    return minIntensity + (maxIntensity - minIntensity) * ratio;
  }
}

/// Encabezado con los cinco puntos de la escala.
class _ScaleHeader extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: SatisfactionHeatmap.labelWidth,
          child: Text('ÍTEM', style: context.type.overline),
        ),
        for (var value = 1; value <= SurveyCatalog.scalePoints; value++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 1),
              child: Text(
                '$value',
                textAlign: TextAlign.center,
                style: context.type.overline.copyWith(
                  // Los extremos de la escala en color de texto normal y los
                  // intermedios apagados: da el sentido de la escala sin añadir
                  // una fila de rótulos "peor"/"mejor".
                  color: value == 1 || value == SurveyCatalog.scalePoints
                      ? context.colors.textSecondary
                      : context.colors.textMuted,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Una fila del mapa: el ítem a la izquierda y sus cinco celdas a la derecha.
class HeatRow extends StatelessWidget {
  const HeatRow({super.key, required this.item, required this.maxCount});

  final ItemStatistics item;
  final int maxCount;

  @override
  Widget build(BuildContext context) {
    // Sin `CrossAxisAlignment.stretch`: la fila vive dentro de un `Column` de
    // alto libre, donde estirar al eje transversal no está definido y el layout
    // falla. El alto lo fija la propia celda.
    return Row(
      children: [
        SizedBox(
          width: SatisfactionHeatmap.labelWidth,
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              // Primera palabra de la dimensión: "Confort", "Usabilidad",
              // "Comodidad", "Seguridad". El enunciado completo está en la
              // tarjeta de resumen, debajo.
              item.question.dimension.split(' ').first,
              style: context.type.bodySmall.copyWith(
                color: context.colors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
        for (var value = 1; value <= SurveyCatalog.scalePoints; value++)
          Expanded(
            child: Padding(
              // 2 dp de aire entre rellenos: sin él, dos celdas contiguas de
              // intensidad parecida se leen como una sola mancha ancha.
              padding: const EdgeInsets.symmetric(horizontal: 1),
              child: _HeatCell(
                count: item.countOf(value),
                maxCount: maxCount,
                semanticsLabel:
                    '${item.question.dimension}, $value de '
                    '${SurveyCatalog.scalePoints}: '
                    '${item.countOf(value)} respuestas',
              ),
            ),
          ),
      ],
    );
  }
}

class _HeatCell extends StatelessWidget {
  const _HeatCell({
    required this.count,
    required this.maxCount,
    required this.semanticsLabel,
  });

  final int count;
  final int maxCount;
  final String semanticsLabel;

  /// Alto de la celda. Fijo y no proporcional al ancho: en un teléfono estrecho
  /// una celda cuadrada mediría 29 dp de alto y el número no entraría.
  static const double height = 44;

  @override
  Widget build(BuildContext context) {
    final intensity = SatisfactionHeatmap.intensityFor(count, maxCount);
    final isEmpty = count == 0;

    return Semantics(
      label: semanticsLabel,
      child: ExcludeSemantics(
        child: Container(
          height: height,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSizing.space8),
            // Celda sin respuestas: translúcida y sin cifra. Escribir un 0 en
            // veinte celdas llenaría la rejilla de ruido y taparía justo lo que
            // se viene a ver, que es dónde se concentran los votos.
            color: isEmpty
                ? context.colors.border
                : context.colors.brand.withValues(alpha: intensity),
          ),
          child: isEmpty
              ? null
              : Text(
                  '$count',
                  style: context.type.pill.copyWith(
                    color: context.colors.textPrimary,
                  ),
                ),
        ),
      ),
    );
  }
}

/// Leyenda de la escala de intensidad.
class _HeatLegend extends StatelessWidget {
  const _HeatLegend({required this.maxCount});

  final int maxCount;

  @override
  Widget build(BuildContext context) {
    final style = context.type.caption;

    return Row(
      children: [
        const SizedBox(width: SatisfactionHeatmap.labelWidth),
        Text('1', style: style),
        const SizedBox(width: AppSizing.space4),
        Expanded(
          child: Container(
            height: 6,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppSizing.radiusPill),
              gradient: LinearGradient(
                colors: [
                  context.colors.brand.withValues(
                    alpha: SatisfactionHeatmap.minIntensity,
                  ),
                  context.colors.brand.withValues(
                    alpha: SatisfactionHeatmap.maxIntensity,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSizing.space4),
        Text(
          maxCount == 0 ? '—' : '$maxCount respuestas',
          style: style,
        ),
      ],
    );
  }
}
