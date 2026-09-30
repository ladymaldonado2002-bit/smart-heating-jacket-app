import 'dart:io';
import 'dart:ui' as ui;

import 'package:chompa_app/core/theme/app_theme.dart';
import 'package:chompa_app/core/theme/theme_provider.dart';
import 'package:chompa_app/domain/repositories/chompa_repository.dart';
import 'package:chompa_app/presentation/providers/alerts_provider.dart';
import 'package:chompa_app/presentation/providers/bluetooth_provider.dart';
import 'package:chompa_app/presentation/providers/heater_provider.dart';
import 'package:chompa_app/presentation/providers/research_provider.dart';
import 'package:chompa_app/presentation/providers/session_history_provider.dart';
import 'package:chompa_app/presentation/providers/settings_provider.dart';
import 'package:chompa_app/presentation/screens/settings/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_chompa_repository.dart';
import '../support/fake_research_store.dart';

/// Instrumento puntual: escribe el render de Configuración en los dos temas.
///
///     flutter test test/tools/settings_render.dart
void main() {
  for (final (nombre, modo, enlazada) in [
    ('oscuro', ThemeMode.dark, false),
    ('claro', ThemeMode.light, false),
    ('oscuro_enlazada', ThemeMode.dark, true),
    ('claro_enlazada', ThemeMode.light, true),
  ]) {
    testWidgets('configuración · $nombre', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repo = FakeChompaRepository();
      addTearDown(repo.dispose);

      await tester.binding.setSurfaceSize(const Size(400, 2100));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final clave = GlobalKey();
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<ChompaRepository>.value(value: repo),
            ChangeNotifierProvider(
              create: (_) => ThemeProvider(preferences: prefs),
            ),
            ChangeNotifierProvider(
              create: (_) => SettingsProvider(preferences: prefs),
            ),
            ChangeNotifierProvider(
              create: (_) => BluetoothProvider(repository: repo),
            ),
            ChangeNotifierProvider(
              create: (_) => HeaterProvider(repository: repo),
            ),
            ChangeNotifierProvider(
              create: (_) => SessionHistoryProvider(
                repository: repo,
                preferences: prefs,
              ),
            ),
            ChangeNotifierProvider(create: (_) => AlertsProvider()),
            ChangeNotifierProvider(
              create: (_) =>
                  ResearchProvider(chompa: repo, store: FakeResearchStore()),
            ),
          ],
          child: MaterialApp(
            themeMode: modo,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            home: RepaintBoundary(key: clave, child: const SettingsScreen()),
          ),
        ),
      );
      if (enlazada) {
        await tester.tap(find.text('Buscar chompa'));
        await tester.pumpAndSettle();
      }
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }

      final png = await tester.runAsync(() async {
        final imagen =
            await (clave.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary)
                .toImage(pixelRatio: 1);
        return imagen.toByteData(format: ui.ImageByteFormat.png);
      });

      final ruta = 'build/configuracion_$nombre.png';
      File(ruta).writeAsBytesSync(png!.buffer.asUint8List());
      // ignore: avoid_print
      print('  escrito $ruta');
    });
  }
}
