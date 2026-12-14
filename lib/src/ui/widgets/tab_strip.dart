import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../design.dart';
import '../../models/internal_page.dart';
import '../../services/window_controls.dart';
import '../../state/browser_controller.dart';
import 'address_bar.dart';

const double _kMaxChipWidth = 240;
const double _kMinChipWidth = 44;
const double _kTitleMinWidth = 112;
const double _kCloseMinWidth = 92;
const double _kGap = 4;
const double _kPlusWidth = 36;
const double _kArrowWidth = 20;

/// Полоса вкладок: при нехватке места вкладки сжимаются вплоть до иконок,
/// а справа появляются стрелки прокрутки, как в Яндекс Браузере.
class TabStrip extends StatefulWidget {
  const TabStrip({super.key, required this.controller});

  final BrowserController controller;

  @override
  State<TabStrip> createState() => _TabStripState();
}

class _TabStripState extends State<TabStrip> {
  final ScrollController _scroll = ScrollController();
  int? _lastActiveIndex;
  double _chipWidth = _kMaxChipWidth;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    if (!_scroll.hasClients) return;
    final delta = event.scrollDelta.dy != 0
        ? event.scrollDelta.dy
        : event.scrollDelta.dx;
    if (delta == 0) return;
    final position = _scroll.position;
    final target = (position.pixels + delta).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (target != position.pixels) {
      _scroll.jumpTo(target);
    }
  }

  void _scrollBy(double direction) {
    if (!_scroll.hasClients) return;
    final position = _scroll.position;
    final step = (_chipWidth + _kGap) * 3 * direction;
    final target = (position.pixels + step).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    _scroll.animateTo(
      target,
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
    );
  }

  void _revealActive() {
    final index = _lastActiveIndex;
    if (index == null || index < 0 || !_scroll.hasClients) return;
    final position = _scroll.position;
    final left = index * (_chipWidth + _kGap);
    final right = left + _chipWidth;
    final viewLeft = position.pixels;
    final viewRight = viewLeft + position.viewportDimension;
    double target = viewLeft;
    if (right > viewRight) target = right - position.viewportDimension;
    if (left < viewLeft) target = left;
    final clamped = target.clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if ((clamped - viewLeft).abs() > 0.5) {
      _scroll.jumpTo(clamped);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final brightness = Theme.of(context).brightness;
    final scheme = Theme.of(context).colorScheme;
    final settings = controller.settings;
    final tabs = controller.tabs;
    final duration = settings.animationsEnabled
        ? const Duration(milliseconds: 160)
        : Duration.zero;

    final activeIndex = controller.activeIndex;
    if (_lastActiveIndex != activeIndex) {
      _lastActiveIndex = activeIndex;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _revealActive();
      });
    }

    return SizedBox(
      height: 40,
      child: Stack(
        children: [
          // Зона перетаскивания занимает всю полосу и лежит под вкладками.
          const Positioned.fill(child: _WindowDragArea()),
          LayoutBuilder(
            builder: (context, constraints) {
              final count = tabs.length;
              final naturalWidth = count == 0
                  ? 0.0
                  : count * _kMaxChipWidth + (count - 1) * _kGap;
              final usableWithoutArrows =
                  (constraints.maxWidth - _kPlusWidth).clamp(0.0, double.infinity);

              double chipWidth = _kMaxChipWidth;
              bool showArrows = false;
              double listWidth = naturalWidth;

              if (naturalWidth > usableWithoutArrows) {
                final usableWithArrows = (usableWithoutArrows - 2 * _kArrowWidth)
                    .clamp(0.0, double.infinity);
                chipWidth = count == 0
                    ? _kMaxChipWidth
                    : ((usableWithArrows - (count - 1) * _kGap) / count)
                        .clamp(_kMinChipWidth, _kMaxChipWidth);
                final contentWidth =
                    count * chipWidth + (count - 1) * _kGap;
                if (contentWidth > usableWithArrows) {
                  showArrows = true;
                  listWidth = usableWithArrows;
                } else {
                  listWidth = contentWidth;
                }
              }
              _chipWidth = chipWidth;

              final list = Listener(
                onPointerSignal: _onPointerSignal,
                child: ListView.separated(
                  controller: _scroll,
                  scrollDirection: Axis.horizontal,
                  physics: const ClampingScrollPhysics(),
                  itemCount: count,
                  separatorBuilder: (_, __) => const SizedBox(width: _kGap),
                  itemBuilder: (context, index) {
                    return _TabChip(
                      controller: controller,
                      index: index,
                      width: chipWidth,
                      isActive: index == activeIndex,
                      duration: duration,
                      scheme: scheme,
                      brightness: brightness,
                    );
                  },
                ),
              );

              return Row(
                children: [
                  SizedBox(width: listWidth, child: list),
                  if (showArrows)
                    AnimatedBuilder(
                      animation: _scroll,
                      builder: (context, _) {
                        final hasClients = _scroll.hasClients;
                        final pixels = hasClients ? _scroll.position.pixels : 0.0;
                        final maxExtent = hasClients
                            ? _scroll.position.maxScrollExtent
                            : 0.0;
                        return Row(
                          children: [
                            _ScrollArrow(
                              icon: Icons.chevron_left_rounded,
                              brightness: brightness,
                              enabled: pixels > 0.5,
                              onTap: () => _scrollBy(-1),
                            ),
                            _ScrollArrow(
                              icon: Icons.chevron_right_rounded,
                              brightness: brightness,
                              enabled: pixels < maxExtent - 0.5,
                              onTap: () => _scrollBy(1),
                            ),
                          ],
                        );
                      },
                    ),
                  const SizedBox(width: 2),
                  Tooltip(
                    message: 'Новая вкладка (Ctrl+T)',
                    child: InkWell(
                      onTap: () => controller.newTab(),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        width: 32,
                        height: 32,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        child: Icon(
                          Icons.add_rounded,
                          size: 19,
                          color: ShubkaDesign.onGlass(brightness, alpha: 0.85),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ScrollArrow extends StatelessWidget {
  const _ScrollArrow({
    required this.icon,
    required this.brightness,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final Brightness brightness;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        onTap: enabled ? onTap : null,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          width: _kArrowWidth,
          height: 32,
          child: Icon(
            icon,
            size: 18,
            color: ShubkaDesign.onGlass(brightness, alpha: enabled ? 0.8 : 0.22),
          ),
        ),
      ),
    );
  }
}

/// Свободная зона справа от вкладок: тянет окно, как заголовок.
class _WindowDragArea extends StatelessWidget {
  const _WindowDragArea();

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.grab,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (event) {
          if (event.buttons != kPrimaryButton) return;
          WindowControls.startDrag();
        },
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _TabChip extends StatefulWidget {
  const _TabChip({
    required this.controller,
    required this.index,
    required this.width,
    required this.isActive,
    required this.duration,
    required this.scheme,
    required this.brightness,
  });

  final BrowserController controller;
  final int index;
  final double width;
  final bool isActive;
  final Duration duration;
  final ColorScheme scheme;
  final Brightness brightness;

  @override
  State<_TabChip> createState() => _TabChipState();
}

class _TabChipState extends State<_TabChip> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final tab = widget.controller.tabs[widget.index];
    final brightness = widget.brightness;
    final active = widget.isActive;
    final width = widget.width;
    final showTitle = width >= _kTitleMinWidth;
    final showClose = width >= _kCloseMinWidth;
    final label = tabLabel(tab);

    final Color background;
    if (active) {
      background = ShubkaDesign.onGlass(brightness, alpha: 0.16);
    } else if (_hover) {
      background = ShubkaDesign.onGlass(brightness, alpha: 0.09);
    } else {
      background = Colors.transparent;
    }

    final icon = Builder(
      builder: (context) {
        final internalId = internalIdOfUrl(tab.url);
        if (internalId != null) {
          return Icon(
            internalPageOf(internalId)!.icon,
            size: 14,
            color: widget.scheme.primary,
          );
        }
        return _TabIcon(
          faviconUrl: tab.faviconUrl,
          isPrivate: tab.isPrivate,
          brightness: brightness,
          scheme: widget.scheme,
        );
      },
    );

    Widget content;
    if (showTitle) {
      content = Row(
        children: [
          icon,
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                color: ShubkaDesign.onGlass(
                  brightness,
                  alpha: active ? 1 : 0.68,
                ),
              ),
            ),
          ),
          const SizedBox(width: 2),
          if (showClose)
            Tooltip(
              message: 'Закрыть вкладку',
              child: InkWell(
                onTap: () => widget.controller.closeTab(widget.index),
                borderRadius: BorderRadius.circular(20),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(
                    Icons.close_rounded,
                    size: 13,
                    color: ShubkaDesign.onGlass(brightness, alpha: 0.55),
                  ),
                ),
              ),
            ),
        ],
      );
    } else {
      // Узкая вкладка: только иконка, крестик появляется при наведении.
      content = Stack(
        alignment: Alignment.center,
        children: [
          icon,
          if (_hover)
            Positioned(
              top: 0,
              right: 0,
              child: GestureDetector(
                onTap: () => widget.controller.closeTab(widget.index),
                behavior: HitTestBehavior.opaque,
                child: Container(
                  width: 16,
                  height: 16,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: ShubkaDesign.onGlass(brightness, alpha: 0.18),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.close_rounded,
                    size: 11,
                    color: ShubkaDesign.onGlass(brightness, alpha: 0.85),
                  ),
                ),
              ),
            ),
        ],
      );
    }

    final chip = MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: () => widget.controller.selectTab(widget.index),
        child: AnimatedContainer(
          duration: widget.duration,
          width: width,
          height: 36,
          padding: showTitle
              ? const EdgeInsets.only(left: 11, right: 4)
              : EdgeInsets.zero,
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: active
                  ? widget.scheme.primary.withValues(alpha: 0.55)
                  : ShubkaDesign.onGlass(brightness, alpha: 0.06),
            ),
          ),
          child: showTitle
              ? content
              : Padding(
                  padding: EdgeInsets.zero,
                  child: Center(child: content),
                ),
        ),
      ),
    );

    return Tooltip(message: label, waitDuration: const Duration(milliseconds: 600), child: chip);
  }
}

class _TabIcon extends StatelessWidget {
  const _TabIcon({
    required this.faviconUrl,
    required this.isPrivate,
    required this.brightness,
    required this.scheme,
  });

  final String? faviconUrl;
  final bool isPrivate;
  final Brightness brightness;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    if (isPrivate) {
      return Icon(Icons.visibility_off_rounded, size: 14, color: scheme.primary);
    }
    final fallback = Icon(
      Icons.public_rounded,
      size: 14,
      color: ShubkaDesign.onGlass(brightness, alpha: 0.5),
    );
    if (faviconUrl == null || faviconUrl!.isEmpty) return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: Image.network(
        faviconUrl!,
        width: 15,
        height: 15,
        errorBuilder: (_, __, ___) => fallback,
      ),
    );
  }
}
