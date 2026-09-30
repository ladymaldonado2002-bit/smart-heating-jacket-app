import 'package:chompa_app/core/theme/app_theme.dart';
import 'package:chompa_app/domain/repositories/chompa_repository.dart';
import 'package:chompa_app/presentation/providers/research_provider.dart';
import 'package:chompa_app/presentation/screens/research/report_dashboard_screen.dart';
import 'package:chompa_app/presentation/widgets/foundation/empty_state.dart';
import 'package:chompa_app/presentation/widgets/research/report_skeleton.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/fake_chompa_repository.dart';
import 'support/holdable_research_store.dart';

/// Recarga a mano del panel de resultados.
///
/// El esqueleto de esta pantalla sólo tiene sentido si existe de verdad una
/// espera que cubrir. Estas pruebas fijan las dos mitades de esa afirmación:
/// que el gesto llega al provider, y que mientras la lectura está en vuelo la
/// pantalla enseña la silueta en lugar de cifras que pueden estar caducadas.
void main() {
  late FakeChompaRepository repository;
  late HoldableResearchStore store;

  setUp(() {
    repository = FakeChompaRepository();
    store = HoldableResearchStore();
  });

  tearDown(() => repository.dispose());

  /// Avance acotado. Hay animaciones en bucle infinito por diseño —el brillo
  /// del esqueleto—, así que `pumpAndSettle` no convergería; y sin estos
  /// fotogramas `flutter_animate` deja su temporizador de arranque pendiente y
  /// el test falla al desmontar el árbol.
  Future<void> advance(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<ResearchProvider> pumpPanel(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final research = ResearchProvider(chompa: repository, store: store);
    addTearDown(research.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<ChompaRepository>.value(value: repository),
          ChangeNotifierProvider<ResearchProvider>.value(value: research),
        ],
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const ReportDashboardScreen(),
        ),
      ),
    );
    await advance(tester);
    return research;
  }

  testWidgets('sin datos enseña el estado vacío, no el esqueleto', (
    tester,
  ) async {
    await pumpPanel(tester);

    expect(find.byType(EmptyState), findsOneWidget);
    expect(find.byType(ReportSkeleton), findsNothing);
  });

  testWidgets('durante la relectura el panel enseña el esqueleto', (
    tester,
  ) async {
    final research = await pumpPanel(tester);

    // Sin `await`: se mira la pantalla con la lectura todavía en vuelo, que es
    // el único instante en que el esqueleto existe.
    store.holdNext();
    final reloading = research.reload();
    await advance(tester);

    expect(research.isReloading, isTrue);
    expect(find.byType(ReportSkeleton), findsOneWidget);
    expect(find.byType(EmptyState), findsNothing);

    store.release();
    await reloading;
    await advance(tester);

    expect(research.isReloading, isFalse);
    expect(find.byType(ReportSkeleton), findsNothing);
    expect(find.byType(EmptyState), findsOneWidget);
  });

  testWidgets('tirar hacia abajo sobre el panel vacío dispara la recarga', (
    tester,
  ) async {
    final research = await pumpPanel(tester);

    // El estado vacío no desplaza por sí solo; si el andamiaje del
    // `RefreshIndicator` se rompe, este arrastre deja de llegar al provider.
    store.holdNext();
    await tester.fling(find.byType(EmptyState), const Offset(0, 320), 1000);
    await advance(tester);

    expect(research.isReloading, isTrue);

    store.release();
    await advance(tester);
    expect(research.isReloading, isFalse);
  });

  testWidgets('una lectura que falla conserva los datos anteriores', (
    tester,
  ) async {
    final research = await pumpPanel(tester);
    store.failNext = true;

    await research.reload();
    await advance(tester);

    expect(research.isReloading, isFalse);
    expect(research.error, contains('No se pudo releer'));
    expect(research.guards, isEmpty);
    expect(find.byType(EmptyState), findsOneWidget);
  });
}
