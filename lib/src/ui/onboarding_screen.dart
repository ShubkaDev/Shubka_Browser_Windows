import 'dart:io';

import 'package:flutter/material.dart';

import '../design.dart';
import '../models/browser_settings.dart';
import '../services/system_actions.dart';
import '../state/browser_controller.dart';
import '../state/vault_controller.dart';

/// Онбординг при первом запуске: выбор поисковика, создание хранилища
/// паролей и предложение стать браузером по умолчанию.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    required this.controller,
    required this.vault,
    required this.onDone,
  });

  final BrowserController controller;
  final VaultController vault;
  final VoidCallback onDone;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with SingleTickerProviderStateMixin {
  int _step = 0;
  late final AnimationController _fade;
  late final Animation<double> _opacity;
  SearchEngine? _selectedEngine;
  bool _hasVaultAtStart = false;
  bool _busy = false;
  String? _localError;
  final TextEditingController _vaultPassword = TextEditingController();
  final TextEditingController _vaultConfirm = TextEditingController();

  String get _title => const ['Поисковая система', 'Хранилище паролей', 'Браузер по умолчанию'][_step];
  IconData get _icon => const [
        Icons.search_rounded,
        Icons.shield_rounded,
        Icons.public_rounded,
      ][_step];

  @override
  void initState() {
    super.initState();
    _hasVaultAtStart = widget.vault.hasVault;
    _selectedEngine = widget.controller.settings.searchEngine;
    _fade = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
      value: 1.0,
    );
    _opacity = CurvedAnimation(parent: _fade, curve: Curves.easeOut);
  }

  @override
  void dispose() {
    _fade.dispose();
    super.dispose();
  }

  Future<void> _next() async {
    if (_step == 1 && !_hasVaultAtStart) {
      // шаг создания хранилища: проверяем пароль
      if (_vaultPassword.text.length < 8) {
        setState(() => _localError = 'Минимум 8 символов');
        return;
      }
      if (_vaultPassword.text != _vaultConfirm.text) {
        setState(() => _localError = 'Пароли не совпадают');
        return;
      }
      setState(() => _busy = true);
      final ok = await widget.vault.createVault(_vaultPassword.text);
      setState(() => _busy = false);
      if (!ok || !mounted) return;
    }
    _fade.forward(from: 0);
    setState(() => _localError = null);
    if (_step < 2) {
      setState(() => _step++);
    } else {
      await _finish();
    }
  }

  Future<void> _finish() async {
    await widget.controller.updateSettings(
      widget.controller.settings.copyWith(searchEngine: _selectedEngine),
    );
    await widget.controller.markOnboarded();
    widget.onDone();
  }

  Future<void> _setDefaultBrowser() async {
    final opened = await SystemActions.openDefaultAppsSettings();
    if (!opened) {
      setState(() {
        // на Windows ведём в Параметры → Приложения по умолчанию
      });
    }
    await _finish();
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = Platform.isWindows || Platform.isLinux || Platform.isMacOS;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: ShubkaDesign.brandGradient),
        child: SafeArea(
          child: FadeTransition(
            opacity: _opacity,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 320),
              child: _buildStep(isDesktop),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStep(bool isDesktop) {
    final scheme = Theme.of(context).colorScheme;
    final maxWidth = isDesktop ? 420.0 : 360.0;

    switch (_step) {
      case 0:
        return Center(
          key: const ValueKey('step0'),
          child: _glassCard(
            maxWidth: maxWidth,
            children: [
              _headline(_icon, _title, 'Как будем искать?'),
              const SizedBox(height: 20),
              for (final engine in SearchEngine.values)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _EngineTile(
                    engine: engine,
                    selected: _selectedEngine == engine,
                    onTap: () => setState(() => _selectedEngine = engine),
                  ),
                ),
              const SizedBox(height: 8),
              _primaryButton('Продолжить', onPressed: () {
                if (_selectedEngine != null) _next();
              }),
            ],
          ),
        );
      case 1:
        return Center(
          key: const ValueKey('step1'),
          child: _glassCard(
            maxWidth: maxWidth,
            children: [
              _headline(_icon, _title, 'Зашифруем ваши пароли'),
              const SizedBox(height: 10),
              Text(
                'Все пароли будут зашифрованы AES-256-GCM ключом, который '
                'выводится из этого мастер-пароля. Пароль не сохраняется нигде — '
                'восстановить его невозможно.',
                style: TextStyle(
                  color: ShubkaDesign.onGlass(Theme.of(context).brightness, alpha: 0.75),
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _vaultPassword,
                obscureText: true,
                onChanged: (_) => setState(() => _localError = null),
                style: TextStyle(color: ShubkaDesign.onGlass(Theme.of(context).brightness)),
                decoration: const InputDecoration(
                  labelText: 'Мастер-пароль',
                  prefixIcon: Icon(Icons.lock_rounded),
                  filled: false,
                  border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(18))),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _vaultConfirm,
                obscureText: true,
                onChanged: (_) => setState(() => _localError = null),
                onSubmitted: (_) => _next(),
                style: TextStyle(color: ShubkaDesign.onGlass(Theme.of(context).brightness)),
                decoration: const InputDecoration(
                  labelText: 'Повторите пароль',
                  prefixIcon: Icon(Icons.lock_outline_rounded),
                  filled: false,
                  border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(18))),
                ),
              ),
              if (_localError != null) ...[
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _localError!,
                    style: TextStyle(color: scheme.error),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              _primaryButton(
                _busy ? 'Создаём…' : 'Создать хранилище',
                onPressed: _busy ? null : _next,
              ),
            ],
          ),
        );
      case 2:
      default:
        return Center(
          key: const ValueKey('step2'),
          child: _glassCard(
            maxWidth: maxWidth,
            children: [
              _headline(_icon, _title, 'Сделаем Shubka браузером по умолчанию'),
              const SizedBox(height: 10),
              Text(
                isDesktop
                    ? 'На Windows: выберите настройку вручную в «Параметры → '
                        'Приложения → Приложения по умолчанию».'
                    : 'Разрешите Shubka Browser открывать ссылки по умолчанию — '
                        'сможете, например, смотреть материалы и сайты в этом браузере.',
                style: TextStyle(
                  color: ShubkaDesign.onGlass(Theme.of(context).brightness, alpha: 0.75),
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 22),
              _primaryButton(
                isDesktop ? 'Открыть Параметры Windows' : 'Сделать по умолчанию',
                onPressed: _setDefaultBrowser,
              ),
              const SizedBox(height: 10),
              _secondaryButton('Пропустить', onPressed: () => _finish()),
            ],
          ),
        );
    }
  }

  Widget _headline(IconData icon, String title, String subtitle) {
    return Column(
      children: [
        Container(
          width: 84,
          height: 84,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            boxShadow: ShubkaDesign.glow(const Color(0xFFE439B3)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Image.asset(
            'assets/icon/app_icon.png',
            width: 84,
            height: 84,
            fit: BoxFit.cover,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: Colors.white,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14,
            color: ShubkaDesign.onGlass(Brightness.dark, alpha: 0.7),
          ),
        ),
      ],
    );
  }

  Widget _glassCard({required List<Widget> children, required double maxWidth}) {
    return Container(
      width: maxWidth,
      constraints: const BoxConstraints(maxWidth: 500),
      margin: const EdgeInsets.all(24),
      padding: const EdgeInsets.all(26),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.28),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
        boxShadow: const [
          BoxShadow(color: Color(0x40000000), blurRadius: 30, offset: Offset(0, 14)),
        ],
      ),
      child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: children)),
    );
  }

  Widget _primaryButton(String label, {VoidCallback? onPressed}) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: const Color(0xFF1B0F3A),
          padding: const EdgeInsets.symmetric(vertical: 15),
        ),
        child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
    );
  }

  Widget _secondaryButton(String label, {VoidCallback? onPressed}) {
    return SizedBox(
      width: double.infinity,
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          foregroundColor: Colors.white70,
          padding: const EdgeInsets.symmetric(vertical: 12),
        ),
        child: Text(label),
      ),
    );
  }
}

class _EngineTile extends StatelessWidget {
  const _EngineTile({
    required this.engine,
    required this.selected,
    required this.onTap,
  });

  final SearchEngine engine;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? Colors.white.withValues(alpha: 0.20)
          : Colors.white.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected
                  ? Colors.white
                  : Colors.white.withValues(alpha: 0.20),
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: selected
                      ? Colors.white
                      : Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: Text(
                  engine.label.characters.first.toUpperCase(),
                  style: TextStyle(
                    color: selected ? const Color(0xFF1B0F3A) : Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  engine.label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (selected)
                const Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

