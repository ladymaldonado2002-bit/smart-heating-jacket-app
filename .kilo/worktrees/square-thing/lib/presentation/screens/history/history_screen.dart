import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/motion.dart';
import '../../widgets/foundation/ambient_backdrop.dart';
import '../../widgets/foundation/confirm_dialog.dart';
import '../../widgets/foundation/metric_cell.dart';
import '../../widgets/foundation/entrance.dart';
import '../../providers/session_history_provider.dart';
import '../../widgets/foundation/empty_state.dart';
import '../../widgets/foundation/glass_card.dart';
import '../../widgets/foundation/section_header.dart';
import '../../widgets/foundation/shimmer_box.dart';
import '../../widgets/foundation/status_pill.dart';

/// Historial de la sesión.
///
/// Reúne las métricas que interesan a la evaluación del prototipo: temperatura
/// media, estabilidad dentro del rango objetivo y tiempo hasta alcanzar los
/// 30 ºC. El gráfico lleva las bandas de rango pintadas de fondo para que la
/// lectura no dependa de recordar los umbrales.
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final history = context.watch<SessionHistoryProvider>();

    return Scaffold(
      appBar: AppBar(
        titleSpacing: AppSizing.screenPadding,
        title: const Text('Historial'),
        actions: [
          if (!history.isEmpty)
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded),
              tooltip: 'Borrar historial',
              onPressed: () => _confirmClear(context),
            ),
          const SizedBox(width: AppSizing.space8),
        ],
      ),
      // Era la única pestaña principal sin fondo propio: al llegar desde
      // Inicio o Control —que sí tiñen el fondo con la lectura— la pantalla se
      // aplanaba de golpe, y el salto se notaba más que la ausencia.
      //
      // La veladura toma el color de la **temperatura media de la sesión**, no
      // el naranja de marca: esta pantalla habla de una noche concreta, así que
      // su fondo dice de qué temperatura fue esa noche. Mientras no hay datos
      // —cargando o sin registros— cae al color de marca, que es neutro
      // respecto a la lectura.
      body: AmbientBackdrop(
        accent: history.isReady && !history.isEmpty
            ? context.colors.thermal.colorAt(history.summary.averageCelsius)
            : context.colors.brand,
        // Sin halo: aquí el protagonista es el gráfico, no un instrumento
        // circular al que iluminar por detrás.
        showHalo: false,
        child: SafeArea(
          top: false,
          child: switch ((history.isReady, history.isEmpty)) {
            (false, _) => const _LoadingSkeleton(),
            (true, true) => const _EmptyHistory(),
            (true, false) => _HistoryContent(history: history),
          },
        ),
      ),
    );
  }

  Future<void> _confirmClear(BuildContext context) async {
    final confirmed = await confirmAction(
      context,
      title: '¿Borrar el historial?',
      message:
          'Se eliminarán todas las muestras registradas. Esta acción no se '
          'puede deshacer.',
      confirmLabel: 'Borrar',
    );

    if (!confirmed || !context.mounted) return;
    await context.read<SessionHistoryProvider>().clear();
  }
}

class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory();

  @override
  Widget build(BuildContext context) {
    return const EmptyState(
      icon: Icons.show_chart_rounded,
      title: 'Aún no hay registros',
      // Una frase: qué falta y qué hacer. El "vuelve en unos minutos" sobraba
      // —nadie cierra la app esperando— y alargaba el microcopy al doble.
      message:
          'Conecta la chompa y el historial se llenará solo mientras la app '
          'esté abierta.',
    );
  }
}

class _LoadingSkeleton extends StatelessWidget {
  const _LoadingSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.all(AppSizing.screenPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ShimmerBox(width: 140, height: 14),
          SizedBox(height: AppSizing.space16),
          ShimmerBox(width: double.infinity, height: 220),
          SizedBox(height: AppSizing.space24),
          ShimmerBox(width: 140, height: 14),
          SizedBox(height: AppSizing.space16),
          Row(
            children: [
              Expanded(child: ShimmerBox(width: double.infinity, height: 96)),
              SizedBox(width: AppSizing.space12),
              Expanded(child: ShimmerBox(width: double.infinity, height: 96)),
            ],
          ),
        ],
      ),
    );
  }
}

class _HistoryContent extends StatelessWidget {
  const _HistoryContent({required this.history});

  final SessionHistoryProvider history;

