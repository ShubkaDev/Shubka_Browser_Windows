import 'package:flutter/material.dart';

import '../../design.dart';
import '../../models/browser_settings.dart';

/// Фон приложения: фирменный градиент со световыми пятнами.
/// Экраны используют прозрачный Scaffold, поэтому фон виден всегда.
class AppBackground extends StatelessWidget {
  const AppBackground({
    super.key,
    required this.style,
    required this.child,
  });

  final BackgroundStyle style;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isLight = brightness == Brightness.light;
    final gradient = ShubkaDesign.backgroundGradient(style.name, brightness);

    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(decoration: BoxDecoration(gradient: gradient)),
        if (style != BackgroundStyle.plain)
          Positioned(
            top: -120,
            right: -80,
            child: _Glow(
              color: isLight
                  ? ShubkaDesign.onGlass(Theme.of(context).brightness, alpha: 0.55)
                  : const Color(0xFFA62AFF).withValues(alpha: 0.35),
              size: 320,
            ),
          ),
        if (style != BackgroundStyle.plain)
          Positioned(
            bottom: -140,
            left: -100,
            child: _Glow(
              color: isLight
                  ? const Color(0xFFFFC6E9).withValues(alpha: 0.5)
                  : const Color(0xFF5716FF).withValues(alpha: 0.35),
              size: 380,
            ),
          ),
        child,
      ],
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [color, color.withValues(alpha: 0)],
          ),
        ),
      ),
    );
  }
}
