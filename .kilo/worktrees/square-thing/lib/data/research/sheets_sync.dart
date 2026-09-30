import 'dart:convert';
import 'dart:io';

import '../../core/constants/research_config.dart';
import '../../domain/entities/research/survey.dart';
import '../../domain/entities/research/test_session.dart';

/// Envío de una sesión completada a una hoja de Google Sheets.
///
/// ## Por qué un Apps Script y no la API de Sheets
///
/// La API oficial exige OAuth: pantalla de consentimiento de Google, `client
/// id` por plataforma, huella SHA-1 del APK y una cuenta que el guardia
/// tendría que autorizar en el teléfono a mitad de la noche. Para un estudio de
/// ocho personas eso es toda la complejidad de un proyecto de integración a
/// cambio de nada.
///
/// Un Web App de Apps Script es una URL que acepta `POST`: se despliega en dos
/// minutos, no necesita credenciales en el cliente y escribe directamente en la
/// hoja de la investigadora.
///
/// ## Qué poner del otro lado
///
/// En la hoja: *Extensiones → Apps Script*, pegar esto, *Implementar → Nueva
/// implementación → Aplicación web*, ejecutar como uno mismo y con acceso
/// "cualquier persona". La URL resultante va en
/// [ResearchConfig.sheetsWebhookUrl].
///
/// ```javascript
/// function doPost(e) {
///   const hoja = SpreadsheetApp.getActiveSpreadsheet()
///                              .getSheetByName('sesiones');
///   const d = JSON.parse(e.postData.contents);
///   hoja.appendRow([
///     new Date(),            d.id_sesion,        d.codigo_participante,
///     d.nombre_participante, d.fecha_prueba,     d.hora_inicio_turno,
///     d.duracion_min,        d.temp_promedio_c,  d.temp_min_c,
///     d.temp_max_c,          d.pct_tiempo_rango_optimo,
///     d.confort_termico,     d.usabilidad,       d.comodidad,
///     d.seguridad,           d.puntaje_promedio, d.comentario,
///   ]);
///   return ContentService.createTextOutput(JSON.stringify({ok: true}))
///                        .setMimeType(ContentService.MimeType.JSON);
/// }
/// ```
///
/// ## Qué NO hace
///
/// No es la fuente de verdad. El dato vive en el teléfono y el entregable es el
/// CSV; esto es una copia de respaldo en línea para que una sesión no se pierda
/// si el teléfono se rompe antes de terminar el estudio. Por eso [send] nunca
/// lanza hacia arriba: que falle la red a las dos de la mañana no puede impedir
/// que el guardia cierre su turno.
class SheetsSync {
  const SheetsSync({this.webhookUrl = ResearchConfig.sheetsWebhookUrl});

  final String webhookUrl;

  bool get isEnabled => webhookUrl.isNotEmpty;

  /// Manda una sesión. Devuelve `true` si la hoja la aceptó.
  Future<bool> send(TestSession session) async {
    if (!isEnabled) return false;

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);

    try {
      final request = await client.postUrl(Uri.parse(webhookUrl));
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode(_payload(session)));

      final response = await request.close();
      await response.drain<void>();

      // Apps Script responde 302 hacia `googleusercontent.com` en el camino
      // feliz, así que cualquier 2xx o 3xx cuenta como entregado.
      return response.statusCode >= 200 && response.statusCode < 400;
    } catch (_) {
      return false;
    } finally {
      client.close(force: true);
    }
  }

  /// Las mismas columnas que el CSV, con números como números.
  ///
  /// Apps Script recibe JSON, así que aquí no se aplica el dialecto español: la
  /// coma decimal es cosa de Excel, no del transporte.
  Map<String, dynamic> _payload(TestSession session) {
    final metrics = session.metrics;
    final survey = session.survey;

    return {
      'id_sesion': session.id,
      'codigo_participante': session.participant.code,
      'nombre_participante': session.participant.fullName,
      'fecha_prueba': session.participant.shiftDateIso,
      'hora_inicio_turno': session.participant.shiftStart.format(),
      'inicio_registro': session.startedAt.toIso8601String(),
      'fin_registro': session.endedAt?.toIso8601String(),
      'duracion_min': metrics.totalDuration.inSeconds / 60,
      'temp_promedio_c': metrics.averageCelsius,
      'temp_min_c': metrics.minCelsius,
      'temp_max_c': metrics.maxCelsius,
      'pct_tiempo_rango_optimo': metrics.timeInOptimalRatio * 100,
      'muestras': metrics.sampleCount,
      'datos_de_sensor_real': metrics.hasLiveData,
      for (final question in SurveyCatalog.questions)
        question.id: survey?.valueOf(question),
      'puntaje_promedio': survey?.averageScore,
      'comentario': survey?.comment,
      'version_app': session.appVersion,
    };
  }
}
