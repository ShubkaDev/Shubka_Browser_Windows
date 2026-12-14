import 'dart:async';

import 'package:flutter/material.dart';

import 'design.dart';
import 'models/browser_settings.dart';
import 'services/download_notifications.dart';
import 'services/prefs_store.dart';
import 'services/system_actions.dart';
import 'services/vault_service.dart';
import 'state/browser_controller.dart';
import 'state/vault_controller.dart';
import 'theme.dart';
import 'ui/browser_page.dart';
import 'ui/navigation.dart';
import 'ui/onboarding_screen.dart';
import 'ui/widgets/app_background.dart';

class ShubkaApp extends StatefulWidget {
  const ShubkaApp({super.key});

  @override
  State<ShubkaApp> createState() => _ShubkaAppState();
}

class _ShubkaAppState extends State<ShubkaApp> {
  BrowserController? _controller;
  VaultController? _vault;
  Object? _error;
  bool _showOnboarding = false;
  final GlobalKey<NavigatorState> _navKey = GlobalKey<NavigatorState>();
  final GlobalKey<ScaffoldMessengerState> _messengerKey =
      GlobalKey<ScaffoldMessengerState>();

  @override
  void initState() {
    super.initState();
    DownloadNotifications.init();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    try {
      final store = await PrefsStore.open();
      final controller = BrowserController(store);
      await controller.init();
      BrowserController.onUserMessage = (message) {
        _messengerKey.currentState?.showSnackBar(
          SnackBar(content: Text(message)),
        );
      };
      SystemActions.init();
      SystemActions.onOpenUrl = (url) => unawaited(controller.navigate(url));
      final launchUrl = await SystemActions.takeLaunchUrl();
      if (launchUrl != null && launchUrl.isNotEmpty) {
        await controller.navigate(launchUrl);
      }
      final vault = VaultController(VaultService(store));
      vault.configureAutoLock(controller.settings.vaultAutoLockMinutes);
      DownloadNotifications.onOpenDownloads = () {
        final ctx = _navKey.currentContext;
        if (ctx == null || _showOnboarding) return;
        openDownloads(ctx, controller);
      };
      if (!mounted) return;
      setState(() {
        _controller = controller;
        _vault = vault;
        _showOnboarding = !store.isOnboarded;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;

    if (controller == null) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Shubka Browser',
        theme: buildShubkaTheme(Brightness.light, AccentColor.violet),
        darkTheme: buildShubkaTheme(Brightness.dark, AccentColor.violet),
        home: _SplashScreen(error: _error),
      );
    }

    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final settings = controller.settings;

        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'Shubka Browser',
          navigatorKey: _navKey,
          scaffoldMessengerKey: _messengerKey,
          theme: buildShubkaTheme(Brightness.light, settings.accent),
          darkTheme: buildShubkaTheme(Brightness.dark, settings.accent),
          themeMode: settings.themeMode,
          builder: (context, child) {
            final scaled = MediaQuery.textScalerOf(context)
                .clamp(minScaleFactor: settings.textScale, maxScaleFactor: settings.textScale);
            return MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: scaled),
              child: AppBackground(
                style: settings.backgroundStyle,
                child: child ?? const SizedBox.shrink(),
              ),
            );
          },
          home: _showOnboarding
              ? OnboardingScreen(
                  controller: controller,
                  vault: _vault!,
                  onDone: () {
                    setState(() => _showOnboarding = false);
                  },
                )
              : BrowserPage(controller: controller, vault: _vault!),
        );
      },
    );
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen({this.error});

  final Object? error;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: ShubkaDesign.brandGradient),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
                  boxShadow: ShubkaDesign.glow(const Color(0xFFA62AFF)),
                ),
                clipBehavior: Clip.antiAlias,
                child: Image.asset(
                  'assets/icon/app_icon.png',
                  width: 96,
                  height: 96,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(height: 22),
              const Text(
                'Shubka Browser',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 26),
              if (error == null)
                const SizedBox(
                  width: 26,
                  height: 26,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: Colors.white,
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Text(
                    'Не удалось запустить браузер: $error',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: scheme.error),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
