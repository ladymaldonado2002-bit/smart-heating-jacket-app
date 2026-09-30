// Generador del icono de la app.
//
// El arte vive en el repo como código en lugar de como un PNG opaco: así usa
// exactamente los colores de marca de `AppColors`, se ajusta por parámetros y
// se regenera nítido en cualquier tamaño.
//
// Se ejecuta sobre el motor de pruebas, que es el que expone `dart:ui`:
//
//     flutter test tool/generate_app_icon.dart
//
// Produce:
//   assets/icon/icon.png             -> icono completo (iOS + fallback Android)
//   assets/icon/icon_foreground.png  -> capa frontal del icono adaptativo
//   build/icon_preview.png           -> hoja de contacto para revisar tamaños
//
// Concepto: silueta minimalista de una chompa con hood, vista de frente, con un
// núcleo térmico que irradia calor en el pecho (naranja -> ámbar) sobre fondo
// oscuro premium.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Lienzo cuadrado de trabajo. Todas las coordenadas del arte están en este
/// espacio; el render final se escala desde aquí.
const double kArt = 1024;

// Paleta de marca (espejo de AppColors.brand / brandAlt / background).
// Espejo de `AppColors.dark.background`. Cambió con el rediseño: el negro
// neutro pasó a azul-petróleo, y el arte del icono se quedaba con el valor
// viejo horneado en el PNG fuente —que es lo que usa el icono heredado de
// Android ≤ 7.1, donde `ic_launcher_background` no interviene—.
const Color kBackground = Color(0xFF0B1017);
const Color kBrand = Color(0xFFF97316);
const Color kBrandAlt = Color(0xFFFBBF24);
const Color kEmber = Color(0xFFFFF1D6);

// Tela: blanco cálido que cae a gris cálido hacia el dobladillo.
const Color kFabricTop = Color(0xFFF6F3EF);
const Color kFabricBottom = Color(0xFFC8C1B9);

/// Caja que ocupa la prenda dentro del espacio de arte, medida sobre la propia
/// silueta. Sirve para encuadrar: el arte se dibuja con coordenadas cómodas y
/// el encuadre se calcula a partir de aquí.
const Rect kGarment = Rect.fromLTRB(176, 230, 848, 726);

/// Fracción del lado del icono que ocupa la prenda. Por debajo de ~0,7 el icono
/// se ve pequeño y perdido entre los demás de la pantalla de inicio; por encima
/// de ~0,8 se come el margen que necesita el recorte redondeado.
const double kCoverage = 0.74;

// --- Encaje con el icono adaptativo de Android ---------------------------
//
// El lienzo adaptativo mide 108dp y el launcher solo enseña los 72dp centrales
// (el resto es margen para la máscara y el parallax). Encima, flutter_launcher_icons
// mete la capa frontal en un `<inset android:inset="16%">`, o sea que el PNG
// solo ocupa el 68% del lienzo. Ambos recortes se multiplican: si además
// dibujáramos el arte al 66% "por zona segura", la prenda saldría a menos de la
// mitad del tamaño que tiene en el icono cuadrado.

/// Parte del lienzo adaptativo que el launcher llega a mostrar.
const double kAdaptiveVisibleFraction = 72 / 108;

/// Inset que flutter_launcher_icons aplica a la capa frontal (mipmap-anydpi-v26).
const double kLauncherIconsInset = 0.16;

/// Escala del arte en la capa frontal para que, tras el inset y la máscara, la
/// prenda se vea del mismo tamaño que en el icono cuadrado.
const double kAdaptiveForegroundScale =
    kAdaptiveVisibleFraction / (1 - 2 * kLauncherIconsInset);

const String kIconPath = 'assets/icon/icon.png';
const String kForegroundPath = 'assets/icon/icon_foreground.png';
const String kPreviewPath = 'build/icon_preview.png';

void main() {
  // `test` y no `testWidgets`: dentro de `testWidgets` el tiempo es falso
  // (FakeAsync) y los futures que resuelve el motor gráfico — `toImage` y el
  // encoder PNG de `toByteData` — nunca se completan, así que la generación se
  // queda colgada. Con `test` corremos en la zona asíncrona real.
  TestWidgetsFlutterBinding.ensureInitialized();

  test('genera el icono', () async {
    await _write(kIconPath, opaqueBackground: true, contentScale: 1);
  });

  test('genera la capa frontal adaptativa', () async {
    await _write(
      kForegroundPath,
      opaqueBackground: false,
      contentScale: kAdaptiveForegroundScale,
    );
  });

  test('genera la hoja de contacto', () async {
    await _writeContactSheet(kPreviewPath);
  });
}

