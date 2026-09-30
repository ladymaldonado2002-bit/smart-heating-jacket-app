import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:chompa_app/core/theme/app_theme.dart';
import 'package:chompa_app/domain/repositories/chompa_repository.dart';
import 'package:chompa_app/presentation/providers/session_history_provider.dart';
import 'package:chompa_app/presentation/providers/settings_provider.dart';
import 'package:chompa_app/presentation/screens/history/history_screen.dart';
import 'package:chompa_app/presentation/widgets/foundation/glass_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_chompa_repository.dart';

/// Instrumento de medida, no una prueba de regresión.
///
/// No termina en `_test.dart` a propósito: no se ejecuta con `flutter test` y
/// no forma parte de la batería. Se lanza a mano cuando hace falta contestar
/// una pregunta concreta:
///
/// ```
/// flutter test test/tools/light_contrast_probe.dart
/// ```
///
/// ## Qué mide y qué no
///
/// Renderiza la pantalla **de verdad** y lee los píxeles compuestos, así que
/// recoge lo que ningún cálculo sobre tokens puede recoger: la opacidad del
/// vidrio, la veladura del fondo y las sombras, todo ya mezclado. Ésa es la
/// diferencia con `theme_contrast_test.dart`, que compara valores de la paleta.
///
/// Lo que **no** mide: el desenfoque del `BackdropFilter` y el resplandor tal y
/// como los compone la GPU del teléfono. El motor de pruebas los aproxima. Para
/// juzgar el vidrio y el glow sigue haciendo falta mirar el dispositivo.
///
/// ## Relación con los goldens
///
/// `test/golden_test.dart` ya congela el aspecto de esta pantalla en los dos
/// temas, así que la parte de "mirar cómo queda" está cubierta y comparada.
/// Esto sobrevive porque hace algo distinto: **imprime la razón de contraste
/// medida**. Un golden dice que la imagen cambió; no dice si el texto sigue
/// siendo legible. Cuando haya que contestar eso —al mover un token de color,
/// o para justificar la accesibilidad en la memoria— se lanza esto.
void main() {
  testWidgets('contraste real de Historial en tema claro', (tester) async {
    final repository = FakeChompaRepository();
    addTearDown(repository.dispose);

    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();

    await tester.binding.setSurfaceSize(const Size(400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final clave = GlobalKey();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<ChompaRepository>.value(value: repository),
          ChangeNotifierProvider(
            create: (_) => SettingsProvider(preferences: preferences),
          ),
          ChangeNotifierProvider(
            create: (_) => SessionHistoryProvider(
              repository: repository,
              preferences: preferences,
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: RepaintBoundary(key: clave, child: const HistoryScreen()),
        ),
      ),
    );

    // Una sesión sintética: el historial se alimenta del stream de temperatura,
    // igual que en producción. Sin muestras la pantalla sale en estado vacío y
    // no habría tarjetas que medir.
    for (var i = 0; i < 40; i++) {
      repository.emitTemperature(18 + i * 0.45);
      await tester.pump(const Duration(milliseconds: 20));
    }
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }

    final pixeles = await _capturar(tester, clave);

    // El PNG del render, para poder mirarlo además de medirlo.
    final png = await tester.runAsync(() async {
      final imagen = await (clave.currentContext!.findRenderObject()!
              as RenderRepaintBoundary)
          .toImage(pixelRatio: 1);
      return imagen.toByteData(format: ui.ImageByteFormat.png);
    });
    File('build/historial_claro.png').writeAsBytesSync(
      png!.buffer.asUint8List(),
    );

    // Los puntos de muestreo no se escriben a mano: se derivan del layout.
    //
    // La primera versión de esta sonda los fijaba a ojo, y el punto del "papel"
    // caía dentro de la sombra de una tarjeta. La sombra es #210B1017 sobre
    // papel claro, así que teñía la muestra de azul y las separaciones salían
    // infladas —1,37:1 donde la real es 1,10—. Una medida mal tomada es peor
    // que no medir: da un número tranquilizador.
    //
    // Ahora cada tarjeta se localiza por su rectángulo y del papel se toman
    // franjas que no estén cubiertas por ninguna tarjeta **ni por su sombra**.
    final tarjetas = tester
        .widgetList<GlassCard>(find.byType(GlassCard))
        .toList();
    final rectangulos = [
      for (var i = 0; i < tarjetas.length; i++)
        tester.getRect(find.byType(GlassCard).at(i)),
    ];

    /// Radio de la sombra de una tarjeta en tema claro, con su desplazamiento.
    const alcanceSombra = 40.0;

    ui.Color papel() {
      for (var y = 60.0; y < 880; y += 4) {
        final libre = rectangulos.every(
          (r) => y < r.top - alcanceSombra || y > r.bottom + alcanceSombra,
        );
        if (libre) return pixeles.modaEn(Rect.fromLTWH(140, y - 2, 120, 4));
      }
      throw StateError('no hay franja de fondo sin tarjeta encima');
    }

    final fondo = papel();
    final lecturas = <String, ui.Color>{'papel (fondo limpio)': fondo};

    for (var i = 0; i < rectangulos.length; i++) {
      // Se muestrea el interior, apartado del borde: el filo de 1 px y el
      // redondeo de las esquinas no son la superficie de la tarjeta.
      final interior = rectangulos[i].deflate(14);
      if (interior.width < 8 || interior.height < 8) continue;
      lecturas['tarjeta ${i + 1} (${interior.height.round()} dp de alto)'] =
          pixeles.modaEn(interior);
    }

    // ignore: avoid_print
    print('\n=== Historial · tema claro · píxeles ya compuestos ===');
    for (final lectura in lecturas.entries) {
      // ignore: avoid_print
      print('  ${lectura.key.padRight(34)} ${_hex(lectura.value)}');
    }

    // ignore: avoid_print
    print('\n=== separación de cada superficie contra el papel ===');
    var minimo = double.infinity;
    for (final lectura in lecturas.entries) {
      if (lectura.key.startsWith('papel')) continue;
      final ratio = _contraste(lectura.value, fondo);
      minimo = math.min(minimo, ratio);
      final veredicto = ratio >= 1.06
          ? 'OK'
          : (ratio >= 1.03 ? 'JUSTO' : 'BAJO');
      // ignore: avoid_print
      print(
        '  ${lectura.key.padRight(34)} ${ratio.toStringAsFixed(3)}:1  $veredicto',
      );
    }

    // ignore: avoid_print
    print(
      '\n  Referencia: el mismo par en oscuro mide 1,103:1 '
      '(fondo #0B1017 / tarjeta #141B26).\n',
    );

    expect(
      minimo,
      greaterThanOrEqualTo(1.06),
      reason: 'alguna superficie se pierde contra el fondo en tema claro',
    );
  });
}

