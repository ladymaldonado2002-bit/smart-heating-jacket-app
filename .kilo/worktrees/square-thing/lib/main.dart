import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/constants/app_strings.dart';
import 'core/constants/research_config.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_provider.dart';
import 'data/research/research_local_store.dart';
import 'data/services/bluetooth_service.dart';
import 'data/services/permission_service.dart';
import 'domain/repositories/chompa_repository.dart';
import 'domain/repositories/research_repository.dart';
import 'presentation/app/root_shell.dart';
import 'presentation/providers/alerts_provider.dart';
import 'presentation/providers/bluetooth_provider.dart';
import 'presentation/providers/heater_provider.dart';
import 'presentation/providers/research_provider.dart';
import 'presentation/providers/session_history_provider.dart';
import 'presentation/providers/settings_provider.dart';
import 'presentation/screens/onboarding/onboarding_screen.dart';
import 'presentation/screens/research/guard_picker_screen.dart';
import 'presentation/screens/research/session_saved_screen.dart';
import 'presentation/screens/research/study_loading_screen.dart';
import 'presentation/screens/research/survey_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Las tipografías vienen del bundle, nunca de la red.
  AppTypography.bootstrap();

  // Sólo vertical: la app se usa de pie, con una mano y a menudo con el
  // teléfono medio dentro del bolsillo.
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  // Se resuelve antes de `runApp` para que los providers arranquen con las
  // preferencias ya leídas y no haya un parpadeo del onboarding al dashboard.
  final preferences = await SharedPreferences.getInstance();

  runApp(ChompaApp(preferences: preferences));
}

/// Sustitutos de las dependencias de arranque, para las pruebas de integración.
///
/// La prueba E2E tiene que recorrer **el árbol real de la app** —el mismo
/// `MultiProvider`, el mismo `_Entrypoint`, las mismas pantallas—, porque un
/// harness que reconstruya el árbol a mano deja de probar lo que se instala en
/// el teléfono en cuanto alguien añada un provider aquí y se olvide allá.
///
/// Lo único que no puede viajar a una prueba es el hardware: no hay radio
/// Bluetooth en un emulador ni un ESP32 enganchado al CI. De ahí este único
/// punto de sustitución, que en producción se deja en `null` y no cambia nada.
///
/// [sampleInterval] y [flushBatch] existen por la misma razón que en
/// `ResearchProvider`: esperar quince segundos reales por muestra convertiría
/// una prueba de tres minutos en una de media hora.
@visibleForTesting
class AppOverrides {
  const AppOverrides({
    this.chompa,
    this.researchStore,
    this.sampleInterval,
    this.flushBatch,
  });

  final ChompaRepository? chompa;
  final ResearchRepository? researchStore;
  final Duration? sampleInterval;
  final int? flushBatch;
}

class ChompaApp extends StatelessWidget {
  const ChompaApp({super.key, required this.preferences, this.overrides});

  final SharedPreferences preferences;

  /// Sólo para pruebas. En producción es `null` y el árbol se arma con el
  /// servicio Bluetooth y el almacén en disco de verdad.
  final AppOverrides? overrides;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        // --- Servicios de hardware (capa data, intacta) -------------------
        // Se registran contra la abstracción del dominio: la presentación no
        // sabe que existe flutter_blue_plus.
        Provider<PermissionService>(create: (_) => const PermissionService()),
        Provider<ChompaRepository>(
          create: (context) =>
              overrides?.chompa ??
              BluetoothService(permissionService: context.read()),
          dispose: (_, repository) => repository.dispose(),
        ),

        // Persistencia del estudio de campo. Se registra contra la abstracción
        // por el mismo motivo que el repositorio BLE: migrar a SQLite el día que
        // el estudio crezca no debería tocar ni un provider ni una pantalla.
        Provider<ResearchRepository>(
          create: (_) => overrides?.researchStore ?? ResearchLocalStore(),
        ),

        // --- Sistema de diseño ---------------------------------------------
        ChangeNotifierProvider<ThemeProvider>(
          create: (_) => ThemeProvider(preferences: preferences),
        ),

