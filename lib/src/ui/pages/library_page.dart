import 'package:flutter/material.dart';

import '../../models/library_items.dart';
import '../../models/url_utils.dart';
import '../../state/browser_controller.dart';
import 'bookmarks_page.dart';
import 'reader_page.dart';

/// Библиотека: сохранённые статьи, коллекции ссылок и заметки.
class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key, required this.controller});

  final BrowserController controller;

  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 3, vsync: this);

  BrowserController get controller => widget.controller;

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            title: const Text('Библиотека'),
            bottom: TabBar(
              controller: _tabs,
              tabs: [
                Tab(text: 'Чтение (${controller.reading.length})'),
                Tab(text: 'Коллекции (${controller.collections.length})'),
                Tab(text: 'Заметки (${controller.notes.length})'),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'Сохранить текущую страницу',
                onPressed: _saveCurrent,
                icon: const Icon(Icons.bookmark_add_outlined),
              ),
            ],
          ),
          body: TabBarView(
            controller: _tabs,
            children: [
              _readingTab(context),
              _collectionsTab(context),
              _notesTab(context),
            ],
          ),
        );
      },
    );
  }

  // ------------------------------------------------------------- чтение

  Widget _readingTab(BuildContext context) {
    final items = controller.reading;
    if (items.isEmpty) {
      return const EmptyState(
        icon: Icons.auto_stories_outlined,
        title: 'Сохраните первую статью',
        subtitle: 'Кнопка «Сохранить» в меню браузера вытащит текст страницы '
            'и оставит его читать офлайн',
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: items.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final item = items[index];
        return ListTile(
          leading: CircleAvatar(
            backgroundColor: Theme.of(context).colorScheme.primaryContainer,
            child: Icon(
              item.read ? Icons.check_rounded : Icons.auto_stories_rounded,
              size: 20,
            ),
          ),
          title: Text(
            item.title.isEmpty ? item.url : item.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Text(
            '${item.minutes} мин · ${displayUrl(item.url)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12),
          ),
          trailing: IconButton(
            tooltip: 'Удалить',
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () => controller.removeReading(item),
          ),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => ReaderPage(controller: controller, item: item),
            ),
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------- коллекции

  Widget _collectionsTab(BuildContext context) {
    final items = controller.collections;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: () => _createCollection(context),
                  icon: const Icon(Icons.create_new_folder_outlined),
                  label: const Text('Новая коллекция'),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: items.isEmpty
              ? const EmptyState(
                  icon: Icons.folder_special_outlined,
                  title: 'Коллекций пока нет',
                  subtitle: 'Соберите подборки ссылок: работа, учёба, покупки — '
                      'всё внутри приложения',
                )
              : ListView.separated(
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final collection = items[index];
                    return ListTile(
                      leading: const Icon(Icons.folder_rounded),
                      title: Text(collection.name),
                      subtitle: Text(
                        '${collection.links.length} ссылок · '
                        '${_formatDate(collection.createdAt)}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      trailing: PopupMenuButton<String>(
                        onSelected: (value) async {
                          if (value == 'add') {
                            final added =
                                await controller.addCurrentPageToCollection(collection);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    added
                                        ? 'Страница добавлена в «${collection.name}»'
                                        : 'Нечего добавлять или ссылка уже в коллекции',
                                  ),
                                ),
                              );
                            }
                          } else if (value == 'rename') {
                            if (context.mounted) _renameCollection(context, collection);
                          } else if (value == 'delete') {
                            await controller.deleteCollection(collection);
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'add', child: Text('Добавить текущую страницу')),
                          PopupMenuItem(value: 'rename', child: Text('Переименовать')),
                          PopupMenuItem(value: 'delete', child: Text('Удалить')),
                        ],
                      ),
                      onTap: () => _openCollection(context, collection),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Future<void> _createCollection(BuildContext context) async {
    final name = await _askText(context, 'Новая коллекция', 'Название');
    if (name == null || name.trim().isEmpty) return;
    await controller.createCollection(name);
  }

  Future<void> _renameCollection(BuildContext context, LinkCollection collection) async {
    final name = await _askText(context, 'Переименовать', 'Название', initial: collection.name);
    if (name == null) return;
    await controller.renameCollection(collection, name);
  }

  void _openCollection(BuildContext context, LinkCollection collection) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (sheetContext) {
        return AnimatedBuilder(
          animation: controller,
          builder: (context, _) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            collection.name,
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Добавить текущую страницу',
                          onPressed: () async {
                            final tab = controller.activeTab;
                            if (tab == null || tab.url.isEmpty) return;
                            await controller.addCurrentPageToCollection(collection);
                          },
                          icon: const Icon(Icons.add_link_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    if (collection.links.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 26),
                        child: Text('Пусто — добавьте страницу из браузера'),
                      )
                    else
                      Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: collection.links.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final link = collection.links[index];
                            return ListTile(
                              dense: true,
                              title: Text(
                                link.title.isEmpty ? link.url : link.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Text(
                                displayUrl(link.url),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11),
                              ),
                              trailing: IconButton(
                                icon: const Icon(Icons.close_rounded, size: 18),
                                onPressed: () => controller.removeCollectionLink(collection, link),
                              ),
                              onTap: () async {
                                Navigator.of(sheetContext).pop();
                                await controller.navigate(link.url);
                              },
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // ------------------------------------------------------------- заметки

  Widget _notesTab(BuildContext context) {
    final items = controller.sortedNotes;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: () => _editNote(context, null),
                  icon: const Icon(Icons.note_add_outlined),
                  label: const Text('Новая заметка'),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: items.isEmpty
              ? const EmptyState(
                  icon: Icons.sticky_note_2_outlined,
                  title: 'Заметок пока нет',
                  subtitle: 'Запишите мысль, пароль от сайта или план — '
                      'заметки живут только на устройстве',
                )
              : ListView.separated(
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final note = items[index];
                    return ListTile(
                      leading: Icon(
                        note.pinned ? Icons.push_pin_rounded : Icons.sticky_note_2_rounded,
                        color: note.pinned ? Theme.of(context).colorScheme.primary : null,
                      ),
                      title: Text(
                        note.title.isEmpty ? 'Без названия' : note.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        note.body.isEmpty ? 'Пустая заметка' : note.body,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12),
                      ),
                      trailing: PopupMenuButton<String>(
                        onSelected: (value) {
                          if (value == 'edit') {
                            _editNote(context, note);
                          } else if (value == 'pin') {
                            controller.toggleNotePin(note);
                          } else if (value == 'delete') {
                            controller.deleteNote(note);
                          }
                        },
                        itemBuilder: (_) => [
                          const PopupMenuItem(value: 'edit', child: Text('Изменить')),
                          PopupMenuItem(
                            value: 'pin',
                            child: Text(note.pinned ? 'Открепить' : 'Закрепить'),
                          ),
                          const PopupMenuItem(value: 'delete', child: Text('Удалить')),
                        ],
                      ),
                      onTap: () => _editNote(context, note),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Future<void> _editNote(BuildContext context, Note? note) async {
    final titleController = TextEditingController(text: note?.title ?? '');
    final bodyController = TextEditingController(text: note?.body ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(note == null ? 'Новая заметка' : 'Изменить заметку'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleController,
                decoration: const InputDecoration(labelText: 'Заголовок'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: bodyController,
                minLines: 5,
                maxLines: 10,
                decoration: const InputDecoration(labelText: 'Текст'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Отмена'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Сохранить'),
            ),
          ],
        );
      },
    );
    if (saved != true) return;
    if (note == null) {
      await controller.createNote(
        title: titleController.text,
        body: bodyController.text,
      );
    } else {
      await controller.updateNote(
        note,
        title: titleController.text,
        body: bodyController.text,
      );
    }
  }

  // ---------------------------------------------------------- служебное

  Future<void> _saveCurrent() async {
    final item = await controller.saveCurrentToReading();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          item == null ? 'Не удалось извлечь текст со страницы' : 'Сохранено в «Чтение»',
        ),
      ),
    );
  }

  Future<String?> _askText(
    BuildContext context,
    String title,
    String label, {
    String initial = '',
  }) async {
    final controller = TextEditingController(text: initial);
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(labelText: label),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(controller.text),
            child: const Text('Готово'),
          ),
        ],
      ),
    );
    return result;
  }

  String _formatDate(DateTime value) {
    const months = [
      'янв',
      'фев',
      'мар',
      'апр',
      'мая',
      'июн',
      'июл',
      'авг',
      'сен',
      'окт',
      'ноя',
      'дек',
    ];
    return '${value.day} ${months[value.month - 1]}';
  }
}
