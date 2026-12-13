import 'package:flutter/material.dart';
import '../../design.dart';

import '../../models/library_items.dart';
import '../../models/url_utils.dart';
import '../../state/browser_controller.dart';
import 'bookmarks_page.dart' show EmptyState;

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key, required this.controller});

  final BrowserController controller;

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  String _query = '';

  Future<void> _confirmClear() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Очистить историю?'),
        content: const Text('Все записи о посещённых страницах будут удалены.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Очистить'),
          ),
        ],
      ),
    );
    if (result == true) {
      await widget.controller.clearHistory();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final items = widget.controller.history.where((HistoryEntry item) {
          if (_query.isEmpty) return true;
          final query = _query.toLowerCase();
          return item.title.toLowerCase().contains(query) ||
              item.url.toLowerCase().contains(query);
        }).toList();

        return Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            title: const Text('История'),
            actions: [
              IconButton(
                tooltip: 'Очистить историю',
                onPressed: widget.controller.history.isEmpty ? null : _confirmClear,
                icon: const Icon(Icons.delete_outline_rounded),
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
                    hintText: 'Поиск по истории',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                ),
              ),
              Expanded(
                child: items.isEmpty
                    ? EmptyState(
                        icon: Icons.history_rounded,
                        title: _query.isEmpty ? 'История пуста' : 'Ничего не найдено',
                        subtitle: _query.isEmpty
                            ? 'Посещённые страницы будут появляться здесь'
                            : 'Попробуйте изменить запрос',
                      )
                    : ListView.separated(
                        itemCount: items.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final item = items[index];
                          return ListTile(
                            leading: Icon(
                              item.url.startsWith('https://')
                                  ? Icons.lock_rounded
                                  : Icons.public_rounded,
                              color: Theme.of(context).colorScheme.outline,
                            ),
                            title: Text(
                              item.title.isEmpty ? item.url : item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              '${displayUrl(item.url)} · ${formatDateTime(item.visitedAt)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: IconButton(
                              tooltip: 'Удалить запись',
                              icon: const Icon(Icons.close_rounded, size: 18),
                              onPressed: () =>
                                  widget.controller.deleteHistoryEntry(item),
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
}
