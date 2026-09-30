import 'package:package_info_plus/package_info_plus.dart';

import 'app_strings.dart';

/// Versión real del paquete instalado.
///
/// Se lee del bundle (`versionName`/`CFBundleShortVersionString`), que es lo
/// que `version:` del pubspec acaba grabando en el APK y en el IPA. Escribir
/// la versión a mano en la pantalla es la clase de dato que se queda atrás sin
/// que nadie lo note: [AppStrings.version] se queda sólo como último recurso y
/// como sello de los registros del estudio de campo.
class AppVersion {
  const AppVersion._();

  /// Etiqueta lista para mostrar: `1.0.0 (1)`, o sólo `1.0.0` si la
  /// plataforma no reporta número de compilación.
  ///
  /// Nunca falla: en un test de widgets o en un entorno sin el canal nativo
  /// del plugin, cae a [AppStrings.version] en vez de romper la pantalla por
  /// un dato decorativo.
  static Future<String> label() async {
    try {
      final info = await PackageInfo.fromPlatform();
      final version = info.version.isEmpty ? AppStrings.version : info.version;
      final build = info.buildNumber;
      return build.isEmpty ? version : '$version ($build)';
    } catch (_) {
      return AppStrings.version;
    }
  }
}