Future<void> _write(
  String path, {
  required bool opaqueBackground,
  required double contentScale,
  int size = 1024,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.scale(size / kArt);
  _paintIcon(
    canvas,
    opaqueBackground: opaqueBackground,
    contentScale: contentScale,
  );
  await _save(recorder, path, size, size);
}

/// Hoja de contacto: el icono a los tamaños en los que de verdad se mira
/// (48/64/96 px en la pantalla de inicio) más una referencia grande y el
/// recorte circular del adaptativo. Si a 48 px no se lee, el diseño no sirve
/// por muy bien que se vea a 1024.
Future<void> _writeContactSheet(String path) async {
  const sizes = <int>[48, 64, 96, 144];
  const gap = 32.0;
  const width = 660.0;
  const height = 260.0;

  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    const Rect.fromLTWH(0, 0, width, height),
    Paint()..color = const Color(0xFF6B7280),
  );

  var x = gap;
  for (final size in sizes) {
    final rect = Rect.fromLTWH(
      x,
      (height - size) / 2,
      size.toDouble(),
      size.toDouble(),
    );
    canvas.save();
    // Squircle aproximado: así aparece en la pantalla de inicio, no cuadrado.
    canvas.clipRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(size * 0.22)),
    );
    canvas.translate(rect.left, rect.top);
    canvas.scale(size / kArt);
    _paintIcon(canvas, opaqueBackground: true, contentScale: 1);
    canvas.restore();
    x += size + gap;
  }

  // A la derecha, la capa adaptativa recortada en círculo sobre su color de
  // fondo, que es como la muestran muchos launchers de Android.
  const circle = 144.0;
  final rect = Rect.fromLTWH(
    width - gap - circle,
    (height - circle) / 2,
    circle,
    circle,
  );
  canvas.save();
  canvas.clipPath(Path()..addOval(rect));
  canvas.drawRect(rect, Paint()..color = kBackground);
  // Se reproduce la tubería real: lienzo de 108dp del que solo se ve el 72dp
  // central, con la capa frontal metida en su inset del 16%.
  canvas.translate(rect.center.dx, rect.center.dy);
  canvas.scale(circle / (kArt * kAdaptiveVisibleFraction));
  canvas.scale(1 - 2 * kLauncherIconsInset);
  canvas.translate(-kArt / 2, -kArt / 2);
  _paintIcon(
    canvas,
    opaqueBackground: false,
    contentScale: kAdaptiveForegroundScale,
  );
  canvas.restore();

  await _save(recorder, path, width.round(), height.round());
}

Future<void> _save(
  ui.PictureRecorder recorder,
  String path,
  int w,
  int h,
) async {
  final image = await recorder.endRecording().toImage(w, h);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  File(path)
    ..createSync(recursive: true)
    ..writeAsBytesSync(data!.buffer.asUint8List());
  stderr.writeln('escrito $path (${w}x$h, ${data.lengthInBytes ~/ 1024} KB)');
}

void _paintIcon(
  Canvas canvas, {
  required bool opaqueBackground,
  required double contentScale,
}) {
  if (opaqueBackground) {
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, kArt, kArt),
      Paint()..color = kBackground,
    );
  }

  // Encuadre: centrar la prenda en el lienzo y llevarla al tamaño objetivo.
  final fit = kCoverage * kArt / kGarment.longestSide;
  canvas.save();
  canvas.translate(kArt / 2, kArt / 2);
  canvas.scale(contentScale * fit);
  canvas.translate(-kGarment.center.dx, -kGarment.center.dy);
  _paintArtwork(canvas);
  canvas.restore();
}

void _paintArtwork(Canvas canvas) {
  _paintAmbientWarmth(canvas);

  final jacket = _jacketPath();
  _paintJacket(canvas, jacket);

  // El calor se dibuja en dos pasadas: recortado a la prenda (la tela se tiñe
  // como si el calor la atravesara) y derramándose fuera de ella (halo).
  canvas.save();
  canvas.clipPath(jacket);
  _paintBloom(canvas, radius: 185, alpha: 0.34);
  canvas.restore();
  _paintBloom(canvas, radius: 245, alpha: 0.20);

  _paintCore(canvas);
}

