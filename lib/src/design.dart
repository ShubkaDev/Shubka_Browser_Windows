import 'package:flutter/material.dart';

/// Дизайн-система Shubka Browser в стиле референса: фирменный градиент,
/// тёмные «стеклянные» панели, крупные радиусы и мягкие свечения.
class ShubkaDesign {
  ShubkaDesign._();

  static const List<Color> brandColors = [
    Color(0xFF0F208D),
    Color(0xFF5716FF),
    Color(0xFFA62AFF),
    Color(0xFFE439B3),
  ];

  static const LinearGradient brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: brandColors,
  );

  static const LinearGradient buttonGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [Color(0xFF5716FF), Color(0xFFA62AFF), Color(0xFFE439B3)],
  );

  static const Color darkBg = Color(0xFF0B0B14);
  static const Color darkSurface = Color(0xFF16161F);
  static const Color darkSurfaceAlt = Color(0xFF1E1E2A);
  static const Color lightBg = Color(0xFFF6F5FB);
  static const Color textSecondaryDark = Color(0xFFA9A9BD);

  /// Тематический цвет текста поверх стекла: чёрный в светлой теме, белый — в тёмной.
  static Color onGlass(Brightness brightness, {double alpha = 1.0}) {
    final base =
        brightness == Brightness.light ? const Color(0xFF17121F) : Colors.white;
    return base.withValues(alpha: alpha);
  }

  static const double rSm = 12;
  static const double rMd = 18;
  static const double rLg = 26;
  static const double rXl = 34;

  static BorderRadius get brSm => BorderRadius.circular(rSm);
  static BorderRadius get brMd => BorderRadius.circular(rMd);
  static BorderRadius get brLg => BorderRadius.circular(rLg);
  static BorderRadius get brXl => BorderRadius.circular(rXl);

  static List<BoxShadow> glow(Color color) => [
        BoxShadow(
          color: color.withValues(alpha: 0.45),
          blurRadius: 26,
          offset: const Offset(0, 12),
        ),
      ];

  static const BoxShadow cardShadow = BoxShadow(
    color: Color(0x33000000),
    blurRadius: 18,
    offset: Offset(0, 8),
  );

  /// Градиент фона под выбранный стиль.
  static LinearGradient backgroundGradient(String style, Brightness brightness) {
    final light = brightness == Brightness.light;
    switch (style) {
      case 'midnight':
        return LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: light
              ? const [Color(0xFFDDE4FF), Color(0xFFEDE9FF), Color(0xFFF6F5FB)]
              : const [Color(0xFF05060F), Color(0xFF101A45), Color(0xFF1B1150)],
        );
      case 'sunset':
        return LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: light
              ? const [Color(0xFFFFE6D5), Color(0xFFFFD9EC), Color(0xFFF6F5FB)]
              : const [Color(0xFF2A0B3A), Color(0xFF7A1B5C), Color(0xFFE4572E)],
        );
      case 'mono':
        return LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: light
              ? const [Color(0xFFEDEDF2), Color(0xFFF7F7FA), Color(0xFFE8E8F0)]
              : const [Color(0xFF0A0A0D), Color(0xFF17171F), Color(0xFF0D0D12)],
        );
      case 'plain':
        return LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: light
              ? const [Color(0xFFF6F5FB), Color(0xFFF6F5FB)]
              : const [Color(0xFF0B0B14), Color(0xFF0B0B14)],
        );
      case 'aurora':
      default:
        return LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: light
              ? const [Color(0xFFE4DBFF), Color(0xFFF6E9FF), Color(0xFFFFE4F2)]
              : brandColors,
        );
    }
  }

  /// Скруглённая «стеклянная» панель.
  static BoxDecoration glass({
    required Brightness brightness,
    double opacity = 0.28,
    double radius = rLg,
    Color? borderColor,
    bool withShadow = true,
  }) {
    final isLight = brightness == Brightness.light;
    return BoxDecoration(
      color: isLight
          ? Colors.white.withValues(alpha: (opacity + 0.32).clamp(0.0, 0.92))
          : Colors.black.withValues(alpha: opacity),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: borderColor ??
            (isLight
                ? Colors.white.withValues(alpha: 0.75)
                : Colors.white.withValues(alpha: 0.10)),
      ),
      boxShadow: withShadow && !isLight ? const [cardShadow] : null,
    );
  }
}
