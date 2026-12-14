import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../design.dart';
import '../../models/internal_page.dart';
import '../../services/window_controls.dart';
import '../../state/browser_controller.dart';
import 'address_bar.dart';

/// РџРѕР»РѕСЃР° РІРєР»Р°РґРѕРє: Р°РєС‚РёРІРЅР°СЏ РІРєР»Р°РґРєР° РїРѕРґСЃРІРµС‡РµРЅР°, СЃРїСЂР°РІР° вЂ” РєРЅРѕРїРєР° РЅРѕРІРѕР№ РІРєР»Р°РґРєРё
/// Рё СЃРІРѕР±РѕРґРЅР°СЏ Р·РѕРЅР°, Р·Р° РєРѕС‚РѕСЂСѓСЋ РїРµСЂРµС‚Р°СЃРєРёРІР°РµС‚СЃСЏ РѕРєРЅРѕ.
class TabStrip extends StatefulWidget {
  const TabStrip({super.key, required this.controller});

  final BrowserController controller;

  @override
  State<TabStrip> createState() => _TabStripState();
}

class _TabStripState extends State<TabStrip> {
  final ScrollController _scroll = ScrollController();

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

    return SizedBox(
      height: 40,
      child: Stack(
        children: [
          // Зона перетаскивания занимает всю полосу и лежит под вкладками:
          // свободное место справа тянет окно, а сами вкладки остаются сверху.
          const Positioned.fill(child: _WindowDragArea()),
          Row(
            children: [
              Flexible(
                child: Listener(
                  onPointerSignal: _onPointerSignal,
                  child: ListView.separated(
                    controller: _scroll,
                    shrinkWrap: true,
                    scrollDirection: Axis.horizontal,
                    itemCount: tabs.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 4),
                    itemBuilder: (context, index) {
                      return _TabChip(
                        controller: controller,
                        index: index,
                        isActive: index == controller.activeIndex,
                        duration: duration,
                        scheme: scheme,
                        brightness: brightness,
                      );
                    },
                  ),
                ),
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
          ),
        ],
      ),
    );
  }
}

/// РЎРІРѕР±РѕРґРЅР°СЏ Р·РѕРЅР° СЃРїСЂР°РІР° РѕС‚ РІРєР»Р°РґРѕРє: С‚СЏРЅРµС‚ РѕРєРЅРѕ, РєР°Рє Р·Р°РіРѕР»РѕРІРѕРє.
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
    required this.isActive,
    required this.duration,
    required this.scheme,
    required this.brightness,
  });

  final BrowserController controller;
  final int index;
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

    final Color background;
    if (active) {
      background = ShubkaDesign.onGlass(brightness, alpha: 0.16);
    } else if (_hover) {
      background = ShubkaDesign.onGlass(brightness, alpha: 0.09);
    } else {
      background = Colors.transparent;
    }

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: () => widget.controller.selectTab(widget.index),
        child: AnimatedContainer(
          duration: widget.duration,
          constraints: const BoxConstraints(minWidth: 150, maxWidth: 240),
          height: 36,
          padding: const EdgeInsets.only(left: 11, right: 4),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: active
                  ? widget.scheme.primary.withValues(alpha: 0.55)
                  : ShubkaDesign.onGlass(brightness, alpha: 0.06),
            ),
          ),
          child: Row(
            children: [
              Builder(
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
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  tabLabel(tab),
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
          ),
        ),
      ),
    );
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
