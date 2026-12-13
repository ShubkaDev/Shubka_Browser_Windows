import 'dart:io';

import 'package:flutter/material.dart';

import '../../design.dart';
import '../../services/window_controls.dart';

/// Кастомные кнопки окна Windows (свернуть / развернуть / закрыть),
/// вписанные в фирменный интерфейс. Показываются только на Windows.
class WindowControlsBar extends StatefulWidget {
  const WindowControlsBar({super.key});

  @override
  State<WindowControlsBar> createState() => _WindowControlsBarState();
}

class _WindowControlsBarState extends State<WindowControlsBar> {
  bool _maximized = false;

  @override
  void initState() {
    super.initState();
    if (Platform.isWindows) {
      _refreshMaxState();
    }
  }

  Future<void> _refreshMaxState() async {
    final max = await WindowControls.isMaximized();
    if (mounted) setState(() => _maximized = max);
  }

  @override
  Widget build(BuildContext context) {
    if (!Platform.isWindows) return const SizedBox.shrink();
    final onGlass = ShubkaDesign.onGlass(Theme.of(context).brightness);
    final hover = ShubkaDesign.onGlass(Theme.of(context).brightness, alpha: 0.1);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _ControlButton(
          icon: Icons.remove_rounded,
          tooltip: 'Свернуть',
          onTap: WindowControls.minimize,
        ),
        _ControlButton(
          icon: _maximized ? Icons.filter_none_rounded : Icons.crop_square_rounded,
          tooltip: _maximized ? 'Восстановить' : 'Развернуть',
          onTap: () async {
            await WindowControls.toggleMaximize();
            _refreshMaxState();
          },
        ),
        _ControlButton(
          icon: Icons.close_rounded,
          tooltip: 'Закрыть',
          hoverColor: const Color(0xFFE81123),
          hoverForeground: Colors.white,
          onTap: WindowControls.close,
        ),
      ],
    );
  }
}

class _ControlButton extends StatefulWidget {
  const _ControlButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.hoverColor,
    this.hoverForeground,
  });

  final IconData icon;
  final String tooltip;
  final Future<void> Function() onTap;
  final Color? hoverColor;
  final Color? hoverForeground;

  @override
  State<_ControlButton> createState() => _ControlButtonState();
}

class _ControlButtonState extends State<_ControlButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final onGlass = ShubkaDesign.onGlass(Theme.of(context).brightness);
    final defaultHover =
        ShubkaDesign.onGlass(Theme.of(context).brightness, alpha: 0.12);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          width: 40,
          height: 34,
          margin: const EdgeInsets.symmetric(horizontal: 2),
          decoration: BoxDecoration(
            color: _hover
                ? (widget.hoverColor ?? defaultHover)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(
            widget.icon,
            size: 17,
            color: _hover && widget.hoverForeground != null
                ? widget.hoverForeground
                : onGlass,
          ),
        ),
      ),
    );
  }
}