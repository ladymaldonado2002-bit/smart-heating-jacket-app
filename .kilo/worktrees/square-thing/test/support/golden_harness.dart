import 'dart:convert';

import 'package:chompa_app/core/theme/app_theme.dart';
import 'package:chompa_app/core/theme/theme_provider.dart';
import 'package:chompa_app/domain/entities/thermal_sample.dart';
import 'package:chompa_app/domain/repositories/chompa_repository.dart';
import 'package:chompa_app/presentation/providers/alerts_provider.dart';
import 'package:chompa_app/presentation/providers/bluetooth_provider.dart';
import 'package:chompa_app/presentation/providers/heater_provider.dart';
import 'package:chompa_app/presentation/providers/research_provider.dart';
import 'package:chompa_app/presentation/providers/session_history_provider.dart';
import 'package:chompa_app/presentation/providers/settings_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_chompa_repository.dart';
import 'holdable_research_store.dart';

/// Andamiaje común de los goldens.
///
/// Un golden sólo vale si la única causa posible de que cambie la imagen es un
/// cambio del código que se está probando. Todo lo demás —tamaño de la
/// superficie, datos, reloj, tipografías— tiene que estar clavado, y de eso se
/// ocupa este fichero. Las fuentes las registra `test/flutter_test_config.dart`
/// antes de la primera prueba.
class GoldenHarness {
  GoldenHarness._(this.repository, this.preferences);

  final FakeChompaRepository repository;
  final SharedPreferences preferences;

  /// Almacén del estudio, expuesto para poder retener una lectura y retratar
  /// el esqueleto del panel.
  final HoldableResearchStore researchStore = HoldableResearchStore();

  /// Tamaño de referencia: un teléfono de gama media en vertical, que es el
  /// único formato en el que esta app se usa.
  static const Size surface = Size(400, 880);

  /// Serie de temperaturas del historial.
  ///
  /// Escrita a mano y no generada: una curva fija hace que el gráfico dibuje
  /// siempre los mismos píxeles. Sube de 22 a 34 y se asienta en la banda
  /// óptima, que es la forma que tiene un turno que salió bien —y por tanto la
  /// que conviene tener de referencia—.
  static const List<double> historySeries = [
    22.4, 23.1, 24.8, 26.3, 28.0, 29.6, 31.2, 32.5, 33.4, 33.9,
    34.2, 34.0, 33.6, 33.8, 34.1, 33.7, 33.3, 33.5, 33.9, 34.0,
  ];

  /// Cadencia de muestreo real de la app.
  static const Duration cadence = Duration(seconds: 15);

  /// Origen de la serie, **anclado al reloj real** y no a una fecha fija.
  ///
  /// Contraintuitivo, pero obligado: `SessionHistoryProvider` añade cada
  /// lectura del sensor con `DateTime.now()`, así que la muestra viva que
  /// emite [connect] se pega al final de esta serie. Con un origen fijo en el
  /// pasado, la duración del historial pasaba a ser la distancia hasta hoy
  /// —miles de horas, creciendo un día por día— y el golden cambiaba solo.
  /// Anclándolo aquí, la serie termina donde empieza la muestra viva y la
  /// duración queda clavada en los cinco minutos que abarca.
  static DateTime get epoch =>
      DateTime.now().subtract(cadence * historySeries.length);

  static Future<GoldenHarness> create(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({
      // El onboarding se da por visto: los goldens retratan la app en uso, no
      // su primera apertura.
      'onboarding_seen': true,
      // Serializado con la entidad de verdad, no con un mapa escrito a mano:
      // si el formato del fichero cambia, el historial se leería igual en vez
      // de caer al `catch` que lo vacía en silencio y dejar un golden en
      // blanco que sigue pasando.
      'session_samples': jsonEncode([
        for (var i = 0; i < historySeries.length; i++)
          ThermalSample(
            timestamp: epoch.add(cadence * i),
            celsius: historySeries[i],
            isLive: true,
          ).toJson(),
      ]),
    });

    final harness = GoldenHarness._(
      FakeChompaRepository(),
      await SharedPreferences.getInstance(),
    );

    await tester.binding.setSurfaceSize(surface);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    addTearDown(harness.repository.dispose);

    return harness;
  }

  /// Monta [screen] con el árbol de providers completo y el tema pedido.
  Future<void> pump(
    WidgetTester tester,
    Widget screen, {
    required ThemeMode mode,
  }) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<ChompaRepository>.value(value: repository),
          ChangeNotifierProvider(
            create: (_) => ThemeProvider(preferences: preferences),
          ),
          ChangeNotifierProvider(
            create: (_) => SettingsProvider(preferences: preferences),
          ),
          ChangeNotifierProvider(
            create: (_) => BluetoothProvider(repository: repository),
          ),
          ChangeNotifierProvider(
            create: (_) => HeaterProvider(repository: repository),
          ),
          ChangeNotifierProvider(
            create: (_) => SessionHistoryProvider(
              repository: repository,
              preferences: preferences,
            ),
          ),
          ChangeNotifierProvider(create: (_) => AlertsProvider()),
          ChangeNotifierProvider(
            create: (_) =>
                ResearchProvider(chompa: repository, store: researchStore),
          ),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          themeMode: mode,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          home: screen,
        ),
      ),
    );
    await settle(tester);
  }

  /// Lleva el árbol a un instante fijo del tiempo de animación.
  ///
  /// No se puede usar `pumpAndSettle`: el brillo de los esqueletos y el
  /// resplandor del medidor se repiten para siempre y nunca converge. Se avanza
  /// una cantidad fija y suficiente para que terminen las animaciones de
  /// entrada; las cíclicas quedan congeladas siempre en la misma fase, que es
  /// lo que hace comparable la imagen.
  static Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 700));
  }

  /// El [ResearchProvider] del árbol montado.
  ResearchProvider research(WidgetTester tester) =>
      Provider.of<ResearchProvider>(
        tester.element(find.byType(MaterialApp)),
        listen: false,
      );

  /// Conecta la prenda y fija una lectura viva, para retratar la app en uso.
  ///
  /// Sin esto el tablero sale en "sin enlace" y el medidor vacío, que es el
  /// estado menos informativo de los posibles. La telemetría se marca en vivo
  /// además de emitir la cifra: si sólo se emite el número, el medidor lo
  /// muestra pero rotula "SIN DATOS", y congelar esa media tinta como
  /// referencia escondería precisamente el estado normal de trabajo.
  ///
  /// 33,4 °C cae dentro de la banda óptima (30–35), así que el golden fija
  /// también los colores de esa banda —que son los que más se miran—.
  Future<void> connect(WidgetTester tester, {double celsius = 33.4}) async {
    await repository.autoConnect();
    repository.emitTelemetryLive(true);
    repository.emitTemperature(celsius);
    await settle(tester);
  }
}
