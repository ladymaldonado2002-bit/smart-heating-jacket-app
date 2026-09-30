import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/motion.dart';
import '../providers/bluetooth_provider.dart';
import '../providers/heater_provider.dart';
import '../screens/control/control_screen.dart';
import '../screens/dashboard/dashboard_screen.dart';
import '../screens/history/history_screen.dart';
import '../screens/project/project_screen.dart';
import '../widgets/nav/glow_nav_bar.dart';

/// Contenedor de las cuatro pestañas principales.
///
/// Usa [IndexedStack] en vez de reconstruir la pantalla en cada cambio: así el
/// scroll y el estado de cada pestaña sobreviven a la navegación, y el medidor
/// del Dashboard no reinicia su animación cada vez que se vuelve a Inicio.
///
/// ## La transición, sin perder ese estado
///
/// Un `AnimatedSwitcher` sobre el `IndexedStack` daría el desvanecido, pero
/// destruiría la pestaña saliente y con ella su scroll: volver a Historial
/// después de mirar Control devolvería la lista al principio.
///
/// La salida es animar **dentro** de cada pestaña. Cada una envuelve su
/// contenido en [_TabTransition], que se desvanece y sube 14 px al volverse
/// activa. El `IndexedStack` sigue mandando —sólo pinta la pestaña actual— y
/// nadie se reconstruye: el corte seco desaparece y el estado se queda donde
/// estaba.
class RootShell extends StatefulWidget {
  const RootShell({super.key});

  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  int _index = 0;

  @override
  void initState() {
    super.initState();

    // Enlace automático en cuanto la app está en pantalla: el guardia la abre
    // para ver la temperatura, no para pulsar "conectar". Va en un
    // post-frame porque `autoConnect` puede lanzar el diálogo de permisos y
    // notificar a los providers, y eso no puede ocurrir durante el build.
    //
    // Silencioso a propósito: si la chompa aún no está encendida, no hay nada
    // que reprochar al usuario. El botón del Dashboard reintenta a mano y ese
    // sí reporta el motivo.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(context.read<BluetoothProvider>().autoConnect(silent: true));
    });
  }

  /// Las cuatro pestañas, en el orden de la barra.
  static const List<Widget> _screens = [
    DashboardScreen(),
    ControlScreen(),
    HistoryScreen(),
    ProjectScreen(),
  ];

  static const _destinations = [
    NavDestination(
      icon: Icons.home_outlined,
      activeIcon: Icons.home_rounded,
      label: 'Inicio',
    ),
    NavDestination(
      icon: Icons.thermostat_outlined,
      activeIcon: Icons.thermostat_rounded,
      label: 'Control',
    ),
    NavDestination(
      icon: Icons.insights_outlined,
      activeIcon: Icons.insights_rounded,
      label: 'Historial',
    ),
    NavDestination(
      icon: Icons.science_outlined,
      activeIcon: Icons.science_rounded,
      label: 'Proyecto',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    // La barra se tiñe con la temperatura actual, de modo que toda la app
    // "sube de temperatura" a la vez que la prenda.
    final accent = context.select<HeaterProvider, Color>(
      (heater) => context.colors.thermal.colorAt(heater.temperature),
    );

    return Scaffold(
      extendBody: true,
      body: IndexedStack(
        index: _index,
        children: [
          for (var i = 0; i < _screens.length; i++)
            _TabTransition(isActive: _index == i, child: _screens[i]),
        ],
      ),
      bottomNavigationBar: GlowNavBar(
        destinations: _destinations,
        currentIndex: _index,
        accent: accent,
        onSelected: (index) {
          if (index == _index) return;
          // Mismo háptico que el selector de nivel: cambiar de pestaña es una
          // selección, y con guantes el aviso táctil es lo que confirma que el
          // toque cayó en el destino correcto y no entre dos.
          HapticFeedback.selectionClick();
          setState(() => _index = index);
        },
      ),
    );
  }
}


/// Desvanecido y deslizamiento corto de la pestaña que se vuelve activa.
///
/// Vive dentro del [IndexedStack] a propósito: ver la nota de [RootShell] sobre
/// por qué no se usa un `AnimatedSwitcher`.
class _TabTransition extends StatelessWidget {
  const _TabTransition({required this.isActive, required this.child});

  final bool isActive;
  final Widget child;

  /// Desplazamiento de entrada. Un poco mayor que el de una tarjeta suelta
  /// ([AppMotion.enterOffset]): aquí se mueve la pantalla entera y el gesto
  /// tiene que leerse a esa escala.
  static const double _slide = 14;

  @override
  Widget build(BuildContext context) {
    // Con movimiento reducido el cambio sigue ocurriendo; lo que desaparece es
    // el trayecto.
    if (context.reduceMotion) return child;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: isActive ? 1 : 0),
      duration: AppMotion.base,
      curve: isActive ? AppMotion.enter : AppMotion.exit,
      child: child,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, _slide * (1 - t)),
          child: child,
        ),
      ),
    );
  }
}
