/// Parámetros del trabajo de campo, en un solo sitio.
///
/// Son constantes de compilación y no ajustes de usuario a propósito: el diseño
/// de la muestra es parte del protocolo de la tesis, no algo que un guardia
/// deba poder cambiar desde el teléfono a las tres de la mañana.
class ResearchConfig {
  const ResearchConfig._();

  /// Tamaño de la muestra planificada.
  ///
  /// La app lo usa sólo para informar el avance ("5 de 8 turnos completados").
  /// Nunca bloquea: si aparece un noveno participante, se registra igual y el
  /// contador lo refleja.
  static const int participantTarget = 8;

  /// Prefijo del código anónimo del participante (`G1`…`G8`).
  static const String participantCodePrefix = 'G';

  /// Cadencia de registro de muestras durante el turno.
  ///
  /// El sensor emite cada segundo, pero la inercia térmica de una prenda se
  /// mide en decenas de segundos: guardar a 1 Hz multiplicaría por quince el
  /// tamaño del fichero sin añadir una sola conclusión. A 15 s, una jornada de
  /// 19:00 a 06:00 son ~2.640 muestras.
  static const Duration sampleInterval = Duration(seconds: 15);

  /// Cada cuántas muestras se vuelca el lote a disco.
  ///
  /// Compromiso entre escrituras y pérdida máxima: con 4 muestras, un cierre
  /// forzado de la app cuesta como mucho un minuto de registro, y el disco se
  /// toca una vez por minuto en lugar de cuatro.
  static const int sampleFlushBatch = 4;

  /// URL del Web App de Google Apps Script que recibe las sesiones.
  ///
  /// Vacía = sincronización desactivada, y entonces la app no muestra el botón.
  /// El camino soportado y suficiente para la tesis es el CSV; esto es un extra
  /// para no depender de que el teléfono llegue entero al final del estudio.
  /// Ver `SheetsSync` para el script que va del otro lado.
  static const String sheetsWebhookUrl = '';

  static bool get isSheetsSyncEnabled => sheetsWebhookUrl.isNotEmpty;
}
