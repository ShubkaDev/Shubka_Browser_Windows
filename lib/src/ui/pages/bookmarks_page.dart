import 'package:flutter/material.dart';
import '../../design.dart';

import '../../models/library_items.dart';
import '../../models/url_utils.dart';
import '../../state/browser_controller.dart';

class BookmarksPage extends StatefulWidget {
  const BookmarksPage({super.key, required this.controller});

  final BrowserController controller;

  @override
  State<BookmarksPage> createState() => _BookmarksPageState();
}

class _BookmarksPageState extends State<BookmarksPage> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final items = widget.controller.bookmarks.where((Bookmark item) {
          if (_query.isEmpty) return true;
          final query = _query.toLowerCase();
          return item.title.toLowerCase().contains(query) ||
              item.url.toLowerCase().contains(query);
        }).toList();

        return Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            title: const Text('Закладки'),
            actions: [
              IconButton(
                tooltip: _hasActiveUrl ? 'Добавить текущую страницу' : 'Нечего добавлять',
                onPressed: _hasActiveUrl
                    ? () {
                        final tab = widget.controller.activeTab!;
                        widget.controller.addBookmark(tab.url, tab.displayTitle);
                      }
                    : null,
                icon: const Icon(Icons.add_rounded),
              ),
            ],
          ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                child: TextField(
                  onChanged: (value) => setState(() => _query = value.trim()),
                  decoration: const InputDecoration(
                    hintText: 'Поиск по закладкам',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                ),
              ),
              Expanded(
                child: items.isEmpty
                    ? _EmptyState(
                        icon: Icons.star_border_rounded,
                        title: _query.isEmpty ? 'Закладок пока нет' : 'Ничего не найдено',
                        subtitle: _query.isEmpty
                            ? 'Нажмите на звёздочку в адресной строке, чтобы сохранить страницу'
                            : 'Попробуйте изменить запрос',
                      )
                    : ListView.separated(
                        itemCount: items.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final item = items[index];
                          return ListTile(
                            leading: Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: Theme.of(context)
                                    .colorScheme
                                    .primaryContainer
                                    .withValues(alpha: 0.6),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                _initial(item.title, item.url),
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                            title: Text(
                              item.title.isEmpty ? item.url : item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              displayUrl(item.url),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: IconButton(
                              tooltip: 'Удалить',
                              icon: const Icon(Icons.delete_outline_rounded),
                              onPressed: () =>
                                  widget.controller.removeBookmarksByUrl(item.url),
                            ),
                            onTap: () async {
                              await widget.controller.navigate(item.url);
                              if (context.mounted) Navigator.of(context).pop();
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  bool get _hasActiveUrl => (widget.controller.activeTab?.url.isNotEmpty ?? false);

  String _initial(String title, String url) {
    final source = title.trim().isNotEmpty ? title : hostOf(url);
    if (source.isEmpty) return '?';
    return source.characters.first.toUpperCase();
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: scheme.outline),
            const SizedBox(height: 16),
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => _EmptyState(
        icon: icon,
        title: title,
        subtitle: subtitle,
      );
}