/// Centro del núcleo térmico, a la altura del pecho.
const Offset kCore = Offset(kArt / 2, 446);

/// Resplandor cálido radial detrás de la prenda.
void _paintAmbientWarmth(Canvas canvas) {
  const center = Offset(kArt / 2, 490);
  const radius = 430.0;
  canvas.drawCircle(
    center,
    radius,
    Paint()
      ..shader = ui.Gradient.radial(center, radius, <Color>[
        kBrand.withValues(alpha: 0.22),
        kBrand.withValues(alpha: 0.08),
        kBrand.withValues(alpha: 0.0),
      ], <double>[0.0, 0.55, 1.0]),
  );
}

void _paintJacket(Canvas canvas, Path jacket) {
  canvas.drawPath(
    jacket,
    Paint()
      ..isAntiAlias = true
      ..shader = ui.Gradient.linear(
        const Offset(kArt / 2, 220),
        const Offset(kArt / 2, 760),
        <Color>[kFabricTop, kFabricBottom],
      ),
  );

  // Apertura del cuello: el hueco es lo que convierte la silueta en «chompa» y
  // no en una mancha. Va en color de fondo, como espacio negativo.
  canvas.drawPath(
    _neckOpeningPath(),
    Paint()
      ..isAntiAlias = true
      ..color = kBackground,
  );
}

void _paintBloom(
  Canvas canvas, {
  required double radius,
  required double alpha,
}) {
  canvas.drawCircle(
    kCore,
    radius,
    Paint()
      ..blendMode = BlendMode.plus
      ..shader = ui.Gradient.radial(kCore, radius, <Color>[
        kBrandAlt.withValues(alpha: alpha),
        kBrand.withValues(alpha: alpha * 0.5),
        kBrand.withValues(alpha: 0.0),
      ], <double>[0.0, 0.45, 1.0]),
  );
}

/// Núcleo térmico sólido en el pecho.
void _paintCore(Canvas canvas) {
  const radius = 68.0;
  canvas.drawCircle(
    kCore,
    radius,
    Paint()
      ..isAntiAlias = true
      ..shader = ui.Gradient.radial(
        kCore.translate(0, -20),
        radius,
        <Color>[kEmber, kBrandAlt, kBrand],
        <double>[0.0, 0.40, 1.0],
      ),
  );
}

/// Silueta de la chompa: torso + mangas + hood, simétrica respecto al eje X.
///
/// Dos decisiones sostienen la legibilidad a 48 px: el torso es corto y boxy
/// (si se alarga, la prenda se lee como túnica o como figura humana) y el hood
/// es ancho y bajo (si se hace alto y redondo, se lee como cabeza).
Path _jacketPath() {
  final body = Path()
    ..moveTo(512, 300)
    // escote -> hombro
    ..cubicTo(464, 302, 412, 308, 366, 330)
    // canto exterior de la manga, hacia fuera y abajo
    ..cubicTo(304, 358, 240, 404, 194, 472)
    ..cubicTo(180, 496, 176, 520, 186, 546)
    // puño
    ..cubicTo(210, 580, 240, 600, 272, 596)
    // canto interior de la manga hasta la axila
    ..cubicTo(308, 550, 344, 500, 376, 444)
    // costado, casi recto, hasta el dobladillo
    ..cubicTo(372, 530, 360, 620, 356, 706)
    // dobladillo
    ..cubicTo(404, 722, 456, 726, 512, 726)
    // ---- espejo ----
    ..cubicTo(568, 726, 620, 722, 668, 706)
    ..cubicTo(664, 620, 652, 530, 648, 444)
    ..cubicTo(680, 500, 716, 550, 752, 596)
    ..cubicTo(784, 600, 814, 580, 838, 546)
    ..cubicTo(848, 520, 844, 496, 830, 472)
    ..cubicTo(784, 404, 720, 358, 658, 330)
    ..cubicTo(612, 308, 560, 302, 512, 300)
    ..close();

  final hood = Path()
    ..moveTo(392, 336)
    ..cubicTo(388, 268, 440, 232, 512, 230)
    ..cubicTo(584, 232, 636, 268, 632, 336)
    ..close();

  return Path.combine(PathOperation.union, body, hood);
}

/// Hueco del cuello, dentro del hood.
Path _neckOpeningPath() {
  return Path()
    ..addOval(
      Rect.fromCenter(
        center: const Offset(kArt / 2, 322),
        width: 152,
        height: 52,
      ),
    );
}
