import 'package:flutter/material.dart';

import '../../design.dart';

/// Кастомный экран ошибки загрузки страницы с понятными русскими
/// сообщениями под конкретный тип сбоя.
class ErrorView extends StatelessWidget {
  const ErrorView({
    super.key,
    required this.title,
    required this.description,
    required this.onRetry,
    required this.onHome,
  });

  final String title;
  final String description;
  final Future<void> Function() onRetry;
  final Future<void> Function() onHome;

  _ErrorInfo _resolve() {
    final d = description.toLowerCase();
    bool has(List<String> keys) => keys.any(d.contains);

    if (has(['name_not_resolved', 'err_name'])) {
      return const _ErrorInfo(
        icon: Icons.travel_explore_rounded,
        title: 'Сайт не найден',
        message: 'Проверьте, правильно ли введён адрес. Возможно, домен удалён '
            'или в нём опечатка.',
      );
    }
    if (has(['internet_disconnected', 'network_changed', 'err_internet'])) {
      return const _ErrorInfo(
        icon: Icons.wifi_off_rounded,
        title: 'Нет подключения к интернету',
        message: 'Проверьте Wi-Fi или мобильную сеть и попробуйте снова.',
      );
    }
    if (has(['timed_out', 'err_timeout', 'timeout'])) {
      return const _ErrorInfo(
        icon: Icons.hourglass_bottom_rounded,
        title: 'Сервер не отвечает',
        message: 'Превышено время ожидания. Сайт перегружен или недоступен.',
      );
    }
    if (has(['connection_refused', 'err_connection_refused', 'err_address'])) {
      return const _ErrorInfo(
        icon: Icons.cable_rounded,
        title: 'Не удалось подключиться',
        message: 'Сервер отклонил соединение. Попробуйте позже.',
      );
    }
    if (has(['connection_reset', 'connection_closed', 'err_connection'])) {
      return const _ErrorInfo(
        icon: Icons.sync_problem_rounded,
        title: 'Соединение прервано',
        message: 'Соединение с сайтом было неожиданно закрыто.',
      );
    }
    if (has(['ssl', 'certificate', 'cert', 'handshake'])) {
      return const _ErrorInfo(
        icon: Icons.gpp_maybe_rounded,
        title: 'Небезопасное соединение',
        message: 'Не удалось проверить сертификат сайта. Соединение может быть '
            'не защищено.',
      );
    }
    if (has(['too_many_redirects', 'redirect'])) {
      return const _ErrorInfo(
        icon: Icons.replay_rounded,
        title: 'Слишком много перенаправлений',
        message: 'Сайт зациклил переадресацию. Обычно это ошибка настройки сайта.',
      );
    }
    if (has(['empty_response', 'err_empty'])) {
      return const _ErrorInfo(
        icon: Icons.inbox_rounded,
        title: 'Сайт ничего не вернул',
        message: 'Сервер ответил пустой страницей. Попробуйте обновить позже.',
      );
    }
    if (has(['unsupported', 'err_unsupported'])) {
      return const _ErrorInfo(
        icon: Icons.extension_off_rounded,
        title: 'Неподдерживаемый протокол',
        message: 'Ссылка использует формат, который браузер не может открыть.',
      );
    }
    if (has(['blocked', 'err_blocked'])) {
      return const _ErrorInfo(
        icon: Icons.block_rounded,
        title: 'Запрос заблокирован',
        message: 'Соединение заблокировано. Проверьте настройки сети или '
            'расширения.',
      );
    }
    if (has(['cache_miss', 'err_cache'])) {
      return const _ErrorInfo(
        icon: Icons.sd_storage_rounded,
        title: 'Ошибка кэша',
        message: 'Не удалось получить данные из кэша. Обновите страницу.',
      );
    }
    return _ErrorInfo(
      icon: Icons.cloud_off_rounded,
      title: title.isEmpty ? 'Не удалось открыть страницу' : title,
      message: 'Произошла ошибка при загрузке страницы. Проверьте подключение '
          'и адрес, затем попробуйте снова.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final info = _resolve();
    final brightness = Theme.of(context).brightness;
    final onGlass = ShubkaDesign.onGlass(brightness);
    final scheme = Theme.of(context).colorScheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: ShubkaDesign.backgroundGradient('aurora', brightness),
      ),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 460),
            padding: const EdgeInsets.all(28),
            decoration: ShubkaDesign.glass(brightness: brightness, opacity: 0.3, radius: ShubkaDesign.rXl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    gradient: ShubkaDesign.buttonGradient,
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: ShubkaDesign.glow(const Color(0xFFA62AFF)),
                  ),
                  child: Icon(info.icon, color: Colors.white, size: 46),
                ),
                const SizedBox(height: 22),
                Text(
                  info.title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: onGlass,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  info.message,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.4,
                    color: onGlass.withValues(alpha: 0.7),
                  ),
                ),
                if (description.trim().isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: onGlass.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      description,
                      textAlign: TextAlign.center,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontFamily: 'monospace',
                        color: onGlass.withValues(alpha: 0.5),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => onRetry(),
                        style: FilledButton.styleFrom(
                          backgroundColor: scheme.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        icon: const Icon(Icons.refresh_rounded, size: 20),
                        label: const Text('Повторить'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => onHome(),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: onGlass,
                          side: BorderSide(color: onGlass.withValues(alpha: 0.3)),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        icon: const Icon(Icons.home_rounded, size: 20),
                        label: const Text('На главную'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ErrorInfo {
  const _ErrorInfo({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;
}