import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design.dart';
import '../../models/vault_entry.dart';
import '../../state/browser_controller.dart';
import '../../state/vault_controller.dart';
import '../widgets/glass_panel.dart';

class VaultPage extends StatefulWidget {
  const VaultPage({
    super.key,
    required this.controller,
    required this.vault,
  });

  final BrowserController controller;
  final VaultController vault;

  @override
  State<VaultPage> createState() => _VaultPageState();
}

class _VaultPageState extends State<VaultPage> {
  final TextEditingController _search = TextEditingController();
  String _query = '';
  bool _showPasswordField = false;

  VaultController get vault => widget.vault;

  @override
  void initState() {
    super.initState();
    vault.configureAutoLock(widget.controller.settings.vaultAutoLockMinutes);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _copy(String value, String label) async {
    await Clipboard.setData(ClipboardData(text: value));
    final seconds = widget.controller.settings.vaultClipboardClearSeconds;
    if (seconds > 0) {
      Future<void>.delayed(Duration(seconds: seconds), () async {
        final current = await Clipboard.getData(Clipboard.kTextPlain);
        if (current?.text == value) {
          await Clipboard.setData(const ClipboardData(text: ''));
        }
      });
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          seconds > 0
              ? '$label скопирован, буфер очистится через $seconds с'
              : '$label скопирован',
        ),
      ),
    );
  }

  Future<void> _openEditor({VaultEntry? entry}) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (context) => _EntryEditor(
        vault: vault,
        entry: entry,
        generatorLength: widget.controller.settings.vaultGeneratorLength,
      ),
    );
    if (saved == true && mounted) setState(() {});
  }

  Future<void> _confirmDelete(VaultEntry entry) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удалить запись?'),
        content: Text('«${entry.title}» будет удалена без возможности отмены.'),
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
    if (ok == true) await vault.deleteEntry(entry);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: vault,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            title: const Text('Пароли'),
            actions: [
              if (vault.unlocked)
                IconButton(
                  tooltip: 'Заблокировать',
                  onPressed: vault.lock,
                  icon: const Icon(Icons.lock_outline_rounded),
                ),
            ],
          ),
          floatingActionButton: vault.unlocked
              ? FloatingActionButton.extended(
                  onPressed: () => _openEditor(),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Запись'),
                )
              : null,
          body: !vault.hasVault
              ? _SetupView(vault: vault)
              : !vault.unlocked
                  ? _UnlockView(vault: vault)
                  : _buildList(),
        );
      },
    );
  }

  Widget _buildList() {
    final items = vault.search(_query);
    final scheme = Theme.of(context).colorScheme;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
          child: GlassPanel(
            opacity: 0.22,
            radius: 20,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: TextField(
              controller: _search,
              onChanged: (value) => setState(() => _query = value),
              style: TextStyle(color: ShubkaDesign.onGlass(Theme.of(context).brightness)),
              decoration: InputDecoration(
                hintText: 'Поиск по паролям',
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                prefixIcon: const Icon(Icons.search_rounded),
              ),
            ),
          ),
        ),
        Expanded(
          child: items.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.key_rounded, size: 56, color: scheme.primary),
                        const SizedBox(height: 14),
                        Text(
                          _query.isEmpty
                              ? 'Пока нет сохранённых паролей'
                              : 'Ничего не найдено',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _query.isEmpty
                              ? 'Добавьте первую запись — она будет зашифрована AES-256-GCM'
                              : 'Попробуйте изменить запрос',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: ShubkaDesign.onGlass(Theme.of(context).brightness, alpha: 0.6),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 96),
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final entry = items[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: GlassPanel(
                        opacity: 0.26,
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 38,
                                  height: 38,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    gradient: ShubkaDesign.buttonGradient,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    _initial(entry),
                                    style: TextStyle(
                                      color: ShubkaDesign.onGlass(Theme.of(context).brightness),
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        entry.title.isEmpty ? entry.url : entry.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 15,
                                        ),
                                      ),
                                      Text(
                                        entry.username.isEmpty
                                            ? (entry.url.isEmpty ? 'без логина' : entry.url)
                                            : entry.username,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: ShubkaDesign.onGlass(Theme.of(context).brightness, alpha: 0.6),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Скопировать логин',
                                  icon: const Icon(Icons.person_outline_rounded, size: 20),
                                  onPressed: entry.username.isEmpty
                                      ? null
                                      : () => _copy(entry.username, 'Логин'),
                                ),
                                IconButton(
                                  tooltip: 'Скопировать пароль',
                                  icon: const Icon(Icons.key_rounded, size: 20),
                                  onPressed: () => _copy(entry.password, 'Пароль'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    _showPasswordField
                                        ? entry.password
                                        : '•' * entry.password.length.clamp(0, 24),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'monospace',
                                      letterSpacing: _showPasswordField ? 0.5 : 2,
                                      color: ShubkaDesign.onGlass(Theme.of(context).brightness, alpha: 0.85),
                                    ),
                                  ),
                                ),
                                IconButton(
                                  tooltip: _showPasswordField ? 'Скрыть' : 'Показать',
                                  icon: Icon(
                                    _showPasswordField
                                        ? Icons.visibility_off_rounded
                                        : Icons.visibility_rounded,
                                    size: 20,
                                  ),
                                  onPressed: () => setState(
                                    () => _showPasswordField = !_showPasswordField,
                                  ),
                                ),
                                if (entry.url.isNotEmpty)
                                  IconButton(
                                    tooltip: 'Открыть сайт',
                                    icon: const Icon(Icons.open_in_new_rounded, size: 20),
                                    onPressed: () async {
                                      await widget.controller.navigate(entry.url);
                                      if (mounted) Navigator.of(context).pop();
                                    },
                                  ),
                                IconButton(
                                  tooltip: 'Изменить',
                                  icon: const Icon(Icons.edit_rounded, size: 20),
                                  onPressed: () => _openEditor(entry: entry),
                                ),
                                IconButton(
                                  tooltip: 'Удалить',
                                  icon: const Icon(Icons.delete_outline_rounded, size: 20),
                                  onPressed: () => _confirmDelete(entry),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  String _initial(VaultEntry entry) {
    final source = entry.title.isNotEmpty ? entry.title : entry.url;
    if (source.isEmpty) return '?';
    return source.characters.first.toUpperCase();
  }
}

