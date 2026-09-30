import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Escala térmica horizontal con las cuatro bandas del prototipo.
///
/// La barra es un degradado **muestreado de la misma rampa** que tiñe el
/// medidor, no un degradado nuevo: los grados se ven aquí con exactamente el
/// color que tendrán en el Dashboard. Las marcas verticales caen en los cortes
/// de la norma (30, 35 y 40 ºC), así que la anchura de cada tramo es
/// proporcional a su rango real de temperatura.
///
/// Debajo, la leyenda repite cada banda con su ícono: el color nunca es el
/// único portador de la información.
class ThermalScale extends StatelessWidget {
  const ThermalScale({super.key});

  /// Número de muestras del degradado. Ocho paradas bastan para que la rampa
  /// se vea continua sin instanciar colores de más en cada build.
  static const int _samples = 8;

  /// Ancho de la caja de cada etiqueta interior, para poder centrarla sobre su
  /// marca sin medir el texto.
  static const double _labelWidth = 32;

  /// Cortes que se marcan sobre la barra.
  static const List<double> _ticks = [
    ThermalRamp.optimalMin,
    ThermalRamp.optimalMax,
    ThermalRamp.safetyMax,
  ];

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final thermal = colors.thermal;

    final span = ThermalRamp.displayMax - ThermalRamp.displayMin;
    final gradientColors = [
      for (var i = 0; i < _samples; i++)
        thermal.colorAt(ThermalRamp.displayMin + span * i / (_samples - 1)),
    ];

    return Semantics(
      label:
          'Escala térmica de ${ThermalRamp.displayMin.round()} a '
          '${ThermalRamp.displayMax.round()} grados centígrados, con cuatro '
          'bandas: '
          '${ThermalBand.values.map((b) => '${b.label}, ${b.range}').join('; ')}',
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Barra y etiquetas comparten el mismo `LayoutBuilder`: las cifras
            // caen exactamente bajo su marca, de modo que la anchura de cada
            // tramo se lee como proporcional a su rango real de temperatura.
            LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                final labelStyle = context.type.overline.copyWith(
                  color: colors.textMuted,
                );

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      height: 18,
                      child: Stack(
                        children: [
                          Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(
                                AppSizing.radiusPill,
                              ),
                              gradient: LinearGradient(colors: gradientColors),
                            ),
                          ),
                          for (final tick in _ticks)
                            Positioned(
                              // El desplazamiento de 1px centra la marca de 2px
                              // sobre el corte exacto.
                              left: ThermalRamp.progressAt(tick) * width - 1,
                              top: 0,
                              bottom: 0,
                              child: Container(
                                width: 2,
                                color: colors.background.withValues(alpha: 0.65),
                              ),
                            ),
                        ],
                      ),
                    ),

                    const SizedBox(height: AppSizing.space8),

                    SizedBox(
                      height: 16,
                      child: Stack(
                        children: [
                          // Los extremos se anclan a los bordes: centrarlos los
                          // sacaría de la barra.
                          Positioned(
                            left: 0,
                            child: Text(
                              '${ThermalRamp.displayMin.round()}º',
                              style: labelStyle,
                            ),
                          ),
                          for (final tick in _ticks)
                            Positioned(
                              left: (ThermalRamp.progressAt(tick) * width -
                                      _labelWidth / 2)
                                  .clamp(0.0, width - _labelWidth),
                              width: _labelWidth,
                              child: Text(
                                '${tick.round()}º',
                                textAlign: TextAlign.center,
                                style: labelStyle,
                              ),
                            ),
                          Positioned(
                            right: 0,
                            child: Text(
                              '${ThermalRamp.displayMax.round()}º',
                              style: labelStyle,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),

            const SizedBox(height: AppSizing.space16),

            for (final band in ThermalBand.values)
              Padding(
                padding: EdgeInsets.only(
                  bottom: band == ThermalBand.values.last
                      ? 0
                      : AppSizing.space12,
                ),
                child: Row(
                  children: [
                    Icon(
                      band.icon,
                      size: 18,
                      color: thermal.colorOfBand(band),
                    ),
                    const SizedBox(width: AppSizing.space12),
                    Expanded(
                      child: Text(band.label, style: context.type.cardTitle),
                    ),
                    const SizedBox(width: AppSizing.space8),
                    Text(
                      band.range,
                      style: context.type.bodySmall.copyWith(
                        color: thermal.colorOfBand(band),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