/// Píxeles de la pantalla renderizada.
class _Captura {
  const _Captura(this.bytes, this.ancho, this.alto, this.escala);

  final ByteData bytes;
  final int ancho;
  final int alto;
  final double escala;

  /// Color más repetido de una región.
  ///
  /// Se usa la moda y no la media porque dentro de una tarjeta hay texto,
  /// íconos y filos: promediarlos daría un color que no existe en pantalla,
  /// mientras que el más repetido **es** la superficie.
  ui.Color modaEn(Rect region) {
    final cuenta = <int, int>{};
    for (var y = region.top; y < region.bottom; y += 2) {
      for (var x = region.left; x < region.right; x += 2) {
        final c = colorEn(x, y);
        final clave =
            ((c.r * 255).round() << 16) |
            ((c.g * 255).round() << 8) |
            (c.b * 255).round();
        cuenta[clave] = (cuenta[clave] ?? 0) + 1;
      }
    }
    final ganador = cuenta.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
    return ui.Color.fromARGB(
      255,
      (ganador >> 16) & 0xFF,
      (ganador >> 8) & 0xFF,
      ganador & 0xFF,
    );
  }

  ui.Color colorEn(double x, double y) {
    final px = (x * escala).round().clamp(0, ancho - 1);
    final py = (y * escala).round().clamp(0, alto - 1);
    final i = (py * ancho + px) * 4;
    return ui.Color.fromARGB(
      bytes.getUint8(i + 3),
      bytes.getUint8(i),
      bytes.getUint8(i + 1),
      bytes.getUint8(i + 2),
    );
  }
}

Future<_Captura> _capturar(WidgetTester tester, GlobalKey clave) async {
  final limite =
      clave.currentContext!.findRenderObject()! as RenderRepaintBoundary;

  // `runAsync` es obligatorio: `toImage` cruza al hilo de rasterizado y el
  // reloj simulado de las pruebas no lo haría avanzar.
  final datos = await tester.runAsync(() async {
    final imagen = await limite.toImage(pixelRatio: 1);
    return imagen.toByteData(format: ui.ImageByteFormat.rawRgba);
  });

  return _Captura(datos!, limite.size.width.round(), limite.size.height.round(), 1);
}

String _hex(ui.Color c) =>
    '#${((c.r * 255).round() << 16 | (c.g * 255).round() << 8 | (c.b * 255).round()).toRadixString(16).padLeft(6, '0').toUpperCase()}';

double _contraste(ui.Color a, ui.Color b) {
  final la = _luminancia(a);
  final lb = _luminancia(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

double _luminancia(ui.Color color) {
  double canal(double v) => v <= 0.03928
      ? v / 12.92
      : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * canal(color.r) +
      0.7152 * canal(color.g) +
      0.0722 * canal(color.b);
}
