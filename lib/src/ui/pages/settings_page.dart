import 'dart:io';

import 'package:flutter/material.dart';

import '../../design.dart';
import '../../models/browser_settings.dart';
import '../../services/system_actions.dart';
import '../../services/vault_service.dart';
import '../../state/browser_controller.dart';
import '../../state/vault_controller.dart';
import '../widgets/glass_panel.dart';
import 'vault_page.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    required this.controller,
    required this.vault,
  });

  final BrowserController controller;
  final VaultController vault;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final TextEditingController _home;
  late final TextEditingController _customUa;

  BrowserController get controller => widget.controller;
  BrowserSettings get settings => controller.settings;
  bool get isAndroid => Platform.isAndroid;

  @override
  void initState() {
    super.initState();
    _home = TextEditingController(text: settings.homePage);
    _customUa = TextEditingController(text: settings.customUserAgent);
  }

  @override
  void dispose() {
    _home.dispose();
    _customUa.dispose();
    super.dispose();
  }

  Future<void> _update(BrowserSettings value) async {
    await controller.updateSettings(value);
    if (!mounted) return;
    setState(() {});
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _clearData() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Очистить данные браузера?'),
        content: const Text(
          'Будут удалены cookie, кэш страниц и история посещений. '
          'Закладки, пароли и загрузки останутся.',
        ),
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
    if (ok == true) {
      await controller.clearBrowsingData(history: true);
      _toast('Данные браузера очищены');
    }
  }

  Future<void> _changeMasterPassword() async {
    final oldController = TextEditingController();
    final newController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Сменить мастер-пароль'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: oldController,
              obscureText: true,
              decoration: const InputDecoration(hintText: 'Текущий пароль'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: newController,
              obscureText: true,
              decoration: const InputDecoration(hintText: 'Новый пароль'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Сменить'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      final ok = await widget.vault.changeMasterPassword(
        oldController.text,
        newController.text,
      );
      _toast(ok ? 'Мастер-пароль обновлён' : 'Не удалось: ${widget.vault.error}');
    }
  }

  Future<void> _deleteVault() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удалить хранилище паролей?'),
        content: const Text(
          'Все сохранённые пароли будут безвозвратно удалены. '
          'Восстановить их невозможно.',
        ),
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
    if (ok == true) {
      await widget.vault.destroyVault();
      _toast('Хранилище удалено');
      if (mounted) setState(() {});
    }
  }

  Future<void> _resetSettings() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Сбросить настройки?'),
        content: const Text('Все параметры вернутся к значениям по умолчанию.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Сбросить'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _update(const BrowserSettings());
      _home.text = '';
      _customUa.text = '';
      _toast('Настройки сброшены');
    }
  }

  Future<void> _setDefaultBrowser() async {
    final opened = await SystemActions.openDefaultAppsSettings();
    if (!opened) {
      _toast('Откройте «Настройки → Приложения → Приложения по умолчанию»');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: Colors.transparent,
          body: Column(
            children: [
              _settingsHeader(context),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 980),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(14, 6, 14, 36),
                      children: [
              _card([
                const SectionHeader('Оформление', icon: Icons.palette_outlined),
                const _Hint('Тема, акцент и плотность интерфейса'),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
                  child: SegmentedButton<ThemeMode>(
                    segments: const [
                      ButtonSegment(value: ThemeMode.system, label: Text('Авто')),
                      ButtonSegment(value: ThemeMode.light, label: Text('Светлая')),
                      ButtonSegment(value: ThemeMode.dark, label: Text('Тёмная')),
                    ],
                    selected: {settings.themeMode},
                    onSelectionChanged: (value) =>
                        _update(settings.copyWith(themeMode: value.first)),
                  ),
                ),
                _tile(
                  icon: Icons.color_lens_outlined,
                  title: 'Акцентный цвет',
                  subtitle: settings.accent.label,
                  onTap: _pickAccent,
                ),
                _tile(
                  icon: Icons.gradient_rounded,
                  title: 'Фон приложения',
                  subtitle: settings.backgroundStyle.label,
                  onTap: _pickBackground,
                ),
                _slider(
                  icon: Icons.blur_on_rounded,
                  title: 'Прозрачность стекла',
                  value: settings.glassOpacity,
                  min: 0.1,
                  max: 0.6,
                  label: '${(settings.glassOpacity * 100).round()}%',
                  onChanged: (value) =>
                      _update(settings.copyWith(glassOpacity: value)),
                ),
                _slider(
                  icon: Icons.format_size_rounded,
                  title: 'Размер текста',
                  value: settings.textScale,
                  min: 0.85,
                  max: 1.3,
                  label: '${(settings.textScale * 100).round()}%',
                  onChanged: (value) =>
                      _update(settings.copyWith(textScale: value)),
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.compress_rounded),
                  title: const Text('Компактный интерфейс'),
                  subtitle: const Text('Меньше отступов в списках'),
                  value: settings.compactDensity,
                  onChanged: (value) =>
                      _update(settings.copyWith(compactDensity: value)),
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.animation_rounded),
                  title: const Text('Анимации'),
                  subtitle: const Text('Плавные переходы и подсветка'),
                  value: settings.animationsEnabled,
                  onChanged: (value) =>
                      _update(settings.copyWith(animationsEnabled: value)),
                ),
              ]),
              _card([
                const SectionHeader('Поиск и домашняя страница', icon: Icons.search_rounded),
                _tile(
                  icon: Icons.travel_explore_rounded,
                  title: 'Поисковая система',
                  subtitle: settings.searchEngine.label,
                  onTap: _pickSearchEngine,
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
                  child: TextField(
                    controller: _home,
                    onSubmitted: (value) =>
                        _update(settings.copyWith(homePage: value.trim())),
                    decoration: InputDecoration(
                      hintText: 'Домашняя страница (пусто — стартовая)',
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.check_rounded),
                        onPressed: () => _update(
                          settings.copyWith(homePage: _home.text.trim()),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ]),
              _card([
                const SectionHeader('Сайты и содержимое', icon: Icons.public_rounded),
                SwitchListTile(
                  secondary: const Icon(Icons.code_rounded),
                  title: const Text('JavaScript'),
                  subtitle: const Text('Без него часть сайтов не работает'),
                  value: settings.javaScriptEnabled,
                  onChanged: (value) =>
                      _update(settings.copyWith(javaScriptEnabled: value)),
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.image_outlined),
                  title: const Text('Загружать изображения'),
                  subtitle: const Text('Экономит трафик, если выключить'),
                  value: settings.imagesEnabled,
                  onChanged: (value) =>
                      _update(settings.copyWith(imagesEnabled: value)),
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.play_circle_outline_rounded),
                  title: const Text('Автовоспроизведение медиа'),
                  subtitle: const Text('Видео и музыка стартуют без нажатия'),
                  value: settings.autoplayAllowed,
                  onChanged: (value) =>
                      _update(settings.copyWith(autoplayAllowed: value)),
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.shield_outlined),
                  title: const Text('Безопасный просмотр'),
                  subtitle: const Text('Предупреждения об опасных сайтах'),
                  value: settings.safeBrowsing,
                  onChanged: (value) =>
                      _update(settings.copyWith(safeBrowsing: value)),
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.cookie_outlined),
                  title: const Text('Сторонние cookie'),
                  subtitle: const Text('Нужны для входа через соцсети'),
                  value: settings.thirdPartyCookies,
                  onChanged: (value) =>
                      _update(settings.copyWith(thirdPartyCookies: value)),
                ),
                _tile(
                  icon: Icons.devices_rounded,
                  title: 'Версия сайта (User-Agent)',
                  subtitle: settings.userAgentMode.label,
                  onTap: _pickUserAgent,
                ),
                if (settings.userAgentMode == UserAgentMode.custom)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
                    child: TextField(
                      controller: _customUa,
                      onSubmitted: (value) =>
                          _update(settings.copyWith(customUserAgent: value)),
                      style: TextStyle(fontSize: 12),
                      decoration: const InputDecoration(
                        hintText: 'Собственная строка User-Agent',
                      ),
                    ),
                  ),
                _slider(
                  icon: Icons.zoom_in_rounded,
                  title: 'Масштаб страниц',
                  value: settings.textZoom,
                  min: 0.8,
                  max: 2.0,
                  label: '${(settings.textZoom * 100).round()}%',
                  onChanged: (value) =>
                      _update(settings.copyWith(textZoom: value)),
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.pinch_rounded),
                  title: const Text('Жесты масштабирования'),
                  subtitle: const Text('Щипок двумя пальцами'),
                  value: settings.zoomControls,
                  onChanged: (value) =>
                      _update(settings.copyWith(zoomControls: value)),
                ),
              ]),
              _card([
                const SectionHeader('Вкладки и поведение', icon: Icons.tab_rounded),
                SwitchListTile(
                  secondary: const Icon(Icons.open_in_new_rounded),
                  title: const Text('Ссылки в новой вкладке'),
                  subtitle: const Text('Открывать target=_blank отдельно'),
                  value: settings.openLinksInNewTab,
                  onChanged: (value) =>
                      _update(settings.copyWith(openLinksInNewTab: value)),
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.restore_rounded),
                  title: const Text('Восстанавливать вкладки'),
                  subtitle: const Text('Открывать прошлые вкладки при запуске'),
                  value: settings.restoreTabs,
                  onChanged: (value) =>
                      _update(settings.copyWith(restoreTabs: value)),
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.exit_to_app_rounded),
                  title: const Text('Спрашивать при выходе'),
                  subtitle: const Text('Подтверждение закрытия браузера'),
                  value: settings.confirmBeforeExit,
                  onChanged: (value) =>
                      _update(settings.copyWith(confirmBeforeExit: value)),
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.view_week_rounded),
                  title: const Text('Полоса вкладок'),
                  subtitle: const Text('Показывать вкладки сверху (Windows)'),
                  value: settings.showTabStrip,
                  onChanged: (value) =>
                      _update(settings.copyWith(showTabStrip: value)),
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.space_bar_rounded),
                  title: const Text('Нижняя панель'),
                  subtitle: const Text('Кнопки навигации снизу (Android)'),
                  value: settings.showBottomBar,
                  onChanged: (value) =>
                      _update(settings.copyWith(showBottomBar: value)),
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.vibration_rounded),
                  title: const Text('Виброотклик'),
                  subtitle: const Text('Короткая вибрация при действиях'),
                  value: settings.hapticFeedback,
                  onChanged: (value) =>
                      _update(settings.copyWith(hapticFeedback: value)),
                ),
              ]),
              _card([
                const SectionHeader('Стартовая страница', icon: Icons.dashboard_rounded),
                SwitchListTile(
                  secondary: const Icon(Icons.grid_view_rounded),
                  title: const Text('Быстрый доступ'),
                  subtitle: const Text('Плитки популярных сайтов'),
                  value: settings.startPageShortcuts,
                  onChanged: (value) =>
                      _update(settings.copyWith(startPageShortcuts: value)),
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.history_rounded),
                  title: const Text('Недавние страницы'),
                  value: settings.startPageRecent,
                  onChanged: (value) =>
                      _update(settings.copyWith(startPageRecent: value)),
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.star_border_rounded),
                  title: const Text('Закладки на стартовой'),
                  value: settings.startPageBookmarks,
                  onChanged: (value) =>
                      _update(settings.copyWith(startPageBookmarks: value)),
                ),
              ]),
              _card([
                const SectionHeader('Приватность и данные', icon: Icons.lock_outline_rounded),
                SwitchListTile(
                  secondary: const Icon(Icons.timeline_rounded),
                  title: const Text('Сохранять историю'),
                  value: settings.saveHistory,
                  onChanged: (value) =>
                      _update(settings.copyWith(saveHistory: value)),
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.cleaning_services_rounded),
                  title: const Text('Очищать кэш при выходе'),
                  value: settings.clearCacheOnExit,
                  onChanged: (value) =>
                      _update(settings.copyWith(clearCacheOnExit: value)),
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.cookie_rounded),
                  title: const Text('Удалять cookie при выходе'),
                  subtitle: const Text('Придётся заново входить на сайты'),
                  value: settings.clearCookiesOnExit,
                  onChanged: (value) =>
                      _update(settings.copyWith(clearCookiesOnExit: value)),
                ),
                _tile(
                  icon: Icons.delete_sweep_rounded,
                  title: 'Очистить данные браузера',
                  subtitle: 'Cookie, кэш и история',
                  danger: true,
                  onTap: _clearData,
                ),
              ]),
              _card([
                const SectionHeader('Пароли', icon: Icons.key_rounded),
                _tile(
                  icon: Icons.lock_rounded,
                  title: 'Хранилище паролей',
                  subtitle: widget.vault.hasVault
                      ? (widget.vault.unlocked ? 'Разблокировано' : 'Заблокировано')
                      : 'Ещё не создано',
                  onTap: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => VaultPage(
                          controller: controller,
                          vault: widget.vault,
                        ),
                      ),
                    );
                    if (mounted) setState(() {});
                  },
                ),
                _tile(
                  icon: Icons.timer_outlined,
                  title: 'Автоблокировка',
                  subtitle: settings.vaultAutoLockMinutes == 0
                      ? 'Никогда'
                      : '${settings.vaultAutoLockMinutes} мин',
                  onTap: _pickAutoLock,
                ),
                _tile(
                  icon: Icons.content_paste_off_rounded,
                  title: 'Очистка буфера обмена',
                  subtitle: settings.vaultClipboardClearSeconds == 0
                      ? 'Не очищать'
                      : 'Через ${settings.vaultClipboardClearSeconds} с',
                  onTap: _pickClipboard,
                ),
                _slider(
                  icon: Icons.casino_rounded,
                  title: 'Длина генерируемых паролей',
                  value: settings.vaultGeneratorLength.toDouble(),
                  min: 8,
                  max: 40,
                  divisions: 32,
                  label: '${settings.vaultGeneratorLength}',
                  onChanged: (value) => _update(
                    settings.copyWith(vaultGeneratorLength: value.round()),
                  ),
                ),
                if (widget.vault.hasVault) ...[
                  _tile(
                    icon: Icons.password_rounded,
                    title: 'Сменить мастер-пароль',
                    onTap: _changeMasterPassword,
                  ),
                  _tile(
                    icon: Icons.delete_forever_rounded,
                    title: 'Удалить хранилище',
                    subtitle: 'Все пароли будут стёрты',
                    danger: true,
                    onTap: _deleteVault,
                  ),
                ],
                _tile(
                  icon: Icons.password_rounded,
                  title: 'Автозаполнение в системе',
                  subtitle: 'Служба готова — назначьте Shubka провайдером автозаполнения',
                  onTap: () async {
                    final opened = await SystemActions.openAutofillSettings();
                    if (!opened) {
                      _toast('Откройте «Настройки → Система → Языки и ввод → '
                          'Автозаполнение»');
                    }
                  },
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
                  child: Text(
                    'Данные шифруются AES-256-GCM ключом из мастер-пароля '
                    '(PBKDF2, 120 000 итераций). Мастер-пароль не хранится.',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: ShubkaDesign.onGlass(Theme.of(context).brightness, alpha: 0.55),
                    ),
                  ),
                ),
              ]),
              _card([
                const SectionHeader('Загрузки', icon: Icons.download_rounded),
                SwitchListTile(
                  secondary: const Icon(Icons.open_in_new_rounded),
                  title: const Text('Открывать после скачивания'),
                  subtitle: const Text('APK сразу запустит установщик'),
                  value: settings.autoOpenDownloads,
                  onChanged: (value) =>
                      _update(settings.copyWith(autoOpenDownloads: value)),
                ),
                _tile(
                  icon: Icons.folder_open_rounded,
                  title: 'Папка загрузок',
                  subtitle: isAndroid
                      ? 'Android/data/ru.shubka.browser/files/ShubkaBrowser'
                      : 'Загрузки/Shubka Browser',
                  onTap: () async {
                    final dir = await controller.downloadsDirectory();
                    _toast(dir.path);
                  },
                ),
              ]),
              _card([
                const SectionHeader('По умолчанию', icon: Icons.star_rounded),
                _tile(
                  icon: Icons.public_rounded,
                  title: 'Браузер по умолчанию',
                  subtitle: isAndroid
                      ? 'Открывать ссылки в Shubka Browser'
                      : 'На Windows: Параметры → Приложения по умолчанию',
                  onTap: _setDefaultBrowser,
                ),
                if (isAndroid)
                  _tile(
                    icon: Icons.install_mobile_rounded,
                    title: 'Установка APK',
                    subtitle: 'Разрешение «Установка неизвестных приложений»',
                    onTap: () {
                      _toast('Скачайте APK в браузере — установщик запустится '
                          'автоматически');
                    },
                  ),
              ]),
              _card([
                const SectionHeader('Дополнительно', icon: Icons.tune_rounded),
                SwitchListTile(
                  secondary: const Icon(Icons.bug_report_outlined),
                  title: const Text('Режим разработчика'),
                  subtitle: const Text('Инспектор WebView (debug)'),
                  value: settings.developerMode,
                  onChanged: (value) =>
                      _update(settings.copyWith(developerMode: value)),
                ),
                ListTile(
                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.asset(
                      'assets/icon/app_icon.png',
                      width: 40,
                      height: 40,
                      fit: BoxFit.cover,
                    ),
                  ),
                  title: const Text('Shubka Browser'),
                  subtitle: const Text('Версия 1.0.0 · пакет ru.shubka.browser'),
                ),
                ListTile(
                  leading: const Icon(Icons.description_outlined),
                  title: const Text('Лицензии открытого кода'),
                  onTap: () => showLicensePage(
                    context: context,
                    applicationName: 'Shubka Browser',
                    applicationVersion: '1.0.0',
                  ),
                ),
              ]),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _settingsHeader(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 4, 10, 2),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Закрыть вкладку',
            visualDensity: VisualDensity.compact,
            onPressed: () => controller.closeActiveTab(),
            icon: const Icon(Icons.close_rounded, size: 20),
          ),
          Icon(Icons.settings_rounded, size: 17, color: scheme.primary),
          const SizedBox(width: 8),
          Text(
            'Настройки',
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              color: ShubkaDesign.onGlass(brightness),
            ),
          ),
          const Spacer(),
          TextButton.icon(
            onPressed: _resetSettings,
            icon: const Icon(Icons.restart_alt_rounded, size: 17),
            label: const Text('Сбросить'),
          ),
        ],
      ),
    );
  }

  Widget _card(List<Widget> children) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassPanel(
        opacity: settings.glassOpacity,
        padding: const EdgeInsets.only(bottom: 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      ),
    );
  }

  Widget _tile({
    required IconData icon,
    required String title,
    String? subtitle,
    VoidCallback? onTap,
    bool danger = false,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      leading: Icon(icon, color: danger ? scheme.error : null),
      title: Text(title, style: TextStyle(color: danger ? scheme.error : null)),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                color: ShubkaDesign.onGlass(Theme.of(context).brightness, alpha: 0.55),
              ),
            ),
      trailing: const Icon(Icons.chevron_right_rounded, size: 20),
      onTap: onTap,
    );
  }

  Widget _slider({
    required IconData icon,
    required String title,
    required double value,
    required double min,
    required double max,
    required String label,
    int? divisions,
    required ValueChanged<double> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: ShubkaDesign.onGlass(Theme.of(context).brightness, alpha: 0.7)),
              const SizedBox(width: 12),
              Expanded(child: Text(title, style: TextStyle(fontSize: 14))),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ],
          ),
          Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            divisions: divisions,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  Future<void> _pickAccent() async {
    final value = await showModalBottomSheet<AccentColor>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => _sheet(
        title: 'Акцентный цвет',
        children: AccentColor.values
            .map(
              (accent) => ListTile(
                leading: CircleAvatar(radius: 12, backgroundColor: accent.seed),
                title: Text(accent.label),
                trailing: accent == settings.accent
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () => Navigator.of(context).pop(accent),
              ),
            )
            .toList(),
      ),
    );
    if (value != null) await _update(settings.copyWith(accent: value));
  }

  Future<void> _pickBackground() async {
    final value = await showModalBottomSheet<BackgroundStyle>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => _sheet(
        title: 'Фон приложения',
        children: BackgroundStyle.values
            .map(
              (style) => ListTile(
                title: Text(style.label),
                subtitle: Text(style.description),
                trailing: style == settings.backgroundStyle
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () => Navigator.of(context).pop(style),
              ),
            )
            .toList(),
      ),
    );
    if (value != null) await _update(settings.copyWith(backgroundStyle: value));
  }

  Future<void> _pickSearchEngine() async {
    final value = await showModalBottomSheet<SearchEngine>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => _sheet(
        title: 'Поисковая система',
        children: SearchEngine.values
            .map(
              (engine) => ListTile(
                title: Text(engine.label),
                trailing: engine == settings.searchEngine
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () => Navigator.of(context).pop(engine),
              ),
            )
            .toList(),
      ),
    );
    if (value != null) await _update(settings.copyWith(searchEngine: value));
  }

  Future<void> _pickUserAgent() async {
    final value = await showModalBottomSheet<UserAgentMode>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => _sheet(
        title: 'Версия сайта (User-Agent)',
        children: UserAgentMode.values
            .map(
              (mode) => ListTile(
                title: Text(mode.label),
                subtitle: Text(mode.description),
                trailing: mode == settings.userAgentMode
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () => Navigator.of(context).pop(mode),
              ),
            )
            .toList(),
      ),
    );
    if (value != null) await _update(settings.copyWith(userAgentMode: value));
  }

  Future<void> _pickAutoLock() async {
    const options = [0, 1, 5, 15, 60];
    final value = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => _sheet(
        title: 'Автоблокировка хранилища',
        children: options
            .map(
              (minutes) => ListTile(
                title: Text(minutes == 0 ? 'Никогда' : '$minutes мин'),
                trailing: minutes == settings.vaultAutoLockMinutes
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () => Navigator.of(context).pop(minutes),
              ),
            )
            .toList(),
      ),
    );
    if (value != null) {
      await _update(settings.copyWith(vaultAutoLockMinutes: value));
      widget.vault.configureAutoLock(value);
    }
  }

  Future<void> _pickClipboard() async {
    const options = [0, 15, 30, 60];
    final value = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => _sheet(
        title: 'Очистка буфера обмена',
        children: options
            .map(
              (seconds) => ListTile(
                title: Text(seconds == 0 ? 'Не очищать' : 'Через $seconds с'),
                trailing: seconds == settings.vaultClipboardClearSeconds
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () => Navigator.of(context).pop(seconds),
              ),
            )
            .toList(),
      ),
    );
    if (value != null) {
      await _update(settings.copyWith(vaultClipboardClearSeconds: value));
    }
  }

  Widget _sheet({required String title, required List<Widget> children}) {
    return GlassPanel(
      opacity: 0.6,
      radius: ShubkaDesign.rXl,
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                title,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, children: children),
              ),
            ),
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 0, 22, 6),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          color: ShubkaDesign.onGlass(Theme.of(context).brightness, alpha: 0.55),
        ),
      ),
    );
  }
}
