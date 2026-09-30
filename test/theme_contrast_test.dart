import 'dart:io';
import 'dart:math' as math;

import 'package:chompa_app/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Contraste WCAG de los tokens, tema por tema.
///
/// El brief pedía "contraste AA verificado". Verificado a ojo dura hasta el
/// siguiente ajuste de paleta; esto lo convierte en un requisito que rompe el
/// build. Cada par token–fondo que la app pinta de verdad está aquí, y si
/// alguien aclara un gris de texto medio punto, falla con el nombre del token y
/// la ratio exacta.
///
/// ## Los umbrales y por qué son esos
///
/// * **7:1** — texto principal. Es AAA, y se exige porque esta app se lee de
///   noche, de pie y de reojo: el mínimo AA de 4,5 está pensado para lectura
///   sentada y con atención.
/// * **4,5:1** — texto secundario, tamaño normal (AA).
/// * **4,5:1** — también el texto apagado. El mínimo AA para un gris de pista
///   sería 3:1, que es el umbral de *texto grande*; pero aquí ese gris rotula
///   marcas de tiempo y ayudas en tamaño pequeño, leídas de noche y de reojo.
///   Se le exige el nivel de texto normal.
/// * **3:1** — lo que es gráfico y no texto: arcos, píldoras, puntos de
///   selección, bandas del gráfico (WCAG 1.4.11).
///
/// Que el apagado suba a 4,5 no aplana la jerarquía: el secundario está por
/// encima de 6:1 en ambos temas, así que los tres escalones siguen separados.
void main() {
  /// Umbral por nivel de token.
  const aaa = 7.0;
  const aaText = 4.5;
  const aaLarge = 3.0;

  for (final (theme, colors) in [
    ('oscuro', AppColors.dark),
    ('claro', AppColors.light),
  ]) {
    group('contraste · tema $theme', () {
      /// Las tres superficies sobre las que la app pinta texto.
      final surfaces = <String, Color>{
        'background': colors.background,
        'backgroundAmbient': colors.backgroundAmbient,
        'surface': colors.surface,
        'surfaceElevated': colors.surfaceElevated,
      };

      test('el texto cumple su nivel sobre todas las superficies', () {
        final texts = <String, (Color, double)>{
          'textPrimary': (colors.textPrimary, aaa),
          'textSecondary': (colors.textSecondary, aaText),
          // Texto pequeño leído de noche: se le exige nivel de texto normal,
          // no el 3:1 de texto grande. Ver la nota de cabecera.
          'textMuted': (colors.textMuted, aaText),
        };

        for (final surface in surfaces.entries) {
          for (final text in texts.entries) {
            final (color, threshold) = text.value;
            expect(
              _ratio(color, surface.value),
              greaterThanOrEqualTo(threshold),
              reason:
                  '$theme: ${text.key} sobre ${surface.key} da '
                  '${_ratio(color, surface.value).toStringAsFixed(2)}:1, '
                  'por debajo de $threshold:1',
            );
          }
        }
      });

      test('la rampa térmica se distingue del fondo y de las tarjetas', () {
        // Son elementos gráficos —el arco, el punto del selector, la píldora—,
        // así que el listón es 3:1. Si una parada cae por debajo, esa banda
        // desaparece justo para quien peor ve.
        final ramp = <String, Color>{
          'heat.off': colors.thermal.heatOff,
          'heat.low': colors.thermal.heatLow,
          'heat.optimal': colors.thermal.heatOptimal,
          'heat.high': colors.thermal.heatHigh,
          'heat.risk': colors.thermal.heatRisk,
        };

        for (final surface in surfaces.entries) {
          for (final stop in ramp.entries) {
            expect(
              _ratio(stop.value, surface.value),
              greaterThanOrEqualTo(aaLarge),
              reason:
                  '$theme: ${stop.key} sobre ${surface.key} da '
                  '${_ratio(stop.value, surface.value).toStringAsFixed(2)}:1',
            );
          }
        }
      });

      test('la rampa se lee sobre el vidrio ya compuesto', () {
        // La tarjeta de vidrio no se pinta con su color: se pinta con su color
        // **a una opacidad**, sobre el fondo. Medir la rampa contra el token
        // suelto mide una superficie que en pantalla no existe, y en el tema
        // claro —donde el vidrio va al 82%— la diferencia es suficiente para
        // que un valor que pasa en la tabla falle en el teléfono.
        final vidrio = Color.alphaBlend(
          colors.surfaceGlass.withValues(alpha: colors.glassOpacity),
          colors.background,
        );

        final ramp = <String, Color>{
          'heat.off': colors.thermal.heatOff,
          'heat.low': colors.thermal.heatLow,
          'heat.optimal': colors.thermal.heatOptimal,
          'heat.high': colors.thermal.heatHigh,
          'heat.risk': colors.thermal.heatRisk,
        };

        for (final stop in ramp.entries) {
          expect(
            _ratio(stop.value, vidrio),
            greaterThanOrEqualTo(aaLarge),
            reason:
                '$theme: ${stop.key} sobre el vidrio compuesto da '
                '${_ratio(stop.value, vidrio).toStringAsFixed(2)}:1',
          );
        }
      });

      test('los colores de estado se distinguen del fondo', () {
        // El naranja de marca no está en esta lista y no es un olvido: no se
        // usa como marca sobre el fondo sino como **relleno** de un control, y
        // lo que la WCAG le exige entonces es que su contorno y su rótulo
        // contrasten, no el relleno. Eso se verifica en la prueba siguiente.
        final states = <String, Color>{
          'success': colors.success,
          'warning': colors.warning,
          'danger': colors.danger,
          'info': colors.info,
          'neutral': colors.neutral,
        };

        for (final state in states.entries) {
          expect(
            _ratio(state.value, colors.background),
            greaterThanOrEqualTo(aaLarge),
            reason:
                '$theme: ${state.key} da '
                '${_ratio(state.value, colors.background).toStringAsFixed(2)}:1',
          );
        }
      });

      test('el texto sobre relleno saturado es legible', () {
        // `onBrand` va encima del degradado naranja del botón primario; se mide
        // contra las dos paradas, porque el rótulo cruza el degradado entero.
        for (final fill in [colors.brand, colors.brandAlt]) {
          expect(
            _ratio(colors.onBrand, fill),
            greaterThanOrEqualTo(aaText),
            reason: '$theme: onBrand sobre relleno de marca',
          );
        }
        expect(
          _ratio(colors.onInverseSurface, colors.inverseSurface),
          greaterThanOrEqualTo(aaText),
          reason: '$theme: texto del snackbar',
        );
      });

      test('el borde del botón de marca es perceptible', () {
        // WCAG 1.4.11: el límite de un control tiene que distinguirse de lo que
        // hay alrededor. El relleno naranja lo consigue solo en oscuro (5,5:1);
        // sobre el papel claro se queda en 2,6:1, y por eso existe `brandEdge`.
        //
        // La regla se escribe como disyunción a propósito: cualquiera de las
        // dos vías sirve, y así la prueba no obliga a dibujar un filo donde no
        // hace falta ni deja pasar un botón sin límite donde sí.
        final fill = _ratio(colors.brand, colors.background);
        final edge = colors.brandEdge.a == 0
            ? 0.0
            : _ratio(colors.brandEdge, colors.background);

        expect(
          math.max(fill, edge),
          greaterThanOrEqualTo(aaLarge),
          reason:
              '$theme: ni el relleno (${fill.toStringAsFixed(2)}:1) ni el filo '
              '(${edge.toStringAsFixed(2)}:1) delimitan el botón',
        );
      });

      test('los tres planos se distinguen entre sí', () {
        // Profundidad medida, no a ojo. El fallo que esto atrapa es el del tema
        // claro: con la tarjeta en blanco puro sobre un fondo casi blanco, la
        // separación caía a 1,03:1 y las tarjetas se perdían contra el papel,
        // mientras el tema oscuro las separaba al doble. Un sistema de dos
        // temas no puede tener un plano de profundidad en uno y no en el otro.
        //
        // Los umbrales son bajos a propósito: una superficie no es texto, y
        // aquí lo que se exige es *perceptibilidad*, no legibilidad. Por encima
        // de 1,25 los escalones dejarían de leerse como el mismo material.
        final fondoTarjeta = _ratio(colors.surface, colors.background);
        final tarjetaElevada = _ratio(colors.surfaceElevated, colors.surface);

        expect(
          fondoTarjeta,
          inInclusiveRange(1.06, 1.25),
          reason:
              '$theme: tarjeta sobre fondo a '
              '${fondoTarjeta.toStringAsFixed(3)}:1',
        );
        expect(
          tarjetaElevada,
          inInclusiveRange(1.03, 1.25),
          reason:
              '$theme: elevada sobre tarjeta a '
              '${tarjetaElevada.toStringAsFixed(3)}:1',
        );

        // Y la elevación apunta al mismo lado que en el otro tema: cada plano
        // se aleja del fondo en la dirección de su propia luz.
        final haciaLaLuz =
            colors.background.computeLuminance() <
            colors.surface.computeLuminance();
        expect(
          colors.surface.computeLuminance() <
              colors.surfaceElevated.computeLuminance(),
          haciaLaLuz,
          reason: '$theme: la escala de elevación se invierte a mitad',
        );
      });

      test('el filo de 1px se ve sin dibujar una rejilla', () {
        // El borde se compone sobre la superficie porque es semitransparente.
        final edge = Color.alphaBlend(colors.border, colors.surface);
        final ratio = _ratio(edge, colors.surface);

        expect(
          ratio,
          greaterThan(1.0),
          reason: '$theme: un borde invisible no separa nada',
        );
        expect(
          ratio,
          lessThan(1.6),
          reason:
              '$theme: por encima de esto el filo se lee como una caja y la '
              'pantalla se convierte en una rejilla',
        );
      });
    });
  }

  group('paridad entre temas', () {
    test('ambos temas declaran exactamente las mismas claves', () {
      // El fallo clásico de un sistema de dos temas es que uno gane un token y
      // el otro se quede atrás; entonces la pantalla se ve bien en el tema en
      // el que se desarrolló y mal en el otro. Con `lerp` obligando a recorrer
      // todos los campos, basta comprobar que interpolar no pierde ninguno.
      final middle = AppColors.dark.lerp(AppColors.light, 0.5);

      expect(middle.background, isNot(AppColors.dark.background));
      expect(middle.backgroundAmbient, isNot(AppColors.dark.backgroundAmbient));
      expect(middle.surfaceElevated, isNot(AppColors.dark.surfaceElevated));
      expect(middle.scrim, isNot(AppColors.dark.scrim));
      expect(middle.thermal.heatOptimal, isNot(AppColors.dark.thermal.heatOptimal));
    });

    test('el oscuro es más profundo que el claro en toda la escala', () {
      expect(
        AppColors.dark.background.computeLuminance(),
        lessThan(AppColors.light.background.computeLuminance()),
      );
      expect(
        AppColors.dark.surface.computeLuminance(),
        lessThan(AppColors.light.surface.computeLuminance()),
      );
    });

    test('el oscuro no es negro plano', () {
      // Requisito explícito de dirección de arte: fondo azul-petróleo con
      // profundidad, no un relleno liso. Dos comprobaciones: que el fondo tenga
      // matiz azul y que el halo abra hacia una segunda parada distinta.
      final background = AppColors.dark.background;

      expect(
        background.b,
        greaterThan(background.r),
        reason: 'el fondo tiene que tirar a azul, no a gris neutro',
      );
      expect(
        AppColors.dark.backgroundAmbient.computeLuminance(),
        greaterThan(background.computeLuminance()),
        reason: 'el halo abre hacia un tono más claro que el fondo',
      );
    });
  });

  group('disciplina de tokens', () {
    test('ninguna pantalla escribe un color a mano', () {
      // La regla del sistema, verificada en lugar de confiada. Se recorre la
      // capa de presentación entera buscando literales de color; las dos únicas
      // excepciones están declaradas abajo con su motivo.
      final offenders = <String>[];
      // `(?<![A-Za-z])` evita que `AppColors.` cuente como `Colors.`: sin eso,
      // una referencia a un token en un comentario se delataría a sí misma.
      final literal = RegExp(
        r'Color\(0x|(?<![A-Za-z])Colors\.(?!transparent\b)[a-z]',
      );

      for (final entity in Directory('lib/presentation').listSync(
        recursive: true,
      )) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;

        // `project_content.dart` guarda los colores oficiales de los ODS de la
        // ONU. No son tokens de esta app: son la identidad de un tercero y no
        // cambian con el tema, igual que no cambia el logo de la universidad.
        if (entity.path.endsWith('project_content.dart')) continue;

        final lines = entity.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          // Los comentarios citan tokens por su nombre; lo que se audita aquí
          // es el código que pinta.
          if (lines[i].trimLeft().startsWith('//')) continue;
          if (literal.hasMatch(lines[i])) {
            offenders.add('${entity.path}:${i + 1}  ${lines[i].trim()}');
          }
        }
      }

      expect(
        offenders,
        isEmpty,
        reason:
            'Si un widget necesita un color que no está en AppColors, el token '
            'falta y hay que añadirlo al sistema, no inventarlo en el widget:\n'
            '${offenders.join('\n')}',
      );
    });
  });
}

/// Ratio de contraste WCAG 2.1 entre dos colores opacos.
double _ratio(Color foreground, Color background) {
  final a = _relativeLuminance(foreground);
  final b = _relativeLuminance(background);
  final lighter = math.max(a, b);
  final darker = math.min(a, b);
  return (lighter + 0.05) / (darker + 0.05);
}

/// Luminancia relativa según la fórmula de la WCAG.
///
/// No se usa `Color.computeLuminance()` en los cálculos de ratio para dejar la
/// fórmula a la vista: es el número que hay que poder defender si alguien
/// pregunta por la accesibilidad en la sustentación.
double _relativeLuminance(Color color) {
  double channel(double value) =>
      value <= 0.03928 ? value / 12.92 : math.pow((value + 0.055) / 1.055, 2.4).toDouble();

  return 0.2126 * channel(color.r) +
      0.7152 * channel(color.g) +
      0.0722 * channel(color.b);
}
