import 'package:chompa_app/core/theme/app_theme.dart';
import 'package:chompa_app/core/theme/motion.dart';
import 'package:chompa_app/presentation/widgets/connection/scan_pulse.dart';
import 'package:chompa_app/presentation/widgets/foundation/entrance.dart';
import 'package:chompa_app/presentation/widgets/thermal/thermal_gauge.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Movimiento: que exista, y que se apague cuando el sistema lo pide.
///
/// Las animaciones son la parte del rediseño que más fácil se rompe en
/// silencio: nadie escribe una prueba para un desvanecido, y un refactor puede
/// dejar un `TweenAnimationBuilder` que no interpola —el fallo que tenía el
/// medidor: `begin` y `end` con el mismo valor— sin que nada falle ni se note
/// salvo mirando la pantalla de cerca.
///
/// Estas pruebas miran el **estado intermedio**: si a mitad de la animación el
/// widget ya está en su valor final, es que no hubo animación.
void main() {
  Widget host(Widget child, {bool reduceMotion = false}) => MaterialApp(
    theme: AppTheme.dark,
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: reduceMotion),
      child: Scaffold(body: Center(child: child)),
    ),
  );

  group('medidor', () {
    testWidgets('la lectura rueda en lugar de saltar', (tester) async {
      await tester.pumpWidget(
        host(
          const ThermalGauge(celsius: 18, isHeating: false, isLiveData: true),
        ),
      );
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('18'), findsOneWidget);

      // Salto grande de temperatura: de 18 a 34 ºC.
      await tester.pumpWidget(
        host(
          const ThermalGauge(celsius: 34, isHeating: true, isLiveData: true),
        ),
      );

      // Se muestrea pronto —60 ms de los 420— y no a mitad de recorrido: la
      // curva `easeOutBack` es deliberadamente impaciente y a los 150 ms ya ha
      // cubierto el 98% del trayecto. Ese es justamente el asentamiento de
      // instrumento que se buscaba, pero obliga a mirar antes para distinguir
      // "animó rápido" de "no animó".
      await tester.pump(const Duration(milliseconds: 60));
      final intermedio = _lecturaVisible(tester);
      expect(
        intermedio,
        greaterThan(18),
        reason: 'la cifra no se movió: el tween no interpola',
      );
      expect(
        intermedio,
        lessThan(34),
        reason: 'la cifra llegó al final de golpe',
      );

      // Y termina en el valor exacto.
      await tester.pump(const Duration(milliseconds: 900));
      expect(find.text('34'), findsOneWidget);
    });

    testWidgets('con movimiento reducido la lectura llega al instante', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(
          const ThermalGauge(celsius: 18, isHeating: false, isLiveData: true),
          reduceMotion: true,
        ),
      );
      await tester.pump();

      await tester.pumpWidget(
        host(
          const ThermalGauge(celsius: 34, isHeating: false, isLiveData: true),
          reduceMotion: true,
        ),
      );
      await tester.pump(const Duration(milliseconds: 16));

      // El cambio ocurre igual; lo que desaparece es el trayecto.
      expect(find.text('34'), findsOneWidget);
    });

    testWidgets('sin sensor la lectura se atenúa y avisa', (tester) async {
      await tester.pumpWidget(
        host(
          const ThermalGauge(celsius: 21, isHeating: false, isLiveData: false),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('SIN DATOS'), findsOneWidget);

      // La cifra pasa a color secundario: sigue ahí —es el último dato
      // conocido— pero deja de afirmar que es la lectura de ahora.
      final estilo = tester.widget<Text>(find.text('21')).style!;
      expect(estilo.color, AppColors.dark.textSecondary);
    });

    testWidgets('con sensor la lectura va en color principal', (tester) async {
      await tester.pumpWidget(
        host(
          const ThermalGauge(celsius: 21, isHeating: false, isLiveData: true),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('EN VIVO'), findsOneWidget);
      final estilo = tester.widget<Text>(find.text('21')).style!;
      expect(estilo.color, AppColors.dark.textPrimary);
    });

    testWidgets('la cifra usa figuras tabulares', (tester) async {
      // Sin esto, al rodar de 19 a 20 el número cambia de ancho y el bloque
      // entero se desplaza: un instrumento cuya lectura "baila" parece
      // impreciso aunque el dato sea exacto.
      await tester.pumpWidget(
        host(
          const ThermalGauge(celsius: 31, isHeating: false, isLiveData: true),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      final estilo = tester.widget<Text>(find.text('31')).style!;
      expect(
        estilo.fontFeatures?.map((f) => f.feature),
        contains('tnum'),
      );
    });

    testWidgets('no se acota la lectura por encima del límite', (tester) async {
      // Regresión: un `clamp` puesto para el rebote de la curva hacía que a
      // 47 ºC el medidor marcara 45, justo la cifra que justifica la alarma.
      await tester.pumpWidget(
        host(
          const ThermalGauge(celsius: 47, isHeating: true, isLiveData: true),
        ),
      );
      await tester.pump(const Duration(milliseconds: 900));

      expect(find.text('47'), findsOneWidget);
    });
  });

  group('entrada escalonada', () {
    testWidgets('las tarjetas entran desfasadas', (tester) async {
      await tester.pumpWidget(
        host(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: staggered(const [Text('primera'), Text('sexta')]),
          ),
        ),
      );

      // Primer frame: nada es visible todavía.
      await tester.pump();
      expect(_opacidadDe(tester, 'primera'), 0);

      // A mitad de la primera animación, la primera ya entra y la segunda
      // —desfasada 50 ms— va por detrás.
      await tester.pump(const Duration(milliseconds: 130));
      final primera = _opacidadDe(tester, 'primera');
      final sexta = _opacidadDe(tester, 'sexta');

      expect(primera, greaterThan(0));
      expect(
        sexta,
        lessThan(primera),
        reason: 'sin desfase no hay cascada, sólo un bloque que aparece',
      );

      // Y todas acaban completamente visibles.
      await tester.pump(const Duration(milliseconds: 600));
      expect(_opacidadDe(tester, 'primera'), 1);
      expect(_opacidadDe(tester, 'sexta'), 1);
    });

    testWidgets('con movimiento reducido no envuelve nada', (tester) async {
      await tester.pumpWidget(
        host(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: staggered(const [Text('única')]),
          ),
          reduceMotion: true,
        ),
      );
      await tester.pump();

      // Ni opacidad ni traslación: el hijo va directo al árbol.
      expect(
        find.descendant(
          of: find.byType(Entrance),
          matching: find.byType(Opacity),
        ),
        findsNothing,
      );
      expect(find.text('única'), findsOneWidget);
    });
  });

  group('escaneo Bluetooth', () {
    testWidgets('busca con ondas y se apaga al terminar', (tester) async {
      await tester.pumpWidget(
        host(
          const ScanPulse(
            isScanning: true,
            color: Color(0xFF38BDF8),
            child: Icon(Icons.bluetooth_searching_rounded),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      // Las ondas se pintan detrás del ícono, no lo sustituyen.
      expect(find.byType(CustomPaint), findsWidgets);
      expect(find.byIcon(Icons.bluetooth_searching_rounded), findsOneWidget);

      await tester.pumpWidget(
        host(
          const ScanPulse(
            isScanning: false,
            color: Color(0xFF38BDF8),
            child: Icon(Icons.bluetooth_rounded),
          ),
        ),
      );
      await tester.pump();

      // Sin búsqueda no queda ningún pintor propio: el hijo va directo.
      expect(
        find.descendant(
          of: find.byType(ScanPulse),
          matching: find.byType(RepaintBoundary),
        ),
        findsNothing,
      );
    });

    testWidgets('con movimiento reducido no hay ondas', (tester) async {
      await tester.pumpWidget(
        host(
          const ScanPulse(
            isScanning: true,
            color: Color(0xFF38BDF8),
            child: Icon(Icons.bluetooth_searching_rounded),
          ),
          reduceMotion: true,
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(
        find.descendant(
          of: find.byType(ScanPulse),
          matching: find.byType(RepaintBoundary),
        ),
        findsNothing,
      );
      expect(find.byIcon(Icons.bluetooth_searching_rounded), findsOneWidget);
    });
  });

  group('sistema de movimiento', () {
    testWidgets('las duraciones se anulan con movimiento reducido', (
      tester,
    ) async {
      late BuildContext reducido;
      late BuildContext normal;

      await tester.pumpWidget(
        MaterialApp(
          home: Column(
            children: [
              MediaQuery(
                data: const MediaQueryData(disableAnimations: true),
                child: Builder(
                  builder: (context) {
                    reducido = context;
                    return const SizedBox();
                  },
                ),
              ),
              MediaQuery(
                data: const MediaQueryData(),
                child: Builder(
                  builder: (context) {
                    normal = context;
                    return const SizedBox();
                  },
                ),
              ),
            ],
          ),
        ),
      );

      expect(reducido.reduceMotion, isTrue);
      expect(reducido.motion(AppMotion.slow), Duration.zero);
      expect(reducido.motionCurve(AppMotion.emphasized), Curves.linear);

      expect(normal.reduceMotion, isFalse);
      expect(normal.motion(AppMotion.slow), AppMotion.slow);
      expect(normal.motionCurve(AppMotion.emphasized), AppMotion.emphasized);
    });
  });
}

/// Lee la cifra que el medidor tiene en pantalla ahora mismo.
double _lecturaVisible(WidgetTester tester) {
  final textos = tester.widgetList<Text>(find.byType(Text));
  for (final texto in textos) {
    final valor = int.tryParse(texto.data ?? '');
    if (valor != null) return valor.toDouble();
  }
  throw StateError('el medidor no está mostrando ninguna cifra');
}

/// Opacidad efectiva con la que se está pintando un texto.
double _opacidadDe(WidgetTester tester, String texto) {
  final opacity = tester.widget<Opacity>(
    find
        .ancestor(of: find.text(texto), matching: find.byType(Opacity))
        .first,
  );
  return opacity.opacity;
}
