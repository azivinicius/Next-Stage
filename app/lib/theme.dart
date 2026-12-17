import 'package:material_ui/material_ui.dart';

// Every colour of the app is here.
abstract final class AppColors {
  static const background = Color(0xFF0B0D0C);
  static const card = Color(0xFF161A18);
  static const raised = Color(0xFF1E2421);
  static const white = Color(0xFFFFFFFF);
  static const muted = Color(0xFFA7B0AA);
  static const disabled = Color(0xFF7C8680);
  static const green = Color(0xFF86FF4A);
  static const orange = Color(0xFFFF9A2E);
  static const blue = Color(0xFF5CC8FF);
  static const pink = Color(0xFFFF4F79);
  static const rose = Color(0xFFFF7AD9);
}

// The soft light around green and orange things.
List<BoxShadow> glow(Color color) => [
  BoxShadow(color: color.withValues(alpha: 0.4), blurRadius: 20),
];

TextStyle numberStyle(double size) => TextStyle(
  fontFamily: 'Barlow Condensed',
  fontWeight: FontWeight.w600,
  fontSize: size,
  height: 1,
);

Color _tabColor(Set<WidgetState> states) =>
    states.contains(WidgetState.selected) ? AppColors.green : AppColors.muted;

final appTheme = ThemeData(
  fontFamily: 'Barlow',
  scaffoldBackgroundColor: AppColors.background,
  colorScheme: const ColorScheme.dark(
    primary: AppColors.green,
    onPrimary: AppColors.background,
    secondary: AppColors.orange,
    onSecondary: AppColors.background,
    error: AppColors.orange,
    onError: AppColors.background,
    surface: AppColors.background,
  ),
  appBarTheme: const AppBarTheme(
    backgroundColor: AppColors.background,
    surfaceTintColor: Colors.transparent,
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      minimumSize: const Size(64, 56),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      textStyle: const TextStyle(
        fontFamily: 'Barlow',
        fontSize: 18,
        fontWeight: FontWeight.w600,
      ),
    ),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      minimumSize: const Size(64, 56),
      side: const BorderSide(color: AppColors.green),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      textStyle: const TextStyle(
        fontFamily: 'Barlow',
        fontSize: 17,
        fontWeight: FontWeight.w600,
      ),
    ),
  ),
  textButtonTheme: TextButtonThemeData(
    style: TextButton.styleFrom(
      textStyle: const TextStyle(
        fontFamily: 'Barlow',
        fontSize: 16,
        fontWeight: FontWeight.w600,
      ),
    ),
  ),
  navigationBarTheme: NavigationBarThemeData(
    backgroundColor: AppColors.card,
    surfaceTintColor: Colors.transparent,
    indicatorColor: Colors.transparent,
    iconTheme: WidgetStateProperty.resolveWith(
      (states) => IconThemeData(color: _tabColor(states)),
    ),
    labelTextStyle: WidgetStateProperty.resolveWith(
      (states) => TextStyle(
        fontFamily: 'Barlow',
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: _tabColor(states),
      ),
    ),
  ),
  popupMenuTheme: const PopupMenuThemeData(color: AppColors.raised),
  bottomSheetTheme: const BottomSheetThemeData(
    backgroundColor: AppColors.raised,
    surfaceTintColor: Colors.transparent,
  ),
  snackBarTheme: const SnackBarThemeData(
    backgroundColor: AppColors.raised,
    contentTextStyle: TextStyle(
      fontFamily: 'Barlow',
      fontSize: 16,
      color: AppColors.white,
    ),
    actionTextColor: AppColors.green,
    behavior: SnackBarBehavior.floating,
  ),
);
