import 'package:flutter/material.dart';

class AppColors {
  // Charte BARISTA
  static const Color rouge = Color(0xFFC62828);
  static const Color noir = Color(0xFF121212);
  static const Color blanc = Color(0xFFFFFFFF);

  /// Texte secondaire. Éclairci (ex 0xFF757575) pour atteindre un contraste
  /// AA sur les surfaces sombres.
  static const Color grisTexte = Color(0xFFA3A3A3);

  /// Rouge du logo : réservé aux textes et icônes sur fond sombre, où le rouge
  /// principal manque de contraste. Les aplats gardent [rouge].
  static const Color rougeVif = Color(0xFFFF5A4D);

  // Surfaces
  static const Color fond = Color(0xFF000000);
  static const Color surface = Color(0xFF141414);
  static const Color surfaceHaute = Color(0xFF1F1F1F);
  static const Color bordure = Color(0xFF2A2A2A);
  static const Color rougeFond = Color(0xFF2A0E0E);
  static const Color creme = Color(0xFFF1DFC8);

  // États
  static const Color succes = Color(0xFF5BC46A);
  static const Color succesFond = Color(0xFF15301A);
  static const Color info = Color(0xFF6CB8F5);
  static const Color infoFond = Color(0xFF14273A);
  static const Color attente = Color(0xFFFFB04D);
  static const Color attenteFond = Color(0xFF38220C);
}

/// Espacements et rayons partagés (grille de 4).
class Dim {
  static const double marge = 20;
  static const double rayon = 18;
  static const double rayonPetit = 12;
  static const double bouton = 52;
}

class AppTextes {
  static const TextStyle ecran = TextStyle(
      fontSize: 26,
      height: 1.15,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.4,
      color: AppColors.blanc);
  static const TextStyle titre = TextStyle(
      fontSize: 19,
      height: 1.2,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.2,
      color: AppColors.blanc);
  static const TextStyle sousTitre = TextStyle(
      fontSize: 15,
      height: 1.25,
      fontWeight: FontWeight.w700,
      color: AppColors.blanc);
  static const TextStyle corps =
      TextStyle(fontSize: 14, height: 1.45, color: AppColors.blanc);
  static const TextStyle secondaire =
      TextStyle(fontSize: 13, height: 1.4, color: AppColors.grisTexte);
  static const TextStyle legende =
      TextStyle(fontSize: 12, height: 1.3, color: AppColors.grisTexte);
}

class AppTheme {
  static ThemeData get light => _theme(Brightness.light, AppColors.blanc);
  static ThemeData get dark => _theme(Brightness.dark, AppColors.noir);

  static ThemeData _theme(Brightness b, Color surface) {
    OutlineInputBorder bord(Color c, double l) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(Dim.rayonPetit),
          borderSide: BorderSide(color: c, width: l),
        );
    final base = ThemeData(
      useMaterial3: true,
      brightness: b,
      fontFamily: 'Inter',
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.rouge,
        brightness: b,
        surface: surface,
        primary: AppColors.rouge,
        onPrimary: AppColors.blanc,
      ),
    );
    return base.copyWith(
      scaffoldBackgroundColor: AppColors.fond,
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected)
                ? AppColors.blanc
                : AppColors.grisTexte),
        trackColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected)
                ? AppColors.rouge
                : AppColors.surfaceHaute),
        trackOutlineColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected)
                ? AppColors.rouge
                : AppColors.bordure),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.fond,
        foregroundColor: AppColors.blanc,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
            fontFamily: 'Inter',
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppColors.blanc),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.rouge,
          foregroundColor: AppColors.blanc,
          disabledBackgroundColor: AppColors.surfaceHaute,
          disabledForegroundColor: AppColors.grisTexte,
          minimumSize: const Size(0, Dim.bouton),
          elevation: 0,
          textStyle: const TextStyle(
              fontFamily: 'Inter', fontSize: 15, fontWeight: FontWeight.w700),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.blanc,
          minimumSize: const Size(0, Dim.bouton),
          side: const BorderSide(color: AppColors.bordure),
          textStyle: const TextStyle(
              fontFamily: 'Inter', fontSize: 15, fontWeight: FontWeight.w700),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.rougeVif,
          minimumSize: const Size(44, 44),
          textStyle: const TextStyle(
              fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w700),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        hintStyle: AppTextes.secondaire,
        errorMaxLines: 2,
        errorStyle: const TextStyle(fontSize: 12, color: AppColors.rougeVif),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: bord(AppColors.bordure, 1),
        enabledBorder: bord(AppColors.bordure, 1),
        focusedBorder: bord(AppColors.rougeVif, 1.5),
        errorBorder: bord(AppColors.rougeVif, 1),
        focusedErrorBorder: bord(AppColors.rougeVif, 1.5),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.surfaceHaute,
        actionTextColor: AppColors.rougeVif,
        contentTextStyle: AppTextes.corps.copyWith(fontFamily: 'Inter'),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: AppColors.bordure)),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      ),
      dividerColor: AppColors.bordure,
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: _TransitionBarista(),
        TargetPlatform.windows: _TransitionBarista(),
        TargetPlatform.linux: _TransitionBarista(),
        TargetPlatform.fuchsia: _TransitionBarista(),
        TargetPlatform.macOS: _TransitionBarista(),
        // iOS : non listé, il garde ainsi son retour par glissement natif.
      }),
    );
  }
}

/// Fondu avec un léger glissement : discret et peu coûteux.
class _TransitionBarista extends PageTransitionsBuilder {
  const _TransitionBarista();

  @override
  Widget buildTransitions<T>(
      PageRoute<T> route,
      BuildContext context,
      Animation<double> animation,
      Animation<double> secondaryAnimation,
      Widget child) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final courbe = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic);
    return FadeTransition(
      opacity: courbe,
      child: SlideTransition(
          position: Tween(begin: const Offset(0.06, 0), end: Offset.zero)
              .animate(courbe),
          child: child),
    );
  }
}