        // --- Estado de la aplicación ---------------------------------------
        ChangeNotifierProvider<SettingsProvider>(
          create: (_) => SettingsProvider(preferences: preferences),
        ),
        ChangeNotifierProvider<BluetoothProvider>(
          create: (context) => BluetoothProvider(
            repository: context.read(),
            permissionService: context.read(),
          ),
        ),
        ChangeNotifierProvider<HeaterProvider>(
          create: (context) => HeaterProvider(repository: context.read()),
        ),
        ChangeNotifierProvider<SessionHistoryProvider>(
          create: (context) => SessionHistoryProvider(
            repository: context.read(),
            preferences: preferences,
          ),
        ),
        ChangeNotifierProvider<AlertsProvider>(create: (_) => AlertsProvider()),
        ChangeNotifierProvider<ResearchProvider>(
          create: (context) => ResearchProvider(
            chompa: context.read(),
            store: context.read(),
            sampleInterval:
                overrides?.sampleInterval ?? ResearchConfig.sampleInterval,
            flushBatch: overrides?.flushBatch ?? ResearchConfig.sampleFlushBatch,
          ),
        ),
      ],
      child: const _ChompaMaterialApp(),
    );
  }
}

/// `MaterialApp` suscrito al [ThemeProvider].
///
/// Está separado de [ChompaApp] para que la reconstrucción por cambio de tema
/// no vuelva a crear el `MultiProvider` — eso reiniciaría el repositorio BLE y
/// tiraría la conexión con la chompa cada vez que el usuario toca el
/// interruptor de tema.
class _ChompaMaterialApp extends StatelessWidget {
  const _ChompaMaterialApp();

