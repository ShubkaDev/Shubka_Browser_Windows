import 'dart:io';

import 'package:flutter/material.dart';
import '../../design.dart';
import 'package:open_filex/open_filex.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/download_item.dart';
import '../../models/url_utils.dart';
import '../../state/browser_controller.dart';
import 'bookmarks_page.dart' show EmptyState;

class DownloadsPage extends StatelessWidget {
  const DownloadsPage({super.key, required this.controller});

  final BrowserController controller;

  Future<void> _openItem(BuildContext context, DownloadItem item) async {
    final file = File(item.path);
    if (!file.existsSync()) {
      _toast(context, 'Файл не найден: ${item.path}');
      return;
    }
    final isApk = item.path.toLowerCase().endsWith('.apk');
    final result = await OpenFilex.open(
      item.path,
      type: isApk ? 'application/vnd.android.package-archive' : null,
    );
    if (result.type != ResultType.done && context.mounted) {
      _toast(context, 'Не удалось открыть файл: ${result.message}');
    }
  }

  void _toast(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _showInfo(BuildContext context, DownloadItem item) async {
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(item.fileName),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _infoRow('Размер', prettySize(item.totalBytes)),
            _infoRow('Статус', _statusLabel(item.status)),
            _infoRow('Начат', formatDateTime(item.createdAt)),
            const SizedBox(height: 8),
            SelectableText(
              item.path,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Закрыть'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.of(context).pop();
              await _openItem(context, item);
            },
            child: const Text('Открыть'),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          SizedBox(
            width: 78,
            child: Text(label, style: TextStyle(fontWeight: FontWeight.w600)),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  String _statusLabel(DownloadStatus status) {
    switch (status) {
      case DownloadStatus.running:
        return 'Скачивается';
      case DownloadStatus.done:
        return 'Готово';
      case DownloadStatus.failed:
        return 'Ошибка';
      case DownloadStatus.canceled:
        return 'Отменено';
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final scheme = Theme.of(context).colorScheme;
        final items = controller.downloads;

        return Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            title: const Text('Загрузки'),
            actions: [
              IconButton(
                tooltip: 'Открыть папку загрузок',
                onPressed: () async {
                  final dir = await controller.downloadsDirectory();
                  if (!context.mounted) return;
                  if (Platform.isWindows) {
                    await Process.run('explorer.exe', [dir.path]);
                  } else {
                    await launchUrl(Uri.file(dir.path));
                  }
                },
                icon: const Icon(Icons.folder_open_rounded),
              ),
              IconButton(
                tooltip: 'Очистить список',
                onPressed: items.isEmpty
                    ? null
                    : () async {
                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (context) => AlertDialog(
                            title: const Text('Удалить все загрузки?'),
                            content: const Text(
                                'Список и скачанные файлы будут удалены с устройства.'),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.of(context).pop(false),
                                child: const Text('Отмена'),
                              ),
                              FilledButton(
                                onPressed: () => Navigator.of(context).pop(true),
                                child: const Text('Удалить'),
                              ),
                            ],
                          ),
                        );
                        if (confirmed == true) {
                          await controller.clearDownloads();
                        }
                      },
                icon: const Icon(Icons.delete_sweep_rounded),
              ),
            ],
          ),
          body: items.isEmpty
              ? const EmptyState(
                  icon: Icons.download_rounded,
                  title: 'Загрузок нет',
                  subtitle: 'Скачанные файлы будут появляться здесь',
                )
              : ListView.separated(
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return ListTile(
                      leading: Icon(
                        item.status == DownloadStatus.done
                            ? Icons.insert_drive_file_rounded
                            : item.status == DownloadStatus.failed
                                ? Icons.error_outline_rounded
                                : Icons.downloading_rounded,
                        color: item.status == DownloadStatus.failed
                            ? scheme.error
                            : scheme.primary,
                      ),
                      title: Text(
                        item.fileName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.status == DownloadStatus.running
                                ? '${prettySize(item.receivedBytes)} из ${prettySize(item.totalBytes)}'
                                : '${prettySize(item.totalBytes)} · ${_statusLabel(item.status)}',
                            style: TextStyle(fontSize: 12),
                          ),
                          if (item.status == DownloadStatus.running) ...[
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: item.totalBytes > 0 ? item.progress : null,
                              ),
                            ),
                          ],
                        ],
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (item.status == DownloadStatus.running)
                            IconButton(
                              tooltip: 'Отменить',
                              icon: const Icon(Icons.close_rounded),
                              onPressed: () => controller.cancelDownload(item),
                            )
                          else
                            IconButton(
                              tooltip: 'Открыть',
                              icon: const Icon(Icons.open_in_new_rounded),
                              onPressed: () => _openItem(context, item),
                            ),
                          IconButton(
                            tooltip: 'Удалить',
                            icon: const Icon(Icons.delete_outline_rounded),
                            onPressed: () => controller.removeDownload(item, deleteFile: true),
                          ),
                        ],
                      ),
                      onTap: () => _showInfo(context, item),
                    );
                  },
                ),
        );
      },
    );
  }
}
