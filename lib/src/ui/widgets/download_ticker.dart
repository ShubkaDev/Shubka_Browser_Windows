import 'package:flutter/material.dart';

import '../../design.dart';
import '../../models/download_item.dart';
import '../../state/browser_controller.dart';
import 'glass_panel.dart';

/// Кастомный UI загрузчика: активные загрузки с прогрессом и управлением.
class DownloadTicker extends StatefulWidget {
  const DownloadTicker({super.key, required this.controller});

  final BrowserController controller;

  @override
  State<DownloadTicker> createState() => _DownloadTickerState();
}

class _DownloadTickerState extends State<DownloadTicker> {
  BrowserController get controller => widget.controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final active = controller.downloads.where((d) => d.isActive).toList();
        if (active.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: GlassPanel(
            opacity: 0.6,
            radius: ShubkaDesign.rMd,
            padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final item in active) ...[
                  _row(item),
                  if (item != active.last) const Divider(height: 12),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _row(DownloadItem item) {
    final onGlass = ShubkaDesign.onGlass(Theme.of(context).brightness);
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            gradient: ShubkaDesign.buttonGradient,
            borderRadius: BorderRadius.circular(11),
          ),
          child: const Icon(Icons.download_rounded, color: Colors.white, size: 19),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.fileName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
              const SizedBox(height: 4),
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: item.totalBytes > 0 ? item.progress : null,
                      minHeight: 4,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                item.totalBytes > 0
                    ? '${_size(item.receivedBytes)} / ${_size(item.totalBytes)}'
                    : 'Загрузка…',
                style: TextStyle(fontSize: 11, color: onGlass.withValues(alpha: 0.6)),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Отменить',
          icon: const Icon(Icons.close_rounded, size: 20),
          onPressed: () => controller.cancelDownload(item),
        ),
      ],
    );
  }

  String _size(int bytes) {
    if (bytes <= 0) return '0 Б';
    const units = ['Б', 'КБ', 'МБ', 'ГБ'];
    var value = bytes.toDouble();
    var i = 0;
    while (value >= 1024 && i < units.length - 1) {
      value /= 1024;
      i++;
    }
    return i == 0 ? '${value.toStringAsFixed(0)} ${units[i]}' : '${value.toStringAsFixed(1)} ${units[i]}';
  }
}