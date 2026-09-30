import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Preparación común a **toda** la batería: `flutter test` ejecuta este fichero
/// antes que cualquier otro, sin que ninguna prueba tenga que invocarlo.
///
/// ## Por qué hace falta
///
/// `google_fonts` resuelve Sora e Inter desde `assets/google_fonts/` mediante
/// una carga asíncrona que se dispara la primera vez que se pinta el estilo.
/// En la app eso es invisible —un fotograma con la tipografía del sistema—,
/// pero en un golden es fatal: la imagen de referencia se captura con una
/// fuente y la comparación con otra, y el resultado depende de quién ganó la
/// carrera. Registrando las fuentes aquí, de forma síncrona y antes de la
/// primera prueba, el render deja de depender del azar.
///
/// Los nombres de familia (`Sora_700`, `Inter_regular`) no son inventados: son
/// los que `google_fonts` compone a partir del peso, y los que llevan dentro
/// los `TextStyle` de `AppTypography`. Si algún día se añade un peso a la
/// escala sin añadir su `.ttf` aquí, los goldens de ese texto saldrán con la
/// fuente de reserva — que es justo el fallo que esto previene.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  await _loadFonts();
  await _loadMaterialIcons();
  return testMain();
}

/// Carga la tipografía de iconos de Material desde el SDK.
///
/// `uses-material-design: true` la mete en el bundle de la app, pero no en el
/// de `flutter test`: sin esto cada icono sale como un cuadrado vacío. Los
/// goldens seguirían siendo deterministas —y por tanto seguirían pasando—,
/// sólo que ciegos a cualquier cambio de icono, que es la peor clase de prueba
/// verde.
Future<void> _loadMaterialIcons() async {
  final raiz = Platform.environment['FLUTTER_ROOT'] ?? _sdkDesdeEjecutable();
  if (raiz == null) return;

  final fichero = File(
    '$raiz/bin/cache/artifacts/material_fonts/materialicons-regular.otf',
  );
  if (!fichero.existsSync()) return;

  await (FontLoader('MaterialIcons')
        ..addFont(fichero.readAsBytes().then((b) => ByteData.view(b.buffer))))
      .load();
}

/// Deduce la raíz del SDK a partir del `flutter_tester` que ejecuta la prueba,
/// para cuando `FLUTTER_ROOT` no viene en el entorno.
String? _sdkDesdeEjecutable() {
  var directorio = File(Platform.resolvedExecutable).parent;
  for (var i = 0; i < 8; i++) {
    if (Directory(
      '${directorio.path}/bin/cache/artifacts/material_fonts',
    ).existsSync()) {
      return directorio.path;
    }
    if (directorio.path == directorio.parent.path) break;
    directorio = directorio.parent;
  }
  return null;
}

/// Familia de `google_fonts` → fichero del bundle.
const _fonts = <String, String>{
  'Sora_800': 'assets/google_fonts/Sora-ExtraBold.ttf',
  'Sora_700': 'assets/google_fonts/Sora-Bold.ttf',
  'Sora_600': 'assets/google_fonts/Sora-SemiBold.ttf',
  'Sora_regular': 'assets/google_fonts/Sora-Regular.ttf',
  'Inter_700': 'assets/google_fonts/Inter-Bold.ttf',
  'Inter_600': 'assets/google_fonts/Inter-SemiBold.ttf',
  'Inter_500': 'assets/google_fonts/Inter-Medium.ttf',
  'Inter_regular': 'assets/google_fonts/Inter-Regular.ttf',
};

Future<void> _loadFonts() async {
  for (final entry in _fonts.entries) {
    final fichero = File(entry.value);
    if (!fichero.existsSync()) {
      // Ruidoso a propósito: un .ttf que se mueve de sitio degradaría los
      // goldens en silencio, y un golden degradado sigue pasando.
      throw StateError(
        'Falta ${entry.value}, que la escala tipográfica necesita para '
        '${entry.key}. Los goldens saldrían con la fuente de reserva.',
      );
    }
    await (FontLoader(entry.key)
          ..addFont(
            fichero.readAsBytes().then((b) => ByteData.view(b.buffer)),
          ))
        .load();
  }
}
