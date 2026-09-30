import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/motion.dart';

/// Celda de métrica: etiqueta arriba, cifra abajo.
///
/// Es la unidad con la que la app muestra **un número que alguien va a
/// consultar**: la lectura del sensor en Inicio, la temperatura media del
/// turno en Historial. Existe como componente compartido porque las dos
/// pantallas la tenían por separado y ya habían empezado a divergir —una con la
/// cifra arriba, otra abajo; una con ícono de 20 px, otra de 14—, y esa clase de
/// diferencia es la que hace que una app se sienta ensamblada en lugar de
/// diseñada.
///
/// ## Anatomía y por qué este orden
///
/// ```
/// ⌁ ETIQUETA        ← ícono de 14 px + rótulo en overline, ambos atenuados
/// 32,4 ºC           ← la cifra, en tinta principal y tamaño de dato
/// Sensor DS18B20    ← pie opcional, para matizar de dónde sale
/// ```
///
/// La etiqueta va **encima** de la cifra, no debajo: en un tablero de seis
/// celdas hay que saber qué se está leyendo antes de leer el número, y con el
/// rótulo debajo el ojo hace el recorrido dos veces.
///
/// El contraste de tamaño entre etiqueta (11 pt) y cifra (22 pt) es lo que
/// establece la jerarquía; el color la refuerza pero no la sostiene, porque a
/// brillo mínimo la diferencia entre dos grises se pierde antes que la
/// diferencia entre dos tamaños.
class MetricCell extends StatelessWidget {
  const MetricCell({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.caption,
    this.accent,
    this.isMuted = false,
    this.emphasis = MetricEmphasis.board,
  });

  final IconData icon;
  final String label;
  final String value;

  /// Pie opcional bajo la cifra: de dónde sale el dato, o por qué falta.
  final String? caption;

  /// Color del ícono. `null` = gris de apoyo.
  ///
  /// Es el único sitio donde entra color en la celda, y casi siempre viene de
  /// la rampa térmica. La cifra se queda en tinta neutra a propósito: si cada
  /// número se tiñera, el tablero entero competiría consigo mismo.
  final Color? accent;

  /// Dato ausente o no verificado: la cifra baja a gris.
  final bool isMuted;

  final MetricEmphasis emphasis;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final isBoard = emphasis == MetricEmphasis.board;

    return Semantics(
      label: '$label: $value${caption == null ? '' : '. $caption'}',
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                // El ícono cambia de forma *y* de color según el estado: dos
                // señales para el mismo hecho, porque de noche la de color sola
                // no siempre llega.
                AnimatedSwitcher(
                  duration: context.motion(AppMotion.base),
                  child: Icon(
                    icon,
                    key: ValueKey(icon),
                    size: 14,
                    color: accent ?? colors.textMuted,
                  ),
                ),
                const SizedBox(width: AppSizing.space4),
                Expanded(
                  child: Text(
                    label.toUpperCase(),
                    style: context.type.overline,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSizing.space8),
            // La cifra se funde al cambiar en lugar de saltar: en una pantalla
            // que se mira de reojo, el cambio se percibe aunque no se estuviera
            // leyendo esa celda.
            AnimatedSwitcher(
              duration: context.motion(AppMotion.base),
              switchInCurve: AppMotion.enter,
              switchOutCurve: AppMotion.exit,
              child: Text(
                value,
                key: ValueKey(value),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: (isBoard
                        ? context.type.metricSmall
                        : context.type.cardTitle)
                    .copyWith(
                      color: isMuted ? colors.textMuted : colors.textPrimary,
                      // Cifras tabulares, como en el medidor: en una columna de
                      // números, que cada uno tenga su propio ancho hace que la
                      // rejilla se vea torcida sin que se sepa por qué.
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
              ),
            ),
            if (caption != null) ...[
              const SizedBox(height: 2),
              Text(
                caption!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.caption,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Peso de la cifra dentro de la celda.
enum MetricEmphasis {
  /// Tablero de resultados: la cifra es el contenido de la pantalla.
  board,

  /// Dato de apoyo junto a un elemento mayor —el medidor—, donde la cifra no
  /// puede competir con el héroe.
  support,
}

/// Rejilla de dos columnas con filos entre celdas.
///
/// Convierte una lista de [MetricCell] en un tablero. Lo que aporta frente a
/// poner las tarjetas sueltas en filas es la **continuidad**: seis tarjetas
/// separadas se leen como seis cosas; seis celdas dentro de un marco, con un
/// filo de 1 px entre ellas, se leen como un resumen.
class MetricBoard extends StatelessWidget {
  const MetricBoard({super.key, required this.cells});

  final List<MetricCell> cells;

  @override
  Widget build(BuildContext context) {
    final border = context.colors.border;
    final filas = <Widget>[];

    for (var i = 0; i < cells.length; i += 2) {
      if (i > 0) {
        filas.add(Divider(height: AppSizing.space20, thickness: 1, color: border));
      }
      filas.add(
        // `IntrinsicHeight` para que el filo vertical cubra la fila completa y
        // las dos celdas midan lo mismo aunque una lleve pie y la otra no.
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: cells[i]),
              VerticalDivider(
                width: AppSizing.space20,
                thickness: 1,
                color: border,
              ),
              Expanded(
                child: i + 1 < cells.length
                    ? cells[i + 1]
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      );
    }

    return Column(mainAxisSize: MainAxisSize.min, children: filas);
  }
}