  @override
  Widget build(BuildContext context) {
    final summary = history.summary;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSizing.screenPadding,
        AppSizing.space8,
        AppSizing.screenPadding,
        AppSizing.space32,
      ),
      // La cascada ordena la lectura: primero la curva —el protagonista de
      // esta pantalla— y después las cifras que la resumen.
      children: staggered([
        SectionHeader(
          title: 'Evolución',
          trailing: StatusPill(
            label: summary.hasLiveData ? 'CON SENSOR' : 'SIMULADO',
            color: summary.hasLiveData
                ? context.colors.success
                : context.colors.textMuted,
            icon: summary.hasLiveData
                ? Icons.sensors_rounded
                : Icons.science_outlined,
            dense: true,
          ),
        ),

        GlassCard(
          padding: const EdgeInsets.fromLTRB(
            AppSizing.space8,
            AppSizing.space20,
            AppSizing.space16,
            AppSizing.space8,
          ),
          child: SizedBox(
            height: 230,
            child: _TemperatureChart(samples: history.samples),
          ),
        ),

        const SizedBox(height: AppSizing.space12),
        const _ChartLegend(),

        const SizedBox(height: AppSizing.space24),
        const SectionHeader(title: 'Resumen de la sesión'),

        // Un tablero, no seis tarjetas.
        //
        // Las seis cifras resumen la misma sesión, así que tienen que leerse
        // como un bloque: dentro de un marco común y separadas por filos, en
        // lugar de como seis objetos con su propio borde, su propia sombra y su
        // propio aire alrededor. Además garantiza lo que antes dependía de que
        // nadie se equivocara: mismo alto de celda, mismo peso de ícono y la
        // cifra siempre por encima de su etiqueta en tamaño.
        GlassCard(
          padding: const EdgeInsets.all(AppSizing.space16),
          child: MetricBoard(
            cells: [
              MetricCell(
                icon: Icons.thermostat_rounded,
                label: 'Media',
                value: '${summary.averageCelsius.toStringAsFixed(1)} ºC',
                accent: context.colors.thermal.colorAt(summary.averageCelsius),
              ),
              MetricCell(
                icon: Icons.check_circle_rounded,
                label: 'En rango óptimo',
                value: '${(summary.timeInOptimalRatio * 100).round()} %',
                accent: context.colors.thermal.colorOfBand(ThermalBand.optimo),
              ),
              MetricCell(
                icon: Icons.timer_outlined,
                label: 'Hasta 30 ºC',
                value: _formatDuration(summary.timeToOptimal),
                accent: context.colors.info,
              ),
              MetricCell(
                icon: Icons.schedule_rounded,
                label: 'Duración',
                value: _formatDuration(summary.totalDuration),
              ),
              MetricCell(
                icon: Icons.arrow_upward_rounded,
                label: 'Máxima',
                value: '${summary.maxCelsius.toStringAsFixed(1)} ºC',
                accent: context.colors.thermal.colorAt(summary.maxCelsius),
              ),
              MetricCell(
                icon: Icons.arrow_downward_rounded,
                label: 'Mínima',
                value: '${summary.minCelsius.toStringAsFixed(1)} ºC',
                accent: context.colors.thermal.colorAt(summary.minCelsius),
              ),
            ],
          ),
        ),

        const SizedBox(height: AppSizing.space20),

        // La autonomía de batería es otra métrica de la tesis, pero requiere
        // que la prenda reporte su nivel por BLE. Se declara pendiente en vez
        // de estimarla a ojo.
        GlassCard(
          padding: const EdgeInsets.all(AppSizing.space16),
          child: Row(
            children: [
              Icon(
                Icons.battery_unknown_rounded,
                color: context.colors.textMuted,
                size: 22,
              ),
              const SizedBox(width: AppSizing.space12),
              Expanded(
                child: Text(
                  'El consumo de batería no se registra: el prototipo todavía '
                  'no publica su nivel por Bluetooth.',
                  style: context.type.bodySmall,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: AppSizing.space12),
        Text(
          '${summary.sampleCount} muestras registradas, una cada 15 segundos.',
          textAlign: TextAlign.center,
          style: context.type.caption,
        ),
      ]),
    );
  }

  static String _formatDuration(Duration? duration) {
    if (duration == null) return '—';
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    if (hours > 0) return '${hours}h ${minutes}m';
    if (minutes > 0) return '${minutes}m';
    return '${duration.inSeconds}s';
  }
}

class _TemperatureChart extends StatelessWidget {
  const _TemperatureChart({required this.samples});

  final List<TemperatureSample> samples;

  @override
  Widget build(BuildContext context) {
    final start = samples.first.timestamp;
    final spots = [
      for (final sample in samples)
        FlSpot(
          sample.timestamp.difference(start).inSeconds.toDouble(),
          sample.celsius,
        ),
    ];

    final maxX = spots.last.x == 0 ? 1.0 : spots.last.x;

    // La curva se traza de izquierda a derecha en lugar de aparecer entera.
    //
    // No es un adorno: el eje X es tiempo, así que dibujarla en el sentido en
    // que ocurrió hace que la gráfica se lea como *lo que pasó durante la
    // noche* y no como una figura. Además da un segundo de contexto —las
    // bandas de rango ya están pintadas— antes de que llegue el dato.
    //
    // El trazado revela puntos, no recorta el lienzo: los ejes, la rejilla y
    // las bandas permanecen fijos desde el primer frame, que es lo que impide
    // que la escala parezca moverse.
    // Una serie de dos puntos o menos no se "traza": aparece. Revelarla
    // progresivamente exigiría acotar entre 2 y 1, que es un rango imposible.
    if (spots.length < 3) {
      return RepaintBoundary(child: _chart(context, spots, maxX));
    }

    return RepaintBoundary(
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: 1),
        duration: context.motion(AppMotion.drawIn),
        curve: AppMotion.standard,
        builder: (context, progress, _) {
          // Mínimo dos puntos: con uno solo `fl_chart` no tiene segmento que
          // dibujar y el primer frame saldría vacío.
          final revealed = (spots.length * progress).ceil();
          final visible = revealed < 2
              ? 2
              : (revealed > spots.length ? spots.length : revealed);
          return _chart(context, spots.sublist(0, visible), maxX);
        },
      ),
    );
  }

