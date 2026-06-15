import 'package:flutter/material.dart';
import 'package:flex_color_scheme/flex_color_scheme.dart';
import 'package:google_fonts/google_fonts.dart';

/// Configuración de tema elegante oscuro con rojo para Joya Express
/// Utiliza flex_color_scheme para un diseño moderno y consistente
class AppTheme {
  AppTheme._();

  // Colores personalizados para el tema oscuro elegante - Rojo vino
  static const Color _primaryRed = Color(0xFFDC2626); // Rojo vino principal
  static const Color _primaryRedLight = Color(0xFFEF4444); // Rojo vino claro
  static const Color _primaryRedDark = Color.fromARGB(255, 133, 39, 39); // Rojo vino oscuro
  static const Color _accentGold = Color(0xFFFBBF24); // Dorado más suave
  static const Color _darkBackground = Color(0xFF0F0F0F); // Negro más profundo
  static const Color _darkSurface = Color(0xFF1A1A1A); // Superficie oscura

  /// Tema oscuro elegante principal
  static ThemeData get darkTheme {
    return FlexThemeData.dark(
      // Esquema de colores rojo vino elegante
      scheme: FlexScheme.redWine,
      primary: _primaryRed,
      primaryContainer: _primaryRedDark,
      secondary: _accentGold,
      secondaryContainer: _accentGold.withValues(alpha: 0.2),

      // Configuración de superficie y fondo oscuro
      surface: _darkSurface,
      background: _darkBackground,
      scaffoldBackground: _darkBackground,

      // Configuración visual mejorada
      surfaceMode: FlexSurfaceMode.levelSurfacesLowScaffold,
      blendLevel: 18,
      appBarStyle: FlexAppBarStyle.background,
      appBarOpacity: 1.0,

      // Configuración de componentes
      subThemesData: const FlexSubThemesData(
        // AppBar personalizado
        appBarBackgroundSchemeColor: SchemeColor.surface,
        appBarCenterTitle: true,
        appBarScrolledUnderElevation: 4.0,

        // Botones elevados con más presencia
        elevatedButtonSchemeColor: SchemeColor.primary,
        elevatedButtonRadius: 16.0,
        elevatedButtonElevation: 8.0,

        // Botones de texto
        textButtonRadius: 16.0,

        // Botones outlined
        outlinedButtonRadius: 16.0,
        outlinedButtonBorderWidth: 2.0,

        // Cards con más elegancia
        cardRadius: 20.0,
        cardElevation: 6.0,

        // Input decoration más moderno
        inputDecoratorRadius: 16.0,
        inputDecoratorBorderType: FlexInputBorderType.outline,
        inputDecoratorFocusedHasBorder: true,

        // Bottom navigation
        bottomNavigationBarSelectedLabelSchemeColor: SchemeColor.primary,
        bottomNavigationBarSelectedIconSchemeColor: SchemeColor.primary,
        bottomNavigationBarBackgroundSchemeColor: SchemeColor.surface,
        bottomNavigationBarElevation: 8.0,

        // Navigation rail
        navigationRailSelectedLabelSchemeColor: SchemeColor.primary,
        navigationRailSelectedIconSchemeColor: SchemeColor.primary,

        // Chips
        chipRadius: 20.0,
        chipSelectedSchemeColor: SchemeColor.primary,

        // FAB
        fabRadius: 16.0,
        fabSchemeColor: SchemeColor.primary,

        // Dialogs
        dialogRadius: 20.0,
        dialogElevation: 8.0,

        // Bottom sheet
        bottomSheetRadius: 20.0,
        bottomSheetElevation: 8.0,

        // Snackbar
        snackBarRadius: 12.0,
        snackBarElevation: 6.0,
      ),

      // Configuración de tipografía con Google Fonts
      fontFamily: GoogleFonts.inter().fontFamily,

      // Material 3 habilitado
      useMaterial3: true,

      // Configuración de densidad visual
      visualDensity: FlexColorScheme.comfortablePlatformDensity,
    );
  }

  /// Tema claro (por si se necesita en el futuro)
  static ThemeData get lightTheme {
    return FlexThemeData.light(
      scheme: FlexScheme.red,
      primary: _primaryRed,
      primaryContainer: _primaryRedLight.withOpacity(0.1),
      secondary: _accentGold,
      secondaryContainer: _accentGold.withOpacity(0.1),

      surfaceMode: FlexSurfaceMode.highScaffoldLowSurface,
      blendLevel: 5,
      appBarStyle: FlexAppBarStyle.primary,
      appBarOpacity: 0.95,

      subThemesData: const FlexSubThemesData(
        appBarCenterTitle: true,
        elevatedButtonRadius: 12.0,
        cardRadius: 16.0,
        inputDecoratorRadius: 12.0,
        bottomNavigationBarElevation: 8.0,
        fabRadius: 16.0,
        dialogRadius: 20.0,
        bottomSheetRadius: 20.0,
        snackBarRadius: 12.0,
      ),

      fontFamily: GoogleFonts.inter().fontFamily,
      useMaterial3: true,
      visualDensity: FlexColorScheme.comfortablePlatformDensity,
    );
  }

  /// Colores personalizados adicionales para la app
  static const Color primaryRed = _primaryRed;
  static const Color primaryRedLight = _primaryRedLight;
  static const Color primaryRedDark = _primaryRedDark;
  static const Color accentGold = _accentGold;
  static const Color darkBackground = _darkBackground;
  static const Color darkSurface = _darkSurface;

  /// Gradientes personalizados
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [_primaryRed, _primaryRedDark],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient goldGradient = LinearGradient(
    colors: [_accentGold, Color(0xFFFFE55C)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}
