import 'dart:io';

import 'package:chompa_app/core/constants/app_strings.dart';
import 'package:flutter_test/flutter_test.dart';

/// Guarda del nombre visible de la app.
///
/// El nombre vive en cuatro sitios que ningún compilador relaciona entre sí:
/// [AppStrings.appName] para las pantallas, `android:label` para el launcher de
/// Android, y `CFBundleDisplayName` y `CFBundleName` para el de iOS. Renombrar
/// la app y olvidar uno no rompe nada —compila, arranca, funciona— y se
/// descubre semanas después, con el nombre viejo bajo el icono en el teléfono
/// de alguien.
///
/// Esto es lo que convierte ese olvido en una prueba roja.
///
/// No cubre `pubspec.yaml:name` ni el `applicationId`, que son identificadores
/// técnicos: no admiten mayúsculas ni espacios, y cambiarlos rompe la app. Son
/// otra cosa que el nombre visible y se quedan como están a propósito.
void main() {
  group('el nombre visible no se desincroniza', () {
    test('Android usa el mismo nombre que la UI', () {
      final manifiesto = File(
        'android/app/src/main/AndroidManifest.xml',
      ).readAsStringSync();

      expect(
        manifiesto,
        contains('android:label="${AppStrings.appName}"'),
        reason:
            'El launcher de Android enseñaría un nombre distinto del que ve '
            'el usuario dentro de la app.',
      );
    });

    test('iOS usa el mismo nombre que la UI', () {
      final plist = File('ios/Runner/Info.plist').readAsStringSync();

      for (final clave in ['CFBundleDisplayName', 'CFBundleName']) {
        expect(
          _valorPlist(plist, clave),
          AppStrings.appName,
          reason: '$clave quedó descolgado del nombre de la app.',
        );
      }
    });
  });

  test('no reaparecen nombres viejos ni marcadores temporales en lib/', () {
    // Un marcador de sitio que se escape a una compilación es peor que un
    // nombre viejo: el nombre viejo al menos es una palabra.
    const prohibidos = ['Lumbre', '✨'];

    final culpables = <String>[];
    for (final fichero in Directory('lib').listSync(recursive: true)) {
      if (fichero is! File || !fichero.path.endsWith('.dart')) continue;

      final contenido = fichero.readAsStringSync();
      for (final termino in prohibidos) {
        if (contenido.contains(termino)) {
          culpables.add('${fichero.path}: $termino');
        }
      }
    }

    expect(culpables, isEmpty, reason: 'Restos del renombrado a ThermoJacket.');
  });
}

/// Primer `<string>` que sigue a `<key>clave</key>` en un plist.
///
/// Suficiente para este fichero —plano, generado por Flutter— y mucho más
/// barato que arrastrar un analizador de XML sólo para leer dos claves.
String? _valorPlist(String plist, String clave) {
  final indice = plist.indexOf('<key>$clave</key>');
  if (indice < 0) return null;

  final match = RegExp(
    r'<string>(.*?)</string>',
  ).firstMatch(plist.substring(indice));
  return match?.group(1);
}
