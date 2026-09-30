import '../entities/research/guard_profile.dart';
import '../entities/research/test_session.dart';
import '../entities/thermal_sample.dart';

/// Persistencia del estudio de campo.
///
/// Separa la cabecera de la sesión (una por guardia, pequeña, se reescribe
/// entera) de sus muestras (miles, sólo se añaden al final y sólo se leen al
/// exportar). Esa asimetría es el motivo de que haya dos pares de métodos en
/// lugar de un `save(session)` que lo guarde todo: reescribir 2.900 muestras
/// cada 15 segundos durante doce horas castigaría la batería y el
/// almacenamiento del teléfono del guardia.
abstract class ResearchRepository {
  /// Los guardias inscritos, incluidos los archivados.
  ///
  /// Es la tabla maestra: se lee antes que las sesiones porque la lista de
  /// selección de turno vive de ella. Una implementación puede reconstruir aquí
  /// los perfiles de sesiones anteriores al modelo relacional.
  Future<List<GuardProfile>> loadGuards();

  /// Crea o reemplaza un guardia, identificado por su `id`.
  Future<void> saveGuard(GuardProfile guard);

  /// Borra un guardia del registro.
  ///
  /// No toca sus sesiones: son datos de campo válidos y borrarlos en cascada
  /// convertiría un error de dedo en la pérdida de una noche entera. Para sacar
  /// a alguien del estudio sin perder lo medido está
  /// [GuardProfile.isArchived].
  Future<void> deleteGuard(String guardId);

  /// Todas las sesiones conocidas, de la más reciente a la más antigua.
  Future<List<TestSession>> loadSessions();

  /// Crea o reemplaza la cabecera de una sesión.
  Future<void> saveSession(TestSession session);

  /// Añade muestras al final del registro de una sesión.
  ///
  /// Es append: nunca reescribe lo ya guardado, de modo que un cierre forzado
  /// de la app a mitad de la noche cuesta como máximo el último lote.
  Future<void> appendSamples(String sessionId, List<ThermalSample> samples);

  /// Lee las muestras de una sesión, en orden cronológico.
  Future<List<ThermalSample>> loadSamples(String sessionId);

  /// Borra la cabecera y las muestras de una sesión.
  Future<void> deleteSession(String sessionId);
}
