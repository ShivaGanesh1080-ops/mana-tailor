import 'package:material_ui/material_ui.dart';

abstract final class AppColors {
  static const ivory = Color(0xFFFBF3E4);
  static const cloth = Color(0xFFFFFBF2);
  static const maroon = Color(0xFF6E1230);
  static const maroonDark = Color(0xFF4B0A1F);
  static const marigold = Color(0xFFF4A51C);
  static const marigoldDeep = Color(0xFFB86E00);
  static const peacock = Color(0xFF00635F);
  static const overdue = Color(0xFFB3201F);
  static const ink = Color(0xFF2A1712);
  static const inkSoft = Color(0xFF5D463B);
  static const tape = Color(0xFFFFD85E);
}

/// Text sizes: nothing on screen is smaller than [body].
abstract final class Sizes {
  static const double body = 20;
  static const double keyNumber = 40;
  static const double touch = 64;
}

abstract final class AppText {
  static const _display = 'TiroTelugu';
  static const _body = 'AnekTelugu';

  /// The same designs for Hindi and Tamil letters.
  static const _displayOthers = ['TiroHindi', 'TiroTamil'];
  static const bodyOthers = ['AnekHindi', 'AnekTamil'];

  // Generous line heights leave room for Telugu vowel signs above and
  // subscript letters below the line.
  static const display = TextStyle(
    fontFamily: _display,
    fontFamilyFallback: _displayOthers,
    fontSize: 30,
    height: 1.55,
    leadingDistribution: TextLeadingDistribution.even,
    color: AppColors.maroon,
  );
  static const body = TextStyle(
    fontFamily: _body,
    fontFamilyFallback: bodyOthers,
    fontSize: Sizes.body,
    height: 1.5,
    fontWeight: FontWeight.w500,
    color: AppColors.ink,
  );
  static final label = body.copyWith(fontSize: 22, fontWeight: FontWeight.w700);
  static final number = body.copyWith(
    fontSize: Sizes.keyNumber,
    height: 1.3,
    fontWeight: FontWeight.w700,
    color: AppColors.maroon,
  );
}

ThemeData buildTheme() {
  const scheme = ColorScheme.light(
    primary: AppColors.maroon,
    onPrimary: Colors.white,
    secondary: AppColors.marigold,
    onSecondary: AppColors.ink,
    tertiary: AppColors.peacock,
    error: AppColors.overdue,
    surface: AppColors.ivory,
    onSurface: AppColors.ink,
  );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'AnekTelugu',
    fontFamilyFallback: AppText.bodyOthers,
    scaffoldBackgroundColor: AppColors.ivory,
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {TargetPlatform.android: _QuickSlide()},
    ),
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(
      bodyColor: AppColors.ink,
      displayColor: AppColors.maroon,
    ),
  );
}

/// The new page slides in, or simply appears with reduced motion. Fading a
/// whole page would make the phone draw everything twice.
class _QuickSlide extends PageTransitionsBuilder {
  const _QuickSlide();

  static final _in = Tween(
    begin: const Offset(1, 0),
    end: Offset.zero,
  ).chain(CurveTween(curve: Curves.easeOutCubic));

  @override
  Duration get transitionDuration => const Duration(milliseconds: 180);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => MediaQuery.disableAnimationsOf(context)
      ? child
      : SlideTransition(
          position: animation.drive(_in),
          child: RepaintBoundary(child: child),
        );
}
