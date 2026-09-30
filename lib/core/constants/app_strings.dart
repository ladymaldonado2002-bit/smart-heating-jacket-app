/// Identidad de marca de la app, en un solo sitio.
///
/// El nombre visible vive aquí y no repartido por los widgets: cambiarlo es
/// entonces una edición, no una búsqueda. Ojo con la distinción que atraviesa
/// todo el proyecto: **ThermoJacket es la app, la chompa es la prenda**. Los
/// textos que hablan del producto físico ("Conecta la chompa", "Buscando
/// chompa…") siguen diciendo chompa a propósito.
///
/// El nombre bajo el icono no sale de aquí, sino de `android:label` en el
/// AndroidManifest y de `CFBundleDisplayName`/`CFBundleName` en el Info.plist
/// de iOS. Si cambia el nombre, hay que tocar los tres sitios.
class AppStrings {
  const AppStrings._();

  static const String appName = 'ThermoJacket';
  static const String tagline = 'El calor que cuida tu turno';
  static const String descriptor = 'Chompa térmica inteligente';

  /// Prefijo de los tres CSV del reporte (`thermojacket_sesiones_…csv`).
  ///
  /// En minúsculas y sin acentos: es un nombre de fichero que va a viajar por
  /// correo, por Drive y por el Explorador de Windows. Vive aquí, y no escrito
  /// en el exportador, porque al renombrar el producto estos tres ficheros son
  /// los que nadie recuerda que llevaban el nombre viejo.
  static const String exportPrefix = 'thermojacket';

  /// Versión de respaldo, mantenida a mano en sincronía con `version:` del
  /// pubspec.
  ///
  /// Lo que se **muestra** en Configuración ya no sale de aquí: lo lee
  /// `AppVersion.label()` del paquete instalado, que es la única fuente que no
  /// se puede desincronizar. Esta constante sigue existiendo porque se graba
  /// en cada sesión del estudio de campo, y ahí hace falta un valor síncrono:
  /// el trabajo de campo dura semanas y la app se sigue corrigiendo, así que
  /// hay que poder saber con qué versión se tomó cada dato sin esperar al
  /// canal nativo del plugin al escribir la sesión.
  static const String version = '1.0.0';
}
