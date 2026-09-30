import 'dart:async';

import 'package:chompa_app/presentation/app/root_shell.dart';
import 'package:chompa_app/presentation/screens/research/report_dashboard_screen.dart';
import 'package:chompa_app/presentation/screens/research/study_loading_screen.dart';
import 'package:chompa_app/presentation/widgets/nav/glow_nav_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/golden_harness.dart';

/// Retratos de referencia de la interfaz.
///
/// Sustituye a las sondas de `test/tools/` —`light_contrast_probe`,
/// `skeleton_render`, `report_skeleton_render`—, que servían para mirar una
/// pantalla concreta a mano. Esto no se mira: se compara. Cualquier cambio de
/// token, de tipografía o de reparto que altere un píxel de estas doce
/// imágenes rompe la batería.
///
/// ## Qué cubre y qué no
///
/// Cubre lo que se puede comparar de forma determinista: reparto, tamaños,
/// color compuesto, tipografía. **No** cubre el desenfoque del `BackdropFilter`
/// ni el resplandor como los pinta la GPU del teléfono —el motor de pruebas los
/// aproxima—, así que el vidrio y el glow siguen necesitando un vistazo en el
/// dispositivo. Ésa es la parte que el protocolo de rondas resuelve a ojo.
///
/// ## Regenerar
///
///     flutter test --update-goldens test/golden_test.dart
///
/// Regenerar es afirmar que la imagen nueva es la correcta. Conviene mirar el
/// `git diff` de los PNG antes de darlo por bueno: si cambió algo que no se
/// tocó, el golden acaba de hacer su trabajo.
void main() {
  /// Las cuatro pestañas, en el orden de la barra inferior: nombre del fichero
  /// y rótulo con el que se toca.
  const pestanas = <String, String>{
    'inicio': 'Inicio',
    'control': 'Control',
    'historial': 'Historial',
    'proyecto': 'Proyecto',
  };

  for (final (tema, modo) in [
    ('oscuro', ThemeMode.dark),
    ('claro', ThemeMode.light),
  ]) {
    group('tema $tema', () {
      for (final (indice, entrada) in pestanas.entries.indexed) {
        testWidgets('pestaña ${entrada.key}', (tester) async {
          final harness = await GoldenHarness.create(tester);
          await harness.pump(tester, const RootShell(), mode: modo);
          await harness.connect(tester);

          // Se navega tocando la barra, no construyendo la pantalla suelta:
          // así el golden incluye la barra inferior y su tinte térmico, que es
          // parte de lo que puede romperse al mover un token.
          //
          // Por rótulo y no por icono: el icono de una pestaña cambia al
          // activarse (`activeIcon`), así que buscar el activo no encuentra
          // nada antes de pulsar. El rótulo está siempre. Y acotado a la barra,
          // porque 'Control' e 'Historial' también son palabras del contenido.
          if (indice > 0) {
            await tester.tap(
              find.descendant(
                of: find.byType(GlowNavBar),
                matching: find.text(entrada.value),
              ),
            );
            await GoldenHarness.settle(tester);
          }

          await expectLater(
            find.byType(RootShell),
            matchesGoldenFile('goldens/${entrada.key}_$tema.png'),
          );
        });
      }

      testWidgets('esqueleto de arranque', (tester) async {
        final harness = await GoldenHarness.create(tester);
        await harness.pump(tester, const StudyLoadingScreen(), mode: modo);

        await expectLater(
          find.byType(StudyLoadingScreen),
          matchesGoldenFile('goldens/esqueleto_arranque_$tema.png'),
        );
      });

      testWidgets('esqueleto del panel de resultados', (tester) async {
        final harness = await GoldenHarness.create(tester);
        await harness.pump(tester, const ReportDashboardScreen(), mode: modo);

        // Se retiene la lectura y se dispara sin esperarla: el esqueleto sólo
        // existe mientras el disco está en vuelo.
        harness.researchStore.holdNext();
        unawaited(harness.research(tester).reload());
        await GoldenHarness.settle(tester);

        await expectLater(
          find.byType(ReportDashboardScreen),
          matchesGoldenFile('goldens/esqueleto_panel_$tema.png'),
        );
      });
    });
  }
}
