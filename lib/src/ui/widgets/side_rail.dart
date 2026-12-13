import 'package:flutter/material.dart';

import '../../design.dart';
import '../../state/browser_controller.dart';
import '../../state/vault_controller.dart';
import '../navigation.dart';

/// Вертикальная панель быстрых разделов слева — как в настольных браузерах.
class SideRail extends StatelessWidget {
  const SideRail({
    super.key,
    required this.controller,
    required this.vault,
    required this.onOpenMenu,
  });

  final BrowserController controller;
  final VaultController vault;
  final VoidCallback onOpenMenu;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;

    return Container(
      width: 60,
      decoration: BoxDecoration(
        border: Border(
          right: BorderSide(
            color: ShubkaDesign.onGlass(brightness, alpha: 0.08),
          ),
        ),
      ),
      child: Column(
        children: [
          const SizedBox(height: 12),
          _RailAvatar(onTap: onOpenMenu),
          const SizedBox(height: 14),
          Container(
            width: 26,
            height: 1,
            color: ShubkaDesign.onGlass(brightness, alpha: 0.10),
          ),
          const SizedBox(height: 10),
          _RailButton(
            icon: Icons.add_rounded,
            tooltip: 'Новая вкладка (Ctrl+T)',
            onTap: () => controller.newTab(),
          ),
          _RailButton(
            icon: Icons.star_outline_rounded,
            tooltip: 'Закладки',
            onTap: () => openBookmarks(context, controller),
          ),
          _RailButton(
            icon: Icons.history_rounded,
            tooltip: 'История',
            onTap: () => openHistory(context, controller),
          ),
          _RailButton(
            icon: Icons.download_rounded,
            tooltip: 'Загрузки',
            onTap: () => openDownloads(context, controller),
          ),
          _RailButton(
            icon: Icons.auto_stories_rounded,
            tooltip: 'Библиотека',
            onTap: () => openLibrary(context, controller),
          ),
          _RailButton(
            icon: Icons.extension_rounded,
            tooltip: 'Расширения',
            onTap: () => openExtensions(context, controller),
          ),
          _RailButton(
            icon: Icons.key_rounded,
            tooltip: 'Пароли',
            onTap: () => openVault(context, controller, vault),
          ),
          const Spacer(),
          _RailButton(
            icon: controller.settings.adBlockEnabled
                ? Icons.shield_rounded
                : Icons.shield_outlined,
            tooltip: controller.settings.adBlockEnabled
                ? 'Блокировщик рекламы включён'
                : 'Блокировщик рекламы выключен',
            active: controller.settings.adBlockEnabled,
            onTap: () => controller.updateSettings(
              controller.settings.copyWith(
                adBlockEnabled: !controller.settings.adBlockEnabled,
              ),
            ),
          ),
          _RailButton(
            icon: Icons.settings_rounded,
            tooltip: 'Настройки',
            onTap: () => openSettings(context, controller, vault),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}

class _RailAvatar extends StatelessWidget {
  const _RailAvatar({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Профиль и меню',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            gradient: ShubkaDesign.buttonGradient,
            borderRadius: BorderRadius.circular(13),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFA62AFF).withValues(alpha: 0.35),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Image.asset(
            'assets/icon/app_icon.png',
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const Icon(
              Icons.person_rounded,
              size: 20,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}

class _RailButton extends StatefulWidget {
  const _RailButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool active;

  @override
  State<_RailButton> createState() => _RailButtonState();
}

class _RailButtonState extends State<_RailButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final scheme = Theme.of(context).colorScheme;
    final base = ShubkaDesign.onGlass(
      brightness,
      alpha: widget.active ? 1 : 0.72,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 8),
      child: Tooltip(
        message: widget.tooltip,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hover = true),
          onExit: (_) => setState(() => _hover = false),
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(12),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 130),
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: widget.active
                    ? scheme.primary.withValues(alpha: 0.20)
                    : (_hover
                        ? ShubkaDesign.onGlass(brightness, alpha: 0.10)
                        : Colors.transparent),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                widget.icon,
                size: 20,
                color: widget.active ? scheme.primary : base,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
