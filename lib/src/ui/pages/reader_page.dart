import 'package:flutter/material.dart';

import '../../models/library_items.dart';
import '../../state/browser_controller.dart';

/// Режим чтения: собственная типографика приложения для сохранённой статьи.
class ReaderPage extends StatefulWidget {
  const ReaderPage({
    super.key,
    required this.controller,
    required this.item,
  });

  final BrowserController controller;
  final ReadingItem item;

  @override
  State<ReaderPage> createState() => _ReaderPageState();
}

class _ReaderPageState extends State<ReaderPage> {
  double _fontSize = 17;
  bool _serif = false;
  int _theme = 0;

  static const List<List<Color>> _themes = [
    [Color(0xFFF7F5FB), Color(0xFF14121C)],
    [Color(0xFFF6ECD9), Color(0xFF3A2C17)],
    [Color(0xFF14121C), Color(0xFFF1EEF9)],
  ];

  @override
  void initState() {
    super.initState();
    widget.controller.markReadingRead(widget.item);
  }

  List<String> get _paragraphs => widget.item.text
      .split(RegExp(r'\n+'))
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty)
      .toList();

  @override
  Widget build(BuildContext context) {
    final palette = _themes[_theme];
    final background = palette[0];
    final foreground = palette[1];
    final family = _serif ? 'Georgia' : null;

    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: background,
        foregroundColor: foreground,
        title: const Text('Режим чтения'),
        actions: [
          IconButton(
            tooltip: _serif ? 'Рубленый шрифт' : 'С засечками',
            onPressed: () => setState(() => _serif = !_serif),
            icon: const Icon(Icons.text_fields_rounded),
          ),
          IconButton(
            tooltip: 'Тема чтения',
            onPressed: () => setState(() => _theme = (_theme + 1) % _themes.length),
            icon: const Icon(Icons.brightness_6_rounded),
          ),
          IconButton(
            tooltip: 'Открыть в браузере',
            onPressed: () async {
              await widget.controller.navigate(widget.item.url);
              if (mounted) Navigator.of(context).pop();
            },
            icon: const Icon(Icons.public_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 12, 22, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.item.title.isEmpty ? 'Без названия' : widget.item.title,
                    style: TextStyle(
                      fontSize: 26,
                      height: 1.24,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                      color: foreground,
                      fontFamily: family,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    [
                      if (widget.item.byline.isNotEmpty) widget.item.byline,
                      '${widget.item.minutes} мин чтения',
                      _formatDate(widget.item.savedAt),
                    ].join(' · '),
                    style: TextStyle(
                      fontSize: 13,
                      color: foreground.withValues(alpha: 0.6),
                    ),
                  ),
                  const SizedBox(height: 22),
                  ..._paragraphs.map(
                    (paragraph) => Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Text(
                        paragraph,
                        style: TextStyle(
                          fontSize: _fontSize,
                          height: 1.62,
                          color: foreground.withValues(alpha: 0.92),
                          fontFamily: family,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: background,
              border: Border(
                top: BorderSide(color: foreground.withValues(alpha: 0.08)),
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.text_decrease_rounded, size: 20, color: foreground),
                Expanded(
                  child: Slider(
                    value: _fontSize,
                    min: 14,
                    max: 26,
                    divisions: 12,
                    label: '${_fontSize.round()} pt',
                    onChanged: (value) => setState(() => _fontSize = value),
                  ),
                ),
                Icon(Icons.text_increase_rounded, size: 20, color: foreground),
                const SizedBox(width: 8),
                Text(
                  '${_fontSize.round()}',
                  style: TextStyle(fontSize: 13, color: foreground.withValues(alpha: 0.7)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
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
