import 'package:flutter/material.dart';

/// Sistema de movimiento: las duraciones y curvas que usa toda la app.
///
/// Existe por la misma razón que [AppColors]: si cada widget elige su propia
/// duración, la app acaba con doce velocidades distintas y el conjunto se
/// siente descoordinado aunque cada animación por separado esté bien. Aquí hay
/// cuatro duraciones y cinco curvas, y todo sale de ellas.
///
/// ## Por qué estas curvas
///
/// * [standard] — lo que cambia de sitio o de tamaño. Sale rápido y frena
///   despacio, que es como se mueven las cosas con masa.
/// * [enter] — lo que aparece. Más agresiva al arrancar: el elemento ya está a
///   la vista cuando el ojo llega, en lugar de hacerse esperar.
/// * [exit] — lo que desaparece. Acelera al irse; nadie necesita ver el final
///   de una salida.
/// * [emphasized] — el asentamiento de un instrumento. Sobrepasa levemente y
///   vuelve, que es exactamente lo que hace una aguja real al detenerse. Se
///   reserva para el medidor y la selección; usarla en todas partes haría que
///   la interfaz pareciera de goma.
/// * [loop] — respiraciones y escaneos. Simétrica, sin principio ni final
///   perceptibles.
class AppMotion {
  const AppMotion._();

  // --- Duraciones -----------------------------------------------------------

  /// Reacción inmediata a un toque: estado presionado, cambio de color.
  static const Duration fast = Duration(milliseconds: 180);

  /// Transición corriente: aparecer, deslizar, conmutar.
  static const Duration base = Duration(milliseconds: 260);

  /// Movimiento con recorrido: cambio de pantalla, asentamiento del medidor.
  static const Duration slow = Duration(milliseconds: 420);

  /// Trazado de una línea o de un arco desde cero.
  static const Duration drawIn = Duration(milliseconds: 600);

  /// Pausa para *ver* que un toque quedó registrado, antes de que la interfaz
  /// avance sola.
  ///
  /// No es una transición: es tiempo muerto deliberado. Sin él, el avance
  /// automático de la encuesta parece adelantarse a la respuesta del guardia.
  static const Duration confirm = Duration(milliseconds: 320);

  /// Latido de "esto está grabando". Más corto que [breath] porque comunica
  /// actividad, no presencia.
  static const Duration pulse = Duration(milliseconds: 1400);

  /// Respiración del halo en vivo. Lenta a propósito: comunica "en marcha" sin
  /// resultar nerviosa ni llamar la atención de terceros en la oscuridad.
  static const Duration breath = Duration(milliseconds: 2600);

  /// Barrido del estado "sin datos".
  static const Duration sweep = Duration(milliseconds: 1800);

  /// Desfase entre elementos de una entrada escalonada.
  ///
  /// 50 ms es el punto en que la secuencia se percibe como una cascada y no
  /// como elementos sueltos llegando tarde. Con seis tarjetas, la última entra
  /// 300 ms después de la primera: por debajo del cuarto de segundo que se
  /// tolera antes de sentir que la pantalla va lenta.
  static const Duration stagger = Duration(milliseconds: 50);

  // --- Curvas ---------------------------------------------------------------

  static const Curve standard = Curves.easeOutCubic;
  static const Curve enter = Curves.easeOutQuart;
  static const Curve exit = Curves.easeInCubic;
  static const Curve emphasized = Curves.easeOutBack;
  static const Curve loop = Curves.easeInOut;

  // --- Distancias -----------------------------------------------------------

  /// Desplazamiento vertical de una tarjeta que entra. Corto a propósito: lo
  /// justo para que el ojo detecte dirección, no para recorrer la pantalla.
  static const double enterOffset = 12;
}

/// Acceso al movimiento efectivo del dispositivo.
extension AppMotionContext on BuildContext {
  /// `true` si el sistema pide reducir el movimiento.
  ///
  /// No es una preferencia estética: hay personas a las que el movimiento en
  /// pantalla les provoca mareo o migraña. Cuando está activo, la app no se
  /// queda sin estados —los cambios siguen ocurriendo— sino sin trayectos.
  bool get reduceMotion => MediaQuery.maybeDisableAnimationsOf(this) ?? false;

  /// Duración efectiva de una animación: cero si el sistema pide menos
  /// movimiento.
  ///
  /// Devolver `Duration.zero` en lugar de saltarse el widget animado es
  /// deliberado: el código de la pantalla no cambia de forma según el ajuste, y
  /// así no hay dos caminos de render que puedan divergir.
  Duration motion(Duration duration) =>
      reduceMotion ? Duration.zero : duration;

  /// Curva efectiva. Con movimiento reducido se cambia el rebote por una curva
  /// plana: aunque la duración sea cero, un `AnimationController` que siga
  /// corriendo no debe sobrepasar.
  Curve motionCurve(Curve curve) => reduceMotion ? Curves.linear : curve;
}