  @override
  Widget build(BuildContext context) {
    final themeMode = context.select<ThemeProvider, ThemeMode>((p) => p.mode);

    return MaterialApp(
      title: AppStrings.appName,
      debugShowCheckedModeBanner: false,

      // Los diálogos de fecha y hora del registro de turno son de Material, así
      // que sus textos salen de aquí y no de la app. Se fija español en lugar de
      // seguir al sistema: el teléfono de prueba puede estar en inglés y el
      // guardia no.
      locale: const Locale('es'),
      supportedLocales: const [Locale('es'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],

      // El usuario elige; `system` delega en el ajuste del dispositivo.
      themeMode: themeMode,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,

      builder: (context, child) {
        // Se acota el escalado de fuente entre el 100% y el 130%: respeta la
        // accesibilidad del sistema, pero impide que un ajuste al 200% rompa el
        // interruptor gigante, que ya viene sobredimensionado de base, y que un
        // ajuste por debajo del 100% deje los rótulos ilegibles de noche.
        //
        // El acotado se entrega como escalador **lineal** y no con
        // `textScaler.clamp(min: 1.0, max: 1.3)`, que es lo que parecería
        // natural. El motivo es que `clamp` compone: deja un escalador acotado
        // que recuerda su suelo, y los widgets de Material vuelven a acotar por
        // su cuenta con topes bajos — 1.0 en la etiqueta de la barra de
        // navegación, y también en la cabecera del selector de fecha cuando el
        // sistema está al 100%. Al recomponerse, el tope resultante iguala al
        // suelo heredado y `TextScaler.clamp` revienta con
        // `'maxScale > minScale': is not true`, tirando el diálogo.
        //
        // Un escalador lineal no arrastra suelo: al reacotarse sólo devuelve
        // otro escalador lineal, así que ningún descendiente puede degenerar el
        // rango. Y a la vez conserva el suelo de 1.0, que es lo que evita el
        // otro fallo del selector de hora, cuyo cálculo de alto se vuelve
        // inconsistente (`minHeight > maxHeight`) por debajo del 100%.
        //
        // Se pierde la curva de escalado no lineal de Android 14+, pero por
        // debajo de 1.3 esa curva es prácticamente lineal: sólo comprime los
        // tamaños grandes, que aquí ya están recortados.
        final mediaQuery = MediaQuery.of(context);

        return MediaQuery(
          data: mediaQuery.copyWith(
            textScaler: clampedTextScaler(mediaQuery.textScaler),
          ),
          // Aquí dentro `Theme.of` ya resuelve el tema activo (incluido el caso
          // `system`), así que la barra de estado se sincroniza en vivo sin que
          // el provider tenga que consultar el brillo de la plataforma.
          child: AnnotatedRegion<SystemUiOverlayStyle>(
            value: AppTheme.overlayStyleFor(Theme.of(context).brightness),
            child: child!,
          ),
        );
      },

      home: const _Entrypoint(),
    );
  }
}

/// Escalador de texto efectivo de la app.
///
/// Extraído del `builder` para que la prueba de regresión pueda comprobar el
/// mismo código que corre en producción, en lugar de una copia que puede
/// quedarse atrás.
///
/// Acota el factor del sistema al rango 1.0–1.3. Ver el comentario del `builder`
/// sobre por qué devuelve un escalador lineal y no `textScaler.clamp(...)`.
@visibleForTesting
TextScaler clampedTextScaler(TextScaler system) {
  // Tamaño de referencia: es como el propio framework deriva un factor a partir
  // de un escalador que puede no ser lineal.
  const referenceFontSize = 14.0;
  final factor = system.scale(referenceFontSize) / referenceFontSize;
  return TextScaler.linear(factor.clamp(minTextScale, maxTextScale));
}

/// Suelo del escalado. Por debajo del 100% los rótulos se vuelven ilegibles de
/// noche, y el selector de hora de Material calcula un alto inconsistente.
const double minTextScale = 1.0;

/// Tope del escalado. Por encima del 130% el interruptor gigante se rompe.
const double maxTextScale = 1.3;

/// Decide qué pantalla toca según el punto del protocolo en que está la app.
///
/// El flujo del estudio de campo es un carril único —identificarse, usar la
/// prenda, evaluar— y aquí se resuelve con un `switch` sobre
/// [ResearchProvider.stage] en lugar de con rutas.
///
/// El motivo es que una pila de navegación se puede vaciar: un `pop` de más, un
/// gesto de atrás o un `pushReplacement` mal puesto dejarían al guardia en el
/// control térmico sin sesión abierta, o saliendo de la encuesta con once horas
/// de datos ya registrados y ninguna respuesta. Con el estado como única fuente
/// de verdad, esas dos situaciones no son alcanzables: la pantalla es una
/// función de la etapa, y la etapa está en disco.
class _Entrypoint extends StatelessWidget {
  const _Entrypoint();

  @override
  Widget build(BuildContext context) {
    final seen = context.select<SettingsProvider, bool>(
      (settings) => settings.onboardingSeen,
    );
    final stage = context.select<ResearchProvider, ResearchStage>(
      (research) => research.stage,
    );

    final Widget screen;
    if (!seen) {
      screen = const OnboardingScreen(key: ValueKey('onboarding'));
    } else {
      screen = switch (stage) {
        // Lectura del disco. Ver `StudyLoadingScreen` sobre por qué un
        // esqueleto y no un indicador de progreso.
        ResearchStage.cargando => const StudyLoadingScreen(
          key: ValueKey('loading'),
        ),
        // La selección de guardia es la puerta; el formulario del turno se
        // apila encima de ella. La etapa sigue mandando sobre qué pantalla es
        // la base, así que un `pop` de más devuelve a la lista y nunca al
        // control térmico sin sesión abierta.
        ResearchStage.sinTurno => const GuardPickerScreen(
          key: ValueKey('registro'),
        ),
        ResearchStage.registrando => const RootShell(key: ValueKey('shell')),
        ResearchStage.encuesta => const SurveyScreen(key: ValueKey('encuesta')),
        ResearchStage.cerrada => const SessionSavedScreen(
          key: ValueKey('cerrada'),
        ),
      };
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 450),
      child: screen,
    );
  }
}
