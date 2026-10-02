import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/motion.dart';
import '../../providers/bluetooth_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/foundation/ambient_backdrop.dart';
import '../../widgets/foundation/gradient_button.dart';
import '../../widgets/thermal/thermal_gauge.dart';

/// Introducción de primer arranque: tres pasos breves.
///
/// El último pide los permisos de Bluetooth **antes** de llegar al Dashboard,
/// para que el guardia no se encuentre el diálogo del sistema justo cuando
/// intenta encender la chompa con frío.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _page = 0;
  bool _requestingPermissions = false;

  static const _pages = 3;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _next() {
    if (_page < _pages - 1) {
      _controller.nextPage(duration: AppMotion.slow, curve: AppMotion.standard);
    } else {
      _finish();
    }
  }

  Future<void> _finish() async {
    setState(() => _requestingPermissions = true);

    // Se pide permisos lanzando el mismo auto-conectado que usa el Dashboard,
    // así no hay dos rutas de permisos que puedan divergir. De paso, si la
    // chompa ya está encendida el guardia entra a la app con la temperatura
    // en pantalla. Silencioso: si falla se continúa igualmente y podrá
    // reintentar desde Inicio.
    await context.read<BluetoothProvider>().autoConnect(silent: true);
    if (!mounted) return;

    context.read<BluetoothProvider>().clearFailure();
    await context.read<SettingsProvider>().markOnboardingSeen();
  }

  @override
  Widget build(BuildContext context) {
    final accent = switch (_page) {
      0 => context.colors.brand,
      1 => context.colors.thermal.colorOfBand(ThermalBand.optimo),
      _ => context.colors.info,
    };

    return Scaffold(
      // El acento cambia con la página, y `AmbientBackdrop` ya anima el color
      // con la curva del sistema: el `AnimatedContainer` a medida sobraba.
      body: AmbientBackdrop(
        accent: accent,
        showHalo: false,
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: PageView(
                  controller: _controller,
                  onPageChanged: (page) => setState(() => _page = page),
                  children: const [
                    _WelcomePage(),
                    _HowPage(),
                    _PermissionsPage(),
                  ],
                ),
              ),

              Padding(
                padding: const EdgeInsets.all(AppSizing.screenPadding),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 0; i < _pages; i++)
                          AnimatedContainer(
                            duration: AppMotion.base,
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            width: i == _page ? 26 : 8,
                            height: 8,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(4),
                              color: i == _page
                                  ? accent
                                  : context.colors.borderStrong,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSizing.space24),
                    GradientButton(
                      label: _page == _pages - 1
                          ? 'ACTIVAR Y EMPEZAR'
                          : 'SIGUIENTE',
                      icon: _page == _pages - 1
                          ? Icons.bluetooth_rounded
                          : Icons.arrow_forward_rounded,
                      isLoading: _requestingPermissions,
                      onPressed: _next,
                    ),
                    if (_page < _pages - 1)
                      TextButton(
                        onPressed: _finish,
                        style: TextButton.styleFrom(
                          foregroundColor: context.colors.textMuted,
                          minimumSize: const Size(0, AppSizing.touchMin),
                        ),
                        child: const Text('Saltar introducción'),
                      )
                    else
                      const SizedBox(height: AppSizing.touchMin),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Andamiaje común de las páginas del onboarding.
class _OnboardingPage extends StatelessWidget {
  const _OnboardingPage({
    required this.visual,
    required this.title,
    required this.body,
  });

  final Widget visual;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: AppSizing.space32),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              visual,
              const SizedBox(height: AppSizing.space48),
              Text(
                title,
                textAlign: TextAlign.center,
                style: context.type.heroTitle,
              ).animate().fadeIn(delay: 150.ms).slideY(begin: 0.2),
              const SizedBox(height: AppSizing.space16),
              Text(
                body,
                textAlign: TextAlign.center,
                style: context.type.bodyLarge.copyWith(
                  color: context.colors.textSecondary,
                ),
              ).animate().fadeIn(delay: 250.ms).slideY(begin: 0.2),
            ],
          ),
        ),
      ),
    );
  }
}

class _WelcomePage extends StatelessWidget {
  const _WelcomePage();

  @override
  Widget build(BuildContext context) {
    return _OnboardingPage(
      title: AppStrings.appName,
      body:
          'Controla el calor de tu chompa desde el teléfono y pasa el turno de '
          'noche sin frío.',
      visual:
          Container(
                width: 132,
                height: 132,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: context.colors.brandGradient,
                  boxShadow: [
                    BoxShadow(
                      color: context.colors.brand.withValues(alpha: 0.5),
                      blurRadius: 60,
                      spreadRadius: 4,
                    ),
                  ],
                ),
                child: Center(
                  child: SvgPicture.asset(
                    'assets/icons/jacket_outline.svg',
                    width: 66,
                    height: 66,
                    fit: BoxFit.contain,
                    colorFilter: ColorFilter.mode(
                      context.colors.onBrand,
                      BlendMode.srcIn,
                    ),
                    excludeFromSemantics: true,
                  ),
                ),
              )
              .animate()
              .scale(
                duration: AppMotion.drawIn,
                curve: AppMotion.emphasized,
                begin: const Offset(0.6, 0.6),
              )
              .then()
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .scaleXY(begin: 1.0, end: 1.05, duration: AppMotion.breath),
    );
  }
}

class _HowPage extends StatelessWidget {
  const _HowPage();

  @override
  Widget build(BuildContext context) {
    return const _OnboardingPage(
      title: 'Calor entre 30 y 40 ºC',
      body:
          'Los hilos conductores de calor calientan la prenda por efecto Joule. '
          'El sensor mide la temperatura y la app te muestra el estado en tiempo real.',
      // El propio medidor de la app hace de ilustración: el usuario ya
      // reconoce el componente cuando llega al Dashboard.
      visual: ThermalGauge(
        celsius: 33,
        isHeating: true,
        isLiveData: false,
        diameter: 200,
        showBadge: false,
      ),
    );
  }
}

class _PermissionsPage extends StatelessWidget {
  const _PermissionsPage();

  @override
  Widget build(BuildContext context) {
    return _OnboardingPage(
      title: 'Permisos de Bluetooth',
      body:
          'Android necesita permiso para buscar dispositivos cercanos. Sólo se '
          'usa para encontrar tu chompa; la app no rastrea tu ubicación.',
      visual:
          Container(
                width: 132,
                height: 132,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: context.colors.info.withValues(alpha: 0.14),
                  border: Border.all(
                    color: context.colors.info.withValues(alpha: 0.4),
                    width: 2,
                  ),
                ),
                child: Icon(
                  Icons.bluetooth_searching_rounded,
                  size: 62,
                  color: context.colors.info,
                ),
              )
              .animate(onPlay: (c) => c.repeat())
              .shimmer(
                duration: AppMotion.breath,
                color: context.colors.info.withValues(alpha: 0.35),
              ),
    );
  }
}
