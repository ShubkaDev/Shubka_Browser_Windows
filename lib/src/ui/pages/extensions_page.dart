import 'package:flutter/material.dart';

import '../../design.dart';
import '../../services/extensions_service.dart';
import '../../state/browser_controller.dart';
import '../widgets/extension_icon.dart';
import '../widgets/glass_panel.dart';

class ExtensionsPage extends StatefulWidget {
  const ExtensionsPage({super.key, required this.controller});

  final BrowserController controller;

  @override
  State<ExtensionsPage> createState() => _ExtensionsPageState();
}

class _ExtensionsPageState extends State<ExtensionsPage> {
  final TextEditingController _store = TextEditingController();
  final TextEditingController _folder = TextEditingController();

  List<BrowserExtension> _items = const [];
  bool _loading = true;
  bool _busy = false;
  double _progress = 0;
  String? _error;
  String? _notice;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerChanged);
    _load();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    _store.dispose();
    _folder.dispose();
    super.dispose();
  }

  /// Установка «с сайта магазина» проходит мимо этой страницы — подхватываем
  /// готовый список из контроллера, чтобы расширение сразу появилось.
  void _onControllerChanged() {
    if (!mounted) return;
    final items = widget.controller.installedExtensions;
    if (items.isEmpty) return;
    final same = items.length == _items.length &&
        items.every(
          (item) => _items.any((old) => old.id == item.id),
        );
    if (same) return;
    setState(() {
      _items = items;
      _loading = false;
      _error = null;
    });
  }

  Future<void> _load({int attempt = 0}) async {
    setState(() => _loading = true);
    try {
      final items = await ExtensionsService.list();
      // Держим контроллер в курсе: по его списку рисуются закреплённые иконки.
      await widget.controller.refreshExtensions();
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
        _error = null;
      });
    } catch (error) {
      // Движок WebView2 готов не сразу после запуска: пробуем ещё несколько
      // раз, иначе список выглядит пустым при первой отрисовке страницы.
      if (attempt < 5) {
        await Future<void>.delayed(const Duration(milliseconds: 1200));
        if (!mounted) return;
        return _load(attempt: attempt + 1);
      }
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '$error';
      });
    }
  }

  void _notify(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _installFromStore() async {
    if (_busy) return;
    final input = _store.text.trim();
    if (input.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
      _progress = 0;
    });
    try {
      final name = await widget.controller.installExtensionFromStore(input);
      _store.clear();
      await _load();
      if (!mounted) return;
      setState(() => _notice = 'Установлено: $name');
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _installFromFolder() async {
    if (_busy) return;
    final path = _folder.text.trim();
    if (path.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      final extension = await ExtensionsService.addFromFolder(path);
      _folder.clear();
      await _load();
      if (!mounted) return;
      setState(() => _notice = 'Загружено: ${extension.name}');
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove(BrowserExtension item) async {
    try {
      await ExtensionsService.remove(item.id);
      await _load();
      await widget.controller.refreshExtensions();
      _notify('Расширение удалено');
    } catch (error) {
      _notify('Не удалось удалить: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;

    return Column(
      children: [
        _header(context, brightness),
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 36),
                children: [
                  GlassPanel(
                    opacity: 0.32,
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const _Title(
                          icon: Icons.language_rounded,
                          text: 'Установить из Chrome Web Store',
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Вставьте ссылку на расширение или его ID. Браузер '
                          'скачает .crx, распакует и подключит расширение.',
                          style: TextStyle(
                            fontSize: 12,
                            color: ShubkaDesign.onGlass(brightness, alpha: 0.6),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _store,
                                enabled: !_busy,
                                onSubmitted: (_) => _installFromStore(),
                                decoration: const InputDecoration(
                                  hintText: 'https://chromewebstore.google.com/detail/...',
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            FilledButton(
                              onPressed: _busy ? null : _installFromStore,
                              child: _busy
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Text('Установить'),
                            ),
                          ],
                        ),
                        if (_busy) ...[
                          const SizedBox(height: 10),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: _progress > 0 && _progress < 1
                                  ? _progress
                                  : null,
                              minHeight: 3,
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _folder,
                                enabled: !_busy,
                                onSubmitted: (_) => _installFromFolder(),
                                decoration: const InputDecoration(
                                  hintText: 'Папка с распакованным расширением',
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            OutlinedButton(
                              onPressed: _busy ? null : _installFromFolder,
                              child: const Text('Добавить папку'),
                            ),
                          ],
                        ),
                        if (_notice != null) ...[
                          const SizedBox(height: 10),
                          Text(
                            _notice!,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                        ],
                        if (_error != null) ...[
                          const SizedBox(height: 10),
                          Text(
                            _error!,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  GlassPanel(
                    opacity: 0.28,
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const _Title(
                              icon: Icons.extension_rounded,
                              text: 'Установленные расширения',
                            ),
                            const Spacer(),
                            IconButton(
                              tooltip: 'Обновить список',
                              onPressed: _loading ? null : _load,
                              icon: const Icon(Icons.refresh_rounded, size: 20),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        if (_loading)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 24),
                            child: Center(child: CircularProgressIndicator()),
                          )
                        else if (_items.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 18),
                            child: Text(
                              'Пока пусто. Установите расширение из магазина '
                              'или добавьте папку.',
                              style: TextStyle(
                                fontSize: 13,
                                color:
                                    ShubkaDesign.onGlass(brightness, alpha: 0.6),
                              ),
                            ),
                          )
                        else
                          ..._items.map(
                            (item) => ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: ExtensionIcon(extension: item, size: 26),
                              title: Text(
                                item.name.isEmpty ? item.id : item.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Text(
                                item.id,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11),
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: widget.controller
                                            .isExtensionPinned(item.id)
                                        ? 'Открепить от панели'
                                        : 'Закрепить на панели (до 5)',
                                    onPressed: () async {
                                      await widget.controller
                                          .toggleExtensionPin(item.id);
                                      if (mounted) setState(() {});
                                    },
                                    icon: Icon(
                                      widget.controller
                                              .isExtensionPinned(item.id)
                                          ? Icons.push_pin_rounded
                                          : Icons.push_pin_outlined,
                                      size: 19,
                                      color: widget.controller
                                              .isExtensionPinned(item.id)
                                          ? Theme.of(context).colorScheme.primary
                                          : ShubkaDesign.onGlass(
                                              brightness,
                                              alpha: 0.55,
                                            ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Удалить',
                                    onPressed: () => _remove(item),
                                    icon: const Icon(
                                      Icons.delete_outline_rounded,
                                      size: 20,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Расширения работают как в Chromium: страницы нужно '
                    'перезагрузить после установки. Chrome Web Store не даёт '
                    'ставить расширения одним кликом — браузер скачивает файл '
                    'расширения и распаковывает его сам.',
                    style: TextStyle(
                      fontSize: 12,
                      color: ShubkaDesign.onGlass(brightness, alpha: 0.55),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _header(BuildContext context, Brightness brightness) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 4, 10, 2),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Закрыть вкладку',
            visualDensity: VisualDensity.compact,
            onPressed: () => widget.controller.closeActiveTab(),
            icon: const Icon(Icons.close_rounded, size: 20),
          ),
          Icon(Icons.extension_rounded, size: 17, color: scheme.primary),
          const SizedBox(width: 8),
          Text(
            'Расширения',
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              color: ShubkaDesign.onGlass(brightness),
            ),
          ),
        ],
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(icon, size: 17, color: scheme.primary),
        const SizedBox(width: 8),
        Text(
          text,
          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}
