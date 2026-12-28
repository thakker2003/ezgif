import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Colour tokens for the dark, image-driven EZGIF aesthetic.
///
/// The palette is deliberately narrow: a near-black canvas, one charcoal
/// surface, hairline borders and a single purple accent. Colour is meant to
/// come from the artwork, not from the chrome.
abstract final class AppColors {
  static const Color background = Color(0xFF07090D);
  static const Color card = Color(0xFF11141A);
  static const Color cardRaised = Color(0xFF15181F);
  static const Color sheet = Color(0xFF14171E);

  /// Hairline borders: white at 6–10%.
  static const Color border = Color(0x14FFFFFF);
  static const Color borderSoft = Color(0x0FFFFFFF);
  static const Color divider = Color(0x0DFFFFFF);

  /// Editor surfaces: the tool panel and the controls inside it.
  static const Color panel = Color(0xFF12151B);
  static const Color control = Color(0xFF191D25);
  static const Color controlRaised = Color(0xFF1F242D);

  static const Color accent = Color(0xFF8B5CF6);
  static const Color accentBright = Color(0xFF9B6CFA);

  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xFF979DAB);
  static const Color textTertiary = Color(0xFF6B7280);

  /// Overlay used behind badges sitting on top of artwork.
  /// Purple at low opacity — selected chips, active tool tabs.
  static const Color accentWash = Color(0x268B5CF6);
  static const Color accentEdge = Color(0x808B5CF6);

  static const Color glass = Color(0x99000000);
  static const Color glassSoft = Color(0x66000000);
}

abstract final class AppRadius {
  static const double hero = 24;
  static const double card = 20;
  static const double image = 14;
  static const double badge = 8;
  static const double sheet = 26;
}

abstract final class AppShadows {
  /// Cards float on the canvas with a soft, almost invisible drop.
  static const List<BoxShadow> card = <BoxShadow>[
    BoxShadow(color: Color(0x59000000), blurRadius: 18, offset: Offset(0, 8)),
  ];

  static const List<BoxShadow> hero = <BoxShadow>[
    BoxShadow(color: Color(0x66000000), blurRadius: 26, offset: Offset(0, 12)),
  ];

  static List<BoxShadow> accentGlow(double opacity) => <BoxShadow>[
    BoxShadow(
      color: AppColors.accent.withValues(alpha: opacity),
      blurRadius: 22,
      spreadRadius: -2,
      offset: const Offset(0, 8),
    ),
  ];
}

abstract final class AppDecorations {
  static BoxDecoration card({
    double radius = AppRadius.card,
    Color color = AppColors.card,
    Color borderColor = AppColors.border,
    List<BoxShadow> shadows = AppShadows.card,
  }) {
    return BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: borderColor, width: 1),
      boxShadow: shadows,
    );
  }

  /// Readability scrim placed only over the bottom of artwork.
  static const LinearGradient imageScrim = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: <Color>[Color(0x00000000), Color(0x00000000), Color(0x73000000)],
    stops: <double>[0, 0.55, 1],
  );
}

abstract final class AppTheme {
  static const SystemUiOverlayStyle overlayStyle = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarBrightness: Brightness.dark,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: AppColors.background,
    systemNavigationBarIconBrightness: Brightness.light,
  );

  static ThemeData dark() {
    final ThemeData base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: AppColors.background,
      canvasColor: AppColors.background,
      colorScheme: base.colorScheme.copyWith(
        primary: AppColors.accent,
        secondary: AppColors.accent,
        surface: AppColors.card,
        onSurface: AppColors.textPrimary,
      ),
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      splashColor: Colors.transparent,
      iconTheme: const IconThemeData(color: AppColors.textPrimary),
      textSelectionTheme: const TextSelectionThemeData(cursorColor: AppColors.accent),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.cardRaised,
        elevation: 0,
        insetPadding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.border),
        ),
        contentTextStyle: const TextStyle(
          color: AppColors.textPrimary,
          fontSize: 14.5,
          fontWeight: FontWeight.w500,
          letterSpacing: -0.1,
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.sheet,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        modalBarrierColor: Color(0xB3000000),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
        ),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
        },
      ),
    );
  }
}
