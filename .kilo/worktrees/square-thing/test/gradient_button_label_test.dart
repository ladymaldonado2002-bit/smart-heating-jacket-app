import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chompa_app/core/theme/app_theme.dart';
import 'package:chompa_app/presentation/widgets/foundation/gradient_button.dart';

/// El rótulo del botón primario no se puede truncar ni descentrar.
///
/// "FINALIZAR TURNO Y EVALUAR" es la etiqueta más larga de la app y la de la
/// acción menos reversible: recortada a "FINALIZAR TURNO Y EVAL..." deja de
/// decir qué va a pasar al pulsarla. Se mide en el peor caso real —teléfono de
/// 320 dp lógicos, tarjeta con relleno y la escala de texto en el tope que
/// permite la app— y en las dos variantes, con ícono y sin él.
void main() {
  const label = 'FINALIZAR TURNO Y EVALUAR';

  Future<void> pumpButton(
    WidgetTester tester, {
    required double width,
    required double textScale,
    IconData? icon,
  }) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = Size(width, 800);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(
          body: Center(
            // Reproduce el envoltorio real: margen de pantalla más el relleno
            // de la GlassCard que contiene el botón.
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSizing.screenPadding + AppSizing.space16,
              ),
              child: GradientButton(
                label: label,
                icon: icon,
                onPressed: () {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  // 320 dp es el ancho lógico más estrecho que se ve en campo (iPhone SE 1ª
  // gen.); 1.3 es el tope de `clampedTextScaler`.
  const cases = [
    (320.0, 1.0),
    (360.0, 1.0),
    (360.0, 1.3),
    (320.0, 1.3),
  ];

  group('sin ícono', () {
    for (final (width, scale) in cases) {
      testWidgets('$width dp a escala ${scale}x entra en dos líneas', (
        tester,
      ) async {
        await pumpButton(tester, width: width, textScale: scale);

        expect(tester.takeException(), isNull);

        final text = tester.widget<Text>(find.text(label));
        expect(
          text.overflow,
          isNot(TextOverflow.ellipsis),
          reason: 'el rótulo no debe recortarse con puntos suspensivos',
        );

        final paragraph = tester.renderObject<RenderParagraph>(
          find.text(label),
        );
        expect(
          paragraph.didExceedMaxLines,
          isFalse,
          reason: 'el rótulo entra en las dos líneas disponibles',
        );
      });
    }

    testWidgets('el rótulo cae en el centro exacto del botón', (tester) async {
      await pumpButton(tester, width: 360, textScale: 1.0);

      expect(
        tester.getCenter(find.text(label)).dx,
        closeTo(tester.getCenter(find.byType(GradientButton)).dx, 0.5),
      );
    });

    testWidgets('dos líneas respiran dentro del alto del botón', (tester) async {
      await pumpButton(tester, width: 320, textScale: 1.0);

      final button = tester.getSize(find.byType(GradientButton));
      final text = tester.getSize(find.text(label));

      expect(button.height, AppSizing.primaryButtonHeight);
      // Con el relleno vertical de 12 dp arriba y abajo, el bloque de texto no
      // puede ocupar el alto completo: si lo hiciera estaría apoyado contra la
      // curva del borde, que es el amontonamiento que se quería quitar.
      expect(text.height, lessThanOrEqualTo(button.height - AppSizing.space24));
    });
  });

  group('con ícono', () {
    testWidgets('el hueco espejo mantiene el rótulo centrado', (tester) async {
      // Sin el espejo a la derecha, la fila centra el conjunto ícono+texto y el
      // rótulo queda desplazado 18 dp (la mitad del ícono más su hueco).
      await pumpButton(
        tester,
        width: 360,
        textScale: 1.0,
        icon: Icons.play_arrow_rounded,
      );

      expect(
        tester.getCenter(find.text(label)).dx,
        closeTo(tester.getCenter(find.byType(GradientButton)).dx, 0.5),
      );
    });

    testWidgets('un rótulo corto no se parte ni se encoge', (tester) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(320, 800);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: const Scaffold(
            body: Center(
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: AppSizing.screenPadding,
                ),
                child: GradientButton(
                  label: 'INICIAR TURNO',
                  icon: Icons.play_arrow_rounded,
                  onPressed: null,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final paragraph = tester.renderObject<RenderParagraph>(
        find.text('INICIAR TURNO'),
      );
      expect(paragraph.didExceedMaxLines, isFalse);
      expect(paragraph.size.height, lessThan(40));
    });
  });
}