class _SetupView extends StatefulWidget {
  const _SetupView({required this.vault});

  final VaultController vault;

  @override
  State<_SetupView> createState() => _SetupViewState();
}

class _SetupViewState extends State<_SetupView> {
  final TextEditingController _password = TextEditingController();
  final TextEditingController _confirm = TextEditingController();
  String? _localError;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final password = _password.text;
    if (password.length < 8) {
      setState(() => _localError = 'Минимум 8 символов');
      return;
    }
    if (password != _confirm.text) {
      setState(() => _localError = 'Пароли не совпадают');
      return;
    }
    setState(() => _localError = null);
    await widget.vault.createVault(password);
    if (mounted) Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final strength = VaultServiceStrength.of(_password.text);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
      children: [
        GlassPanel(
          opacity: 0.26,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.shield_rounded,
                      color: Theme.of(context).colorScheme.primary, size: 26),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Зашифрованное хранилище',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Пароли шифруются AES-256-GCM ключом, который выводится из '
                'мастер-пароля (PBKDF2, 120 000 итераций). Мастер-пароль не '
                'сохраняется нигде — восстановить его невозможно.',
                style: TextStyle(
                  color: ShubkaDesign.onGlass(Theme.of(context).brightness, alpha: 0.7),
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 18),
              TextField(
                controller: _password,
                obscureText: true,
                onChanged: (_) => setState(() {}),
                style: TextStyle(color: ShubkaDesign.onGlass(Theme.of(context).brightness)),
                decoration: const InputDecoration(hintText: 'Мастер-пароль'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _confirm,
                obscureText: true,
                style: TextStyle(color: ShubkaDesign.onGlass(Theme.of(context).brightness)),
                decoration: const InputDecoration(hintText: 'Повторите пароль'),
              ),
              const SizedBox(height: 12),
              _StrengthBar(value: strength),
              if (_localError != null) ...[
                const SizedBox(height: 10),
                Text(
                  _localError!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _create,
                  icon: const Icon(Icons.lock_rounded),
                  label: const Text('Создать хранилище'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _UnlockView extends StatefulWidget {
  const _UnlockView({required this.vault});

  final VaultController vault;

  @override
  State<_UnlockView> createState() => _UnlockViewState();
}

class _UnlockViewState extends State<_UnlockView> {
  final TextEditingController _password = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _unlock() async {
    setState(() => _busy = true);
    await widget.vault.unlock(_password.text);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!widget.vault.unlocked) {
      _password.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: GlassPanel(
          opacity: 0.3,
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 66,
                height: 66,
                decoration: BoxDecoration(
                  gradient: ShubkaDesign.buttonGradient,
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: ShubkaDesign.glow(const Color(0xFFA62AFF)),
                ),
                child: const Icon(Icons.lock_rounded, color: Colors.white, size: 32),
              ),
              const SizedBox(height: 16),
              const Text(
                'Хранилище заблокировано',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                'Введите мастер-пароль',
                style: TextStyle(color: ShubkaDesign.onGlass(Theme.of(context).brightness, alpha: 0.65)),
              ),
              const SizedBox(height: 18),
              TextField(
                controller: _password,
                obscureText: true,
                autofocus: true,
                onSubmitted: (_) => _unlock(),
                style: TextStyle(color: ShubkaDesign.onGlass(Theme.of(context).brightness)),
                decoration: const InputDecoration(hintText: 'Мастер-пароль'),
              ),
              if (widget.vault.error != null) ...[
                const SizedBox(height: 10),
                Text(
                  widget.vault.error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _busy ? null : _unlock,
                  child: _busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Разблокировать'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StrengthBar extends StatelessWidget {
  const _StrengthBar({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    final color = value < 0.4
        ? const Color(0xFFE05A5A)
        : value < 0.7
            ? const Color(0xFFE3A62B)
            : const Color(0xFF3FBF7F);
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: LinearProgressIndicator(
        value: value,
        minHeight: 6,
        color: color,
        backgroundColor: ShubkaDesign.onGlass(Theme.of(context).brightness, alpha: 0.12),
      ),
    );
  }
}

class VaultServiceStrength {
  const VaultServiceStrength._();

  static double of(String password) => VaultStrength.compute(password);
}

class VaultStrength {
  const VaultStrength._();

  static double compute(String password) {
    var score = 0.0;
    if (password.length >= 8) score += 0.25;
    if (password.length >= 12) score += 0.2;
    if (password.length >= 18) score += 0.15;
    if (RegExp(r'[a-z]').hasMatch(password)) score += 0.1;
    if (RegExp(r'[A-Z]').hasMatch(password)) score += 0.1;
    if (RegExp(r'\d').hasMatch(password)) score += 0.1;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(password)) score += 0.1;
    return score.clamp(0.0, 1.0);
  }
}

class _EntryEditor extends StatefulWidget {
  const _EntryEditor({
    required this.vault,
    required this.generatorLength,
    this.entry,
  });

  final VaultController vault;
  final int generatorLength;
  final VaultEntry? entry;

  @override
  State<_EntryEditor> createState() => _EntryEditorState();
}

class _EntryEditorState extends State<_EntryEditor> {
  late final TextEditingController _title;
  late final TextEditingController _url;
  late final TextEditingController _username;
  late final TextEditingController _password;
  late final TextEditingController _notes;

  @override
  void initState() {
    super.initState();
    final entry = widget.entry;
    _title = TextEditingController(text: entry?.title ?? '');
    _url = TextEditingController(text: entry?.url ?? '');
    _username = TextEditingController(text: entry?.username ?? '');
    _password = TextEditingController(text: entry?.password ?? '');
    _notes = TextEditingController(text: entry?.notes ?? '');
  }

  @override
  void dispose() {
    _title.dispose();
    _url.dispose();
    _username.dispose();
    _password.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _generate() {
    _password.text = _generatePassword(widget.generatorLength);
    setState(() {});
  }

  String _generatePassword(int length) {
    const chars =
        'abcdefghijkmnopqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789!@#\$%^&*()-_=+';
    final random = DateTime.now().microsecondsSinceEpoch;
    final buffer = StringBuffer();
    for (var i = 0; i < length; i++) {
      buffer.write(chars[(random >> (i % 20)) % chars.length]);
    }
    return buffer.toString();
  }

  Future<void> _save() async {
    if (_password.text.isEmpty) return;
    final entry = widget.entry;
    if (entry == null) {
      await widget.vault.addEntry(
        VaultEntry(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          title: _title.text.trim(),
          url: _url.text.trim(),
          username: _username.text.trim(),
          password: _password.text,
          notes: _notes.text.trim(),
        ),
      );
    } else {
      entry
        ..title = _title.text.trim()
        ..url = _url.text.trim()
        ..username = _username.text.trim()
        ..password = _password.text
        ..notes = _notes.text.trim();
      await widget.vault.updateEntry(entry);
    }
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 8,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: GlassPanel(
        opacity: 0.42,
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.entry == null ? 'Новая запись' : 'Изменить запись',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _title,
              style: TextStyle(color: ShubkaDesign.onGlass(Theme.of(context).brightness)),
              decoration: const InputDecoration(hintText: 'Название (например, Госуслуги)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _url,
              style: TextStyle(color: ShubkaDesign.onGlass(Theme.of(context).brightness)),
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(hintText: 'Адрес сайта'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _username,
              style: TextStyle(color: ShubkaDesign.onGlass(Theme.of(context).brightness)),
              decoration: const InputDecoration(hintText: 'Логин или e-mail'),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _password,
                    onChanged: (_) => setState(() {}),
                    style: TextStyle(
                      color: ShubkaDesign.onGlass(Theme.of(context).brightness),
                      fontFamily: 'monospace',
                    ),
                    decoration: const InputDecoration(hintText: 'Пароль'),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  tooltip: 'Сгенерировать пароль',
                  onPressed: _generate,
                  icon: const Icon(Icons.casino_rounded),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _StrengthBar(value: VaultStrength.compute(_password.text)),
            const SizedBox(height: 10),
            TextField(
              controller: _notes,
              maxLines: 2,
              style: TextStyle(color: ShubkaDesign.onGlass(Theme.of(context).brightness)),
              decoration: const InputDecoration(hintText: 'Заметка (необязательно)'),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: const Text('Отмена'),
                  ),
                ),
                Expanded(
                  child: FilledButton(
                    onPressed: _save,
                    child: const Text('Сохранить'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
