import 'dart:async';

import 'package:flutter/material.dart';

import '../../design.dart';
import '../../models/browser_settings.dart';
import '../../models/browser_tab.dart';
import '../../models/library_items.dart';
import '../../models/tile_shortcut.dart';
import '../../models/url_utils.dart';
import '../../state/browser_controller.dart';
import '../navigation.dart';
import '../pages/reader_page.dart';
import 'glass_panel.dart';

class StartPage extends StatefulWidget {
  const StartPage({
    super.key,
    required this.controller,
    required this.tab,
    this.onOpenMenu,
  });

  final BrowserController controller;
  final BrowserTab tab;
  final VoidCallback? onOpenMenu;

  @override
  State<StartPage> createState() => _StartPageState();
}

class _StartPageState extends State<StartPage> {
  final TextEditingController _search = TextEditingController();
  final FocusNode _focus = FocusNode();
  Timer? _ticker;
  DateTime _now = DateTime.now();

  static const List<String> _weekdays = [
    'Пн',
    'Вт',
    'Ср',
    'Чт',
    'Пт',
    'Сб',
    'Вс',
  ];

  static const List<String> _months = [
    'января',
    'февраля',
    'марта',
    'апреля',
    'мая',
    'июня',
    'июля',
    'августа',
    'сентября',
    'октября',
    'ноября',
    'декабря',
  ];

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocusChanged);
    _ticker = Timer.periodic(const Duration(seconds: 20), (_) {
      if (!mounted) return;
      setState(() => _now = DateTime.now());
    });
  }

  void _onFocusChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _focus.removeListener(_onFocusChanged);
    _search.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _submit(String value) async {
    if (value.trim().isEmpty) return;
    _search.clear();
    _focus.unfocus();
    await widget.controller.navigate(value, tab: widget.tab);
  }

  void _open(String url) {
    widget.controller.navigate(url, tab: widget.tab);
  }

  Future<void> _promptAddSite() async {
    final created = await showDialog<TileShortcut>(
      context: context,
      builder: (context) => const _AddSiteDialog(),
    );
    if (created == null) return;
    await widget.controller.addShortcut(
      title: created.title,
      url: created.url,
    );
  }

  String get _clock {
    final h = _now.hour.toString().padLeft(2, '0');
    final m = _now.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  String get _dateLine {
    final weekday = _weekdays[_now.weekday - 1];
    final month = _months[_now.month - 1];
    return '$weekday, ${_now.day} $month';
  }

  @override
  Widget build(BuildContext context) {
    final settings = widget.controller.settings;
    final brightness = Theme.of(context).brightness;
    final scheme = Theme.of(context).colorScheme;
    final muted = ShubkaDesign.onGlass(brightness, alpha: 0.66);
    final bookmarks = widget.controller.bookmarks.take(8).toList();
    final recent = widget.controller.history.take(4).toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final compact = width < 720;
        final columns = width < 520
            ? 3
            : width < 720
                ? 4
                : width < 940
                    ? 5
                    : 6;

        return SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 16 : 36,
            vertical: compact ? 18 : 26,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1120),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.tab.isPrivate)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: GlassPanel(
                        opacity: 0.26,
                        radius: 20,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.visibility_off_rounded,
                              size: 20,
                              color: scheme.primary,
                            ),
                            const SizedBox(width: 10),
                            const Expanded(
                              child: Text(
                                'Приватная вкладка: история не сохраняется',
                                style: TextStyle(fontSize: 13),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  SizedBox(height: compact ? 26 : 46),
                  _ClockHeader(
                    clock: _clock,
                    date: _dateLine,
                    compact: compact,
                    onWeather: () => _open('https://yandex.ru/pogoda'),
                  ),
                  SizedBox(height: compact ? 18 : 26),
                  _SearchPill(
                    text: _search,
                    focus: _focus,
                    compact: compact,
                    focused: _focus.hasFocus,
                    onSubmit: _submit,
                  ),
                  SizedBox(height: compact ? 14 : 18),
                  Center(
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _ActionPill(
                          icon: Icons.visibility_off_rounded,
                          label: 'Приватная вкладка',
                          onTap: () => widget.controller.newTab(isPrivate: true),
                        ),
                        _ActionPill(
                          icon: Icons.auto_stories_rounded,
                          label: 'Библиотека',
                          onTap: () => openLibrary(context, widget.controller),
                        ),
                        _ActionPill(
                          icon: Icons.download_rounded,
                          label: 'Загрузки',
                          onTap: () => openDownloads(context, widget.controller),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: compact ? 22 : 30),
                  if (settings.startPageShortcuts)
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        mainAxisExtent: 98,
                      ),
                      itemCount: widget.controller.shortcuts.length + 1,
                      itemBuilder: (context, index) {
                        final tiles = widget.controller.shortcuts;
                        if (index >= tiles.length) {
                          return _AddTile(onTap: _promptAddSite);
                        }
                        final item = tiles[index];
                        return _ShortcutTile(
                          shortcut: item,
                          onTap: () => _open(item.url),
                          onDelete: () =>
                              widget.controller.removeShortcut(item.id),
                        );
                      },
                    ),
                  if (widget.controller.reading.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    GlassPanel(
                      opacity: settings.glassOpacity,
                      padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
                      child: Column(
                        children: [
                          ListTile(
                            dense: true,
                            leading: const Icon(
                              Icons.auto_stories_rounded,
                              size: 20,
                            ),
                            title: const Text(
                              'Продолжить чтение',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                            trailing: TextButton(
                              onPressed: () =>
                                  openLibrary(context, widget.controller),
                              child: const Text('Все'),
                            ),
                          ),
                          ...widget.controller.reading.take(3).map(
                                (ReadingItem item) => ListTile(
                                  dense: true,
                                  leading: Icon(
                                    item.read
                                        ? Icons.check_circle_outline_rounded
                                        : Icons.menu_book_rounded,
                                    size: 20,
                                    color: muted,
                                  ),
                                  title: Text(
                                    item.title.isEmpty ? item.url : item.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 13.5),
                                  ),
                                  subtitle: Text(
                                    '${item.minutes} мин чтения',
                                    style: TextStyle(fontSize: 11, color: muted),
                                  ),
                                  onTap: () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => ReaderPage(
                                        controller: widget.controller,
                                        item: item,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                        ],
                      ),
                    ),
                  ],
                  if (widget.controller.collections.isNotEmpty ||
                      widget.controller.notes.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    GlassPanel(
                      opacity: settings.glassOpacity,
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.folder_special_rounded, size: 18),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Мои подборки',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                    color: ShubkaDesign.onGlass(
                                      brightness,
                                      alpha: 0.9,
                                    ),
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: () =>
                                    openLibrary(context, widget.controller),
                                child: const Text('Открыть'),
                              ),
                            ],
                          ),
                          if (widget.controller.collections.isNotEmpty)
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: widget.controller.collections
                                  .take(4)
                                  .map(
                                    (LinkCollection collection) => ActionChip(
                                      avatar: const Icon(
                                        Icons.folder_rounded,
                                        size: 16,
                                      ),
                                      label: Text(
                                        '${collection.name} · ${collection.links.length}',
                                        style: const TextStyle(fontSize: 12.5),
                                      ),
                                      onPressed: () => openLibrary(
                                        context,
                                        widget.controller,
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                          if (widget.controller.notes.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            ...widget.controller.sortedNotes.take(2).map(
                                  (Note note) => ListTile(
                                    dense: true,
                                    contentPadding: EdgeInsets.zero,
                                    leading: Icon(
                                      note.pinned
                                          ? Icons.push_pin_rounded
                                          : Icons.sticky_note_2_outlined,
                                      size: 18,
                                      color: muted,
                                    ),
                                    title: Text(
                                      note.title.isEmpty
                                          ? 'Без названия'
                                          : note.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                    subtitle: note.body.isEmpty
                                        ? null
                                        : Text(
                                            note.body,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: muted,
                                            ),
                                          ),
                                    onTap: () =>
                                        openLibrary(context, widget.controller),
                                  ),
                                ),
                          ],
                        ],
                      ),
                    ),
                  ],
                  if (settings.startPageBookmarks && bookmarks.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    GlassPanel(
                      opacity: settings.glassOpacity,
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.star_rounded,
                                size: 18,
                                color: Color(0xFFF5C451),
                              ),
                              const SizedBox(width: 8),
                              const Expanded(
                                child: Text(
                                  'Закладки',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: () =>
                                    openBookmarks(context, widget.controller),
                                child: const Text('Все'),
                              ),
                            ],
                          ),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: bookmarks
                                .map(
                                  (Bookmark item) => ActionChip(
                                    backgroundColor: ShubkaDesign.onGlass(
                                      brightness,
                                      alpha: 0.10,
                                    ),
                                    side: BorderSide(
                                      color: ShubkaDesign.onGlass(
                                        brightness,
                                        alpha: 0.12,
                                      ),
                                    ),
                                    avatar: Icon(
                                      Icons.public_rounded,
                                      size: 16,
                                      color: scheme.primary,
                                    ),
                                    label: ConstrainedBox(
                                      constraints:
                                          const BoxConstraints(maxWidth: 190),
                                      child: Text(
                                        item.title.isEmpty
                                            ? item.url
                                            : item.title,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 12.5),
                                      ),
                                    ),
                                    onPressed: () => _open(item.url),
                                  ),
                                )
                                .toList(),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (settings.startPageRecent && recent.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    GlassPanel(
                      opacity: settings.glassOpacity,
                      padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
                      child: Column(
                        children: [
                          ListTile(
                            dense: true,
                            title: const Text(
                              'Недавно открытые',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                            trailing: TextButton(
                              onPressed: () =>
                                  openHistory(context, widget.controller),
                              child: const Text('История'),
                            ),
                          ),
                          ...recent.map(
                            (HistoryEntry item) => ListTile(
                              dense: true,
                              leading: Icon(
                                Icons.history_rounded,
                                color: ShubkaDesign.onGlass(
                                  brightness,
                                  alpha: 0.5,
                                ),
                              ),
                              title: Text(
                                item.title.isEmpty ? item.url : item.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 13.5),
                              ),
                              subtitle: Text(
                                item.url,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 11, color: muted),
                              ),
                              onTap: () => _open(item.url),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 30),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ClockHeader extends StatelessWidget {
  const _ClockHeader({
    required this.clock,
    required this.date,
    required this.compact,
    required this.onWeather,
  });

  final String clock;
  final String date;
  final bool compact;
  final VoidCallback onWeather;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final scheme = Theme.of(context).colorScheme;
    final onGlass = ShubkaDesign.onGlass(brightness);

    return Column(
      children: [
        Text(
          clock,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: compact ? 54 : 82,
            height: 1,
            fontWeight: FontWeight.w300,
            letterSpacing: -2,
            color: onGlass,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              date,
              style: TextStyle(
                fontSize: compact ? 13.5 : 15,
                color: ShubkaDesign.onGlass(brightness, alpha: 0.78),
              ),
            ),
            const SizedBox(width: 10),
            InkWell(
              onTap: onWeather,
              borderRadius: BorderRadius.circular(20),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                child: Row(
                  children: [
                    Icon(
                      Icons.wb_sunny_rounded,
                      size: 16,
                      color: const Color(0xFFFFC24B).withValues(alpha: 0.95),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Погода',
                      style: TextStyle(
                        fontSize: compact ? 13.5 : 15,
                        color: scheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SearchPill extends StatelessWidget {
  const _SearchPill({
    required this.text,
    required this.focus,
    required this.compact,
    required this.focused,
    required this.onSubmit,
  });

  final TextEditingController text;
  final FocusNode focus;
  final bool compact;
  final bool focused;
  final ValueChanged<String> onSubmit;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final scheme = Theme.of(context).colorScheme;
    final isLight = brightness == Brightness.light;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 860),
        child: Stack(
          alignment: Alignment.center,
          children: [
            IgnorePointer(
              child: Container(
                height: compact ? 84 : 104,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(60),
                  gradient: RadialGradient(
                    colors: [
                      const Color(0xFFA62AFF).withValues(alpha: focused ? 0.45 : 0.30),
                      const Color(0xFFE439B3).withValues(alpha: 0.10),
                      Colors.transparent,
                    ],
                    stops: const [0.0, 0.55, 1.0],
                  ),
                ),
              ),
            ),
            Container(
              height: compact ? 52 : 60,
              decoration: BoxDecoration(
                color: isLight
                    ? Colors.white.withValues(alpha: 0.92)
                    : Colors.white.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: focused
                      ? scheme.primary.withValues(alpha: 0.75)
                      : ShubkaDesign.onGlass(brightness, alpha: 0.16),
                  width: focused ? 1.6 : 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isLight ? 0.10 : 0.32),
                    blurRadius: 26,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
              child: Row(
                children: [
                  const SizedBox(width: 18),
                  Icon(
                    Icons.search_rounded,
                    size: 21,
                    color: ShubkaDesign.onGlass(brightness, alpha: 0.6),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: text,
                      focusNode: focus,
                      textInputAction: TextInputAction.go,
                      onSubmitted: onSubmit,
                      cursorColor: scheme.primary,
                      style: TextStyle(
                        fontSize: compact ? 15 : 16,
                        color: ShubkaDesign.onGlass(brightness),
                      ),
                      decoration: InputDecoration(
                        isDense: true,
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                        hintText: 'Введите запрос или адрес',
                        hintStyle: TextStyle(
                          fontSize: compact ? 15 : 16,
                          color: ShubkaDesign.onGlass(brightness, alpha: 0.45),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Padding(
                    padding: EdgeInsets.only(right: compact ? 6 : 8),
                    child: InkWell(
                      onTap: () => onSubmit(text.text),
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
                        width: compact ? 38 : 44,
                        height: compact ? 38 : 44,
                        decoration: BoxDecoration(
                          gradient: ShubkaDesign.buttonGradient,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.arrow_forward_rounded,
                          size: 20,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionPill extends StatefulWidget {
  const _ActionPill({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  State<_ActionPill> createState() => _ActionPillState();
}

class _ActionPillState extends State<_ActionPill> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(999),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 130),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: ShubkaDesign.onGlass(brightness, alpha: _hover ? 0.16 : 0.09),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: ShubkaDesign.onGlass(brightness, alpha: 0.12),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                widget.icon,
                size: 16,
                color: ShubkaDesign.onGlass(brightness, alpha: 0.8),
              ),
              const SizedBox(width: 7),
              Text(
                widget.label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: ShubkaDesign.onGlass(brightness, alpha: 0.9),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShortcutTile extends StatefulWidget {
  const _ShortcutTile({
    required this.shortcut,
    required this.onTap,
    required this.onDelete,
  });

  final TileShortcut shortcut;
  final VoidCallback onTap;
  final Future<void> Function() onDelete;

  @override
  State<_ShortcutTile> createState() => _ShortcutTileState();
}

class _ShortcutTileState extends State<_ShortcutTile> {
  bool _hover = false;

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удалить плитку?'),
        content: Text('«${widget.shortcut.title}» исчезнет со стартовой страницы.'),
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
      await widget.onDelete();
    }
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final scheme = Theme.of(context).colorScheme;
    final shortcut = widget.shortcut;
    final style = styleForTile(shortcut.url);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onSecondaryTapDown: (_) => _confirmDelete(),
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: BorderRadius.circular(18),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            decoration: BoxDecoration(
              color:
                  ShubkaDesign.onGlass(brightness, alpha: _hover ? 0.15 : 0.09),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: _hover
                    ? scheme.primary.withValues(alpha: 0.55)
                    : ShubkaDesign.onGlass(brightness, alpha: 0.10),
              ),
            ),
            child: Stack(
              children: [
                Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              style.color,
                              style.color.withValues(alpha: 0.72),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(13),
                          boxShadow: [
                            BoxShadow(
                              color: style.color.withValues(alpha: 0.35),
                              blurRadius: 12,
                              offset: const Offset(0, 5),
                            ),
                          ],
                        ),
                        child: Icon(style.icon, size: 21, color: Colors.white),
                      ),
                      const SizedBox(height: 9),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Text(
                          shortcut.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color:
                                ShubkaDesign.onGlass(brightness, alpha: 0.82),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  top: 4,
                  right: 4,
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 120),
                    opacity: _hover ? 1 : 0,
                    child: Tooltip(
                      message: 'Удалить плитку',
                      child: InkWell(
                        onTap: _hover ? _confirmDelete : null,
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.35),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.close_rounded,
                            size: 14,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AddTile extends StatefulWidget {
  const _AddTile({required this.onTap});

  final VoidCallback onTap;

  @override
  State<_AddTile> createState() => _AddTileState();
}

class _AddTileState extends State<_AddTile> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final scheme = Theme.of(context).colorScheme;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(18),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          decoration: BoxDecoration(
            color: ShubkaDesign.onGlass(
              brightness,
              alpha: _hover ? 0.12 : 0.04,
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: _hover
                  ? scheme.primary.withValues(alpha: 0.55)
                  : ShubkaDesign.onGlass(brightness, alpha: 0.16),
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.add_rounded,
                size: 26,
                color: ShubkaDesign.onGlass(brightness, alpha: 0.7),
              ),
              const SizedBox(height: 6),
              Text(
                'Добавить сайт',
                style: TextStyle(
                  fontSize: 11.5,
                  color: ShubkaDesign.onGlass(brightness, alpha: 0.66),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AddSiteDialog extends StatefulWidget {
  const _AddSiteDialog();

  @override
  State<_AddSiteDialog> createState() => _AddSiteDialogState();
}

class _AddSiteDialogState extends State<_AddSiteDialog> {
  final TextEditingController _url = TextEditingController();
  final TextEditingController _title = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _url.dispose();
    _title.dispose();
    super.dispose();
  }

  void _submit() {
    final raw = _url.text.trim();
    if (raw.isEmpty) {
      setState(() => _error = 'Укажите адрес сайта');
      return;
    }
    final url = normalizeInput(raw, SearchEngine.yandex);
    if (!url.startsWith('http://') &&
        !url.startsWith('https://') &&
        !url.startsWith('file:')) {
      setState(() => _error = 'Адрес должен начинаться с http:// или https://');
      return;
    }
    var title = _title.text.trim();
    if (title.isEmpty) {
      final host = hostOf(url);
      title = host.startsWith('www.') ? host.substring(4) : host;
      if (title.isEmpty) title = url;
    }
    Navigator.of(context).pop(
      TileShortcut(
        id: 'tile-${DateTime.now().microsecondsSinceEpoch}',
        title: title,
        url: url,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Новая плитка'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _url,
            autofocus: true,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Адрес',
              hintText: 'example.com',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _title,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            decoration: const InputDecoration(
              labelText: 'Название',
              hintText: 'Необязательно',
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                _error!,
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Отмена'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Добавить'),
        ),
      ],
    );
  }
}