  Widget _chart(BuildContext context, List<FlSpot> spots, double maxX) {
    final colors = context.colors;
    final thermal = colors.thermal;

    return LineChart(
      // Sin animación implícita de fl_chart: el trazado ya lo gobierna el
      // tween de arriba, y dejar las dos encendidas produce un arrastre.
      duration: Duration.zero,
      LineChartData(
        minY: 10,
        maxY: 45,
        minX: 0,
        maxX: maxX,
        clipData: const FlClipData.all(),

        // Bandas de rango de fondo: sitúan cada punto respecto a los umbrales
        // del prototipo sin obligar a leer el eje.
        rangeAnnotations: RangeAnnotations(
          horizontalRangeAnnotations: [
            HorizontalRangeAnnotation(
              y1: ThermalRamp.optimalMin,
              y2: ThermalRamp.optimalMax,
              color: context.colors.thermal.colorOfBand(
                ThermalBand.optimo,
              ).withValues(alpha: 0.14),
            ),
            HorizontalRangeAnnotation(
              y1: ThermalRamp.optimalMax,
              y2: ThermalRamp.safetyMax,
              color: context.colors.thermal.colorOfBand(
                ThermalBand.alto,
              ).withValues(alpha: 0.10),
            ),
            HorizontalRangeAnnotation(
              y1: ThermalRamp.safetyMax,
              y2: 45,
              color: context.colors.thermal.colorOfBand(
                ThermalBand.riesgo,
              ).withValues(alpha: 0.12),
            ),
          ],
        ),

        gridData: FlGridData(
          drawVerticalLine: false,
          horizontalInterval: 10,
          getDrawingHorizontalLine: (_) =>
              FlLine(color: context.colors.border, strokeWidth: 1),
        ),

        borderData: FlBorderData(show: false),

        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 30,
              interval: maxX / 3,
              getTitlesWidget: (value, meta) => Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  _elapsedLabel(value),
                  style: context.type.caption,
                ),
              ),
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 38,
              interval: 10,
              getTitlesWidget: (value, meta) => Text(
                '${value.round()}º',
                style: context.type.caption,
              ),
            ),
          ),
        ),

        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => context.colors.surface,
            getTooltipItems: (spots) => [
              for (final spot in spots)
                LineTooltipItem(
                  '${spot.y.toStringAsFixed(1)} ºC',
                  context.type.pill.copyWith(
                    color: context.colors.thermal.colorAt(spot.y),
                  ),
                ),
            ],
          ),
        ),

        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            curveSmoothness: 0.25,
            barWidth: 3,
            isStrokeCapRound: true,
            dotData: const FlDotData(show: false),
            // El propio trazo recorre la rampa térmica: la línea cambia de
            // color según la altura a la que pasa. Las paradas salen de la
            // paleta del tema, así que en claro se dibuja con los tonos
            // profundos y en oscuro con los luminosos.
            gradient: LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: [
                thermal.coldFrom,
                thermal.warmFrom,
                thermal.riskFrom,
              ],
              stops: const [0.0, 0.6, 1.0],
            ),
            // El área bajo la curva repite los tonos de la línea en lugar
            // del naranja de marca: así el relleno pertenece al dato —es la
            // misma rampa térmica— y no a la identidad del producto.
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  thermal.warmFrom.withValues(alpha: 0.22),
                  thermal.coldFrom.withValues(alpha: 0.02),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _elapsedLabel(double seconds) {
    final duration = Duration(seconds: seconds.round());
    if (duration.inHours > 0) return '${duration.inHours}h';
    if (duration.inMinutes > 0) return '${duration.inMinutes}m';
    return '${duration.inSeconds}s';
  }
}

class _ChartLegend extends StatelessWidget {
  const _ChartLegend();

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSizing.space8,
      runSpacing: AppSizing.space8,
      children: [
        for (final band in ThermalBand.values)
          StatusPill(
            label: band.label,
            color: context.colors.thermal.colorOfBand(band),
            icon: band.icon,
            dense: true,
          ),
      ],
    );
  }
}
