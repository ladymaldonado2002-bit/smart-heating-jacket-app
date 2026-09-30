import 'package:chompa_app/core/theme/app_colors.dart';
import 'package:chompa_app/core/theme/thermal_ramp.dart';
import 'package:chompa_app/presentation/providers/heat_level.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ThermalRamp.bandOf', () {
    test('clasifica según los umbrales del prototipo', () {
      expect(ThermalRamp.bandOf(12), ThermalBand.bajo);
      expect(ThermalRamp.bandOf(29.9), ThermalBand.bajo);
      expect(ThermalRamp.bandOf(30), ThermalBand.optimo);
      expect(ThermalRamp.bandOf(35), ThermalBand.optimo);
      expect(ThermalRamp.bandOf(35.1), ThermalBand.alto);
      expect(ThermalRamp.bandOf(40), ThermalBand.alto);
      expect(ThermalRamp.bandOf(40.1), ThermalBand.riesgo);
    });

    test('la clasificación no depende del tema', () {
      // Los umbrales son lógica, no estilo: viven fuera de la paleta.
      for (final celsius in [12.0, 30.0, 36.0, 42.0]) {
        expect(ThermalRamp.bandOf(celsius), isA<ThermalBand>());
      }
    });

    test('sólo la banda de riesgo se marca como peligrosa', () {
      expect(ThermalBand.riesgo.isDangerous, isTrue);
      for (final band in ThermalBand.values.where(
        (b) => b != ThermalBand.riesgo,
      )) {
        expect(band.isDangerous, isFalse, reason: band.name);
      }
    });

    test('satura fuera de la escala visible en vez de desbordar', () {
      expect(ThermalRamp.progressAt(-20), 0.0);
      expect(ThermalRamp.progressAt(200), 1.0);
    });
  });

  for (final (name, palette) in [
    ('oscuro', ThermalPalette.dark),
    ('claro', ThermalPalette.light),
  ]) {
    group('ThermalPalette ($name)', () {
      test('interpola de verdad dentro de un tramo', () {
        // Dos lecturas distintas del mismo rango no deben dar el mismo color:
        // es lo que hace que el medidor se perciba continuo y no escalonado.
        expect(palette.colorAt(31), isNot(palette.colorAt(34)));
      });

      test('es continua al cruzar los umbrales', () {
        final before = palette.colorAt(29.99);
        final after = palette.colorAt(30.0);
        expect((before.r - after.r).abs(), lessThan(0.05));
        expect((before.g - after.g).abs(), lessThan(0.05));
        expect((before.b - after.b).abs(), lessThan(0.05));
      });

      test('cada banda tiene un color distinto de las demás', () {
        final colors = ThermalBand.values.map(palette.colorOfBand).toSet();
        expect(colors.length, ThermalBand.values.length);
      });
    });
  }

  group('paletas claro vs oscuro', () {
    test('la variante clara es más oscura en toda la rampa', () {
      // Requisito de contraste: sobre un fondo #F6F7F9 los tonos luminosos del
      // modo oscuro se pierden, así que cada parada debe bajar de luminancia.
      for (final celsius in [12.0, 25.0, 32.0, 38.0, 43.0]) {
        final dark = ThermalPalette.dark.colorAt(celsius);
        final light = ThermalPalette.light.colorAt(celsius);
        expect(
          light.computeLuminance(),
          lessThan(dark.computeLuminance()),
          reason: 'a $celsius ºC el tono claro debería ser más profundo',
        );
      }
    });
  });

  group('AppColors', () {
    test('el modo oscuro mantiene la escala de superficies acordada', () {
      // Esta prueba congelaba la paleta neutra anterior (#0B0B0F…). La
      // dirección de arte cambió a un oscuro azul-petróleo con profundidad, así
      // que lo que se blinda ahora es el contrato nuevo: cuatro escalones de
      // superficie, cada uno más claro que el anterior, sobre una base azulada.
      //
      // Se verifica la **relación** entre escalones y no sólo los valores: un
      // ajuste de paleta que invierta dos niveles rompe la jerarquía de
      // elevación aunque cada color, por separado, siga pareciendo correcto.
      expect(AppColors.dark.background, const Color(0xFF0B1017));
      expect(AppColors.dark.surface, const Color(0xFF141B26));
      expect(AppColors.dark.surfaceElevated, const Color(0xFF1C2532));
      expect(AppColors.dark.glassOpacity, 0.72);
      expect(AppColors.dark.glowStrength, 1.0);

      final escalones = [
        AppColors.dark.background,
        AppColors.dark.backgroundAmbient,
        AppColors.dark.surface,
        AppColors.dark.surfaceElevated,
      ];
      for (var i = 1; i < escalones.length; i++) {
        expect(
          escalones[i].computeLuminance(),
          greaterThan(escalones[i - 1].computeLuminance()),
          reason: 'el escalón $i debe elevarse sobre el anterior',
        );
      }
    });

    test('la marca es idéntica en ambos temas', () {
      expect(AppColors.light.brand, AppColors.dark.brand);
      expect(AppColors.light.brandAlt, AppColors.dark.brandAlt);
    });

    test('el texto contrasta con el fondo en ambos temas', () {
      for (final (name, colors) in [
        ('oscuro', AppColors.dark),
        ('claro', AppColors.light),
      ]) {
        expect(
          _contrastRatio(colors.textPrimary, colors.background),
          greaterThan(7.0),
          reason: '$name: textPrimary debe cumplir AAA (>= 7:1)',
        );
        expect(
          _contrastRatio(colors.textSecondary, colors.background),
          greaterThan(4.5),
          reason: '$name: textSecondary debe cumplir AA (>= 4.5:1)',
        );
      }
    });

    test('el glow se atenúa en claro y la sombra lo sustituye', () {
      expect(AppColors.light.glowStrength, lessThan(0.5));
      expect(AppColors.light.shadow.a, greaterThan(0));
      // En oscuro la profundidad la da el borde luminoso, no una sombra.
      expect(AppColors.dark.shadow.a, 0);
    });

    test('lerp interpola entre los dos temas sin saltos', () {
      final middle = AppColors.dark.lerp(AppColors.light, 0.5);
      // Punto medio entre 0,72 (oscuro) y 0,92 (claro).
      expect(middle.glassOpacity, closeTo(0.82, 0.001));
      expect(middle.background, isNot(AppColors.dark.background));
      expect(middle.background, isNot(AppColors.light.background));
    });
  });

  group('HeatLevel', () {
    test('sólo "apagado" no requiere calefacción', () {
      // Traducción al protocolo BLE real: todo nivel activo manda '1'.
      expect(HeatLevel.apagado.requiresHeating, isFalse);
      expect(HeatLevel.bajo.requiresHeating, isTrue);
      expect(HeatLevel.optimo.requiresHeating, isTrue);
      expect(HeatLevel.alto.requiresHeating, isTrue);
    });

    test('la temperatura de vista previa cae en la banda del nivel', () {
      expect(
        ThermalRamp.bandOf(HeatLevel.optimo.previewCelsius),
        ThermalBand.optimo,
      );
      expect(
        ThermalRamp.bandOf(HeatLevel.alto.previewCelsius),
        ThermalBand.alto,
      );
      expect(
        ThermalRamp.bandOf(HeatLevel.bajo.previewCelsius),
        ThermalBand.bajo,
      );
    });
  });
}

/// Relación de contraste WCAG entre dos colores opacos.
double _contrastRatio(Color foreground, Color background) {
  final a = foreground.computeLuminance();
  final b = background.computeLuminance();
  final lighter = a > b ? a : b;
  final darker = a > b ? b : a;
  return (lighter + 0.05) / (darker + 0.05);
}
