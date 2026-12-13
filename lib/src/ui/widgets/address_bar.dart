import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design.dart';
import '../../models/browser_tab.dart';
import '../../models/internal_page.dart';
import '../../models/url_utils.dart';
import '../../state/browser_controller.dart';
import 'glass_panel.dart';

class AddressBar extends StatefulWidget {
  const AddressBar({
    super.key,
    required this.controller,
    this.compact = false,
  });

  final BrowserController controller;
  final bool compact;

  @override
  State<AddressBar> createState() => AddressBarState();
}

class AddressBarState extends State<AddressBar> {
  final TextEditingController _text = TextEditingController();
  final FocusNode _focus = FocusNode();
  String _syncedUrl = '';

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_syncFromController);
    _focus.addListener(() {
      final tab = widget.controller.activeTab;
      final url = tab?.url ?? '';
      if (_focus.hasFocus) {
        _text.value = TextEditingValue(
          text: url,
          selection: TextSelection(baseOffset: 0, extentOffset: url.length),
        );
      } else {
        _syncFromController();
      }
      setState(() {});
    });
    _syncFromController();
  }

  @override
  void didUpdateWidget(covariant AddressBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_syncFromController);
      widget.controller.addListener(_syncFromController);
      _syncFromController();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_syncFromController);
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _syncFromController() {
    final tab = widget.controller.activeTab;
    final url = tab?.url ?? '';
    if (_focus.hasFocus) return;
    final shown = _displayFor(url);
    if (_syncedUrl == shown) return;
    _syncedUrl = shown;
    _text.value = TextEditingValue(
      text: shown,
      selection: TextSelection.collapsed(offset: shown.length),
    );
  }

  /// В спокойном состоянии показываем только домен: путь, параметры и
  /// прочая техническая информация о сайте остаются скрытыми.
  String _displayFor(String url) {
    final internalId = internalIdOfUrl(url);
    if (internalId != null) {
      return internalPageOf(internalId)?.title ?? url;
    }
    final host = hostOf(url);
    if (host.isEmpty) return url;
    return host.startsWith('www.') ? host.substring(4) : host;
  }

  void focusAddress() {
    _focus.requestFocus();
    _text.selection = TextSelection(baseOffset: 0, extentOffset: _text.text.length);
  }

  Future<void> _submit(String value) async {
    final text = value.trim();
    if (text.isEmpty) return;
    _focus.unfocus();
    await widget.controller.navigate(text);
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final tab = controller.activeTab;
    final scheme = Theme.of(context).colorScheme;
    final isLoading = tab?.isLoading ?? false;
    final bookmarked = controller.isBookmarked;
    final textColor = Theme.of(context).brightness == Brightness.light
        ? Colors.black87
        : Colors.white;

    final Widget securityIcon = tab == null || tab.url.isEmpty
        ? Icon(Icons.search_rounded, size: 19, color: textColor.withValues(alpha: 0.5))
        : Icon(
            tab.isSecure ? Icons.lock_rounded : Icons.public_rounded,
            size: 18,
            color: tab.isSecure ? scheme.primary : textColor.withValues(alpha: 0.6),
          );

    return Container(
      height: widget.compact ? 44 : 50,
      decoration: ShubkaDesign.glass(
        brightness: Theme.of(context).brightness,
        opacity: controller.settings.glassOpacity,
        radius: widget.compact ? 22 : 25,
        borderColor: _focus.hasFocus ? scheme.primary : null,
      ),
      child: Row(
        children: [
          const SizedBox(width: 16),
          securityIcon,
          const SizedBox(width: 9),
          Expanded(
            child: TextField(
              controller: _text,
              focusNode: _focus,
              textInputAction: TextInputAction.go,
              keyboardType: TextInputType.url,
              autocorrect: false,
              enableSuggestions: false,
              onSubmitted: _submit,
              cursorColor: scheme.primary,
              style: TextStyle(fontSize: 15, color: textColor),
              decoration: InputDecoration(
                isDense: true,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
                hintText: 'Введите запрос или адрес',
                hintStyle: TextStyle(color: textColor.withValues(alpha: 0.45)),
              ),
            ),
          ),
          if (isLoading)
            IconButton(
              tooltip: 'Остановить',
              visualDensity: VisualDensity.compact,
              iconSize: 19,
              color: textColor,
              onPressed: controller.stopLoading,
              icon: const Icon(Icons.close_rounded),
            )
          else
            IconButton(
              tooltip: 'Обновить',
              visualDensity: VisualDensity.compact,
              iconSize: 19,
              color: textColor,
              onPressed: () {
                if (tab?.url.isEmpty ?? true) {
                  _focus.requestFocus();
                } else {
                  controller.reload();
                }
              },
              icon: const Icon(Icons.refresh_rounded),
            ),
          IconButton(
            tooltip: bookmarked ? 'Убрать из закладок' : 'В закладки',
            visualDensity: VisualDensity.compact,
            iconSize: 19,
            onPressed: controller.toggleBookmark,
            icon: Icon(
              bookmarked ? Icons.star_rounded : Icons.star_border_rounded,
              color: bookmarked ? const Color(0xFFF5C451) : textColor,
            ),
          ),
          const SizedBox(width: 6),
        ],
      ),
    );
  }
}

Future<void> copyToClipboard(BuildContext context, String text, String message) async {
  await Clipboard.setData(ClipboardData(text: text));
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

String tabLabel(BrowserTab tab) {
  final title = tab.title.trim();
  if (title.isNotEmpty) return title;
  final host = hostOf(tab.url);
  return host.isEmpty ? 'Новая вкладка' : host;
}
