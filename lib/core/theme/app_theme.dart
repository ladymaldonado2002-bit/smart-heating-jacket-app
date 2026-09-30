import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_colors.dart';
import 'app_sizing.dart';
import 'app_typography.dart';

// Punto de entrada único del sistema de diseño: los widgets importan sólo este
// archivo y obtienen tokens, medidas, tipografía, rampa térmica y accesores.
export 'app_colors.dart';
export 'app_sizing.dart';
export 'app_typography.dart';
export 'theme_context.dart';
export 'thermal_ramp.dart';

/// Temas claro y oscuro de la aplicación.
///
/// Ambos se construyen con la **misma** función a partir de un juego de
/// [AppColors]. Eso es lo que garantiza que el modo claro no sea un tema de
/// segunda: cualquier ajuste estructural (radios, densidades, formas) se aplica
/// a los dos por construcción, y sólo divergen en los valores de color.
class AppTheme {
  const AppTheme._();

  static ThemeData get dark => _build(AppColors.dark, Brightness.dark);

  static ThemeData get light => _build(AppColors.light, Brightness.light);

  /// Estilo de la barra de estado del sistema para un tema dado.
  ///
  /// En claro los íconos del sistema deben ser oscuros y viceversa; si no, la
  /// hora y la batería desaparecen contra el fondo.
  static SystemUiOverlayStyle overlayStyleFor(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final colors = isDark ? AppColors.dark : AppColors.light;

    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      // `statusBarIconBrightness` es Android; `statusBarBrightness` es iOS y va
      // invertido respecto al primero.
      statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: colors.background,
      systemNavigationBarIconBrightness: isDark
          ? Brightness.light
          : Brightness.dark,
    );
  }

  static ThemeData _build(AppColors colors, Brightness brightness) {
    final base = ThemeData(brightness: brightness, useMaterial3: true);
    final textTheme = AppTypography.textTheme(colors);

    return base.copyWith(
      brightness: brightness,
      scaffoldBackgroundColor: colors.background,
      canvasColor: colors.background,
      splashFactory: InkSparkle.splashFactory,

      // Los tokens de producto viajan en la extensión; Flutter los interpola
      // solo al cambiar de tema.
      extensions: <ThemeExtension<dynamic>>[colors],

      colorScheme: ColorScheme(
        brightness: brightness,
        primary: colors.brand,
        onPrimary: colors.onBrand,
        secondary: colors.brandAlt,
        onSecondary: colors.onBrand,
        surface: colors.surface,
        onSurface: colors.textPrimary,
        surfaceContainerHighest: colors.surfaceGlass,
        onSurfaceVariant: colors.textSecondary,
        error: colors.danger,
        onError: colors.onSaturated,
        outline: colors.borderStrong,
        outlineVariant: colors.border,
        shadow: colors.shadow,
      ),

      textTheme: textTheme,

      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        foregroundColor: colors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        systemOverlayStyle: overlayStyleFor(brightness),
        titleTextStyle: textTheme.headlineMedium,
        iconTheme: IconThemeData(color: colors.textPrimary, size: 26),
      ),

      iconTheme: IconThemeData(color: colors.textSecondary, size: 24),

      dividerTheme: DividerThemeData(
        color: colors.border,
        thickness: 1,
        space: 1,
      ),

      snackBarTheme: SnackBarThemeData(
        // En claro el snackbar invierte a superficie oscura, como en Material:
        // un aviso flotante blanco sobre fondo blanco no se despega del fondo.
        // El par inverseSurface/onInverseSurface lo resuelve sin que el tema
        // tenga que volver a preguntar por el brillo.
        backgroundColor: colors.inverseSurface,
        contentTextStyle: textTheme.bodyLarge?.copyWith(
          color: colors.onInverseSurface,
        ),
        actionTextColor: colors.brandAlt,
        behavior: SnackBarBehavior.floating,
        insetPadding: const EdgeInsets.all(AppSizing.space16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSizing.radiusSmall),
          side: BorderSide(color: colors.border),
        ),
      ),

      dialogTheme: DialogThemeData(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: textTheme.titleLarge,
        contentTextStyle: textTheme.bodyMedium,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSizing.radiusCard),
          side: BorderSide(color: colors.border),
        ),
      ),

      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        modalBarrierColor: colors.scrim,
        dragHandleColor: colors.borderStrong,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppSizing.radiusCardLarge),
          ),
        ),
      ),

      listTileTheme: ListTileThemeData(
        iconColor: colors.textSecondary,
        textColor: colors.textPrimary,
        minVerticalPadding: AppSizing.space12,
      ),

      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? colors.brand
              : colors.textMuted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? colors.brand.withValues(alpha: 0.35)
              : colors.surfaceGlass,
        ),
        trackOutlineColor: WidgetStateProperty.all(colors.border),
      ),

      // Campos de texto. Aparecen sólo en el módulo de estudio de campo (nombre
      // del guardia y observación de la encuesta), pero el estilo vive aquí y no
      // en esas pantallas: un `InputDecoration` escrito a mano es exactamente el
      // tipo de color suelto que este sistema de tokens existe para evitar.
      //
      // El `contentPadding` vertical es generoso a propósito: deja el campo por
      // encima del mínimo táctil sin tener que envolverlo en un `SizedBox`.
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.surfaceGlass.withValues(alpha: 0.5),
        // `textSecondary` y no `textMuted`: el gris apagado daba 3,5:1 sobre el
        // relleno del campo en oscuro y 2,5:1 en claro, por debajo del 4,5:1
        // que pide la WCAG para texto normal. Con este sube a 6,6:1 y 7,7:1 sin
        // dejar de leerse como texto de apoyo — la pista sigue muy por detrás
        // del valor escrito, que va en `textPrimary` a 15:1.
        hintStyle: textTheme.bodyLarge?.copyWith(color: colors.textSecondary),
        labelStyle: textTheme.bodyMedium?.copyWith(
          color: colors.textSecondary,
        ),
        floatingLabelStyle: textTheme.bodyMedium?.copyWith(color: colors.brand),
        helperStyle: textTheme.bodySmall,
        errorStyle: textTheme.bodySmall?.copyWith(color: colors.danger),
        prefixIconColor: colors.textSecondary,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSizing.space16,
          vertical: AppSizing.space20,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSizing.radiusSmall),
          borderSide: BorderSide(color: colors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSizing.radiusSmall),
          borderSide: BorderSide(color: colors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSizing.radiusSmall),
          borderSide: BorderSide(color: colors.brand, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSizing.radiusSmall),
          borderSide: BorderSide(color: colors.danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSizing.radiusSmall),
          borderSide: BorderSide(color: colors.danger, width: 2),
        ),
      ),

      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: colors.brand,
          foregroundColor: colors.onBrand,
          minimumSize: const Size(0, 48),
          shape: const StadiumBorder(),
          textStyle: textTheme.labelLarge,
        ),
      ),

      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? colors.brand
              : Colors.transparent,
        ),
        checkColor: WidgetStateProperty.all(colors.onBrand),
        side: WidgetStateBorderSide.resolveWith(
          (_) => BorderSide(color: colors.borderStrong, width: 2),
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      ),

      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: colors.brand),
      ),

      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: colors.brand,
        linearTrackColor: colors.gaugeTrack,
        circularTrackColor: colors.gaugeTrack,
      ),

      // Transición de página compartida: fade + deslizamiento sutil hacia
      // arriba. Se siente ligera y no marea en pantallas oscuras.
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: _FadeSlideTransitionBuilder(),
          TargetPlatform.iOS: _FadeSlideTransitionBuilder(),
        },
      ),
    );
  }
}

class _FadeSlideTransitionBuilder extends PageTransitionsBuilder {
  const _FadeSlideTransitionBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );

    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.035),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}
