import 'package:flutter/material.dart';

import '../state/browser_controller.dart';
import '../state/vault_controller.dart';

/// Разделы браузера открываются вкладками внутри окна. Повторное нажатие
/// переключает на уже открытую вкладку.
Future<void> openBookmarks(BuildContext context, BrowserController controller) async {
  controller.openInternalPage('bookmarks');
}

Future<void> openHistory(BuildContext context, BrowserController controller) async {
  controller.openInternalPage('history');
}

Future<void> openDownloads(BuildContext context, BrowserController controller) async {
  controller.openInternalPage('downloads');
}

Future<void> openSettings(
  BuildContext context,
  BrowserController controller,
  VaultController vault,
) async {
  controller.openInternalPage('settings');
}

Future<void> openVault(
  BuildContext context,
  BrowserController controller,
  VaultController vault,
) async {
  controller.openInternalPage('passwords');
}

Future<void> openTabs(BuildContext context, BrowserController controller) async {
  controller.openInternalPage('tabs');
}

Future<void> openExtensions(BuildContext context, BrowserController controller) async {
  controller.openInternalPage('extensions');
}

Future<void> openLibrary(BuildContext context, BrowserController controller) async {
  controller.openInternalPage('library');
}
