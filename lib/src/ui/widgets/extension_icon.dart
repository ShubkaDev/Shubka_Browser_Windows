import 'dart:io';

import 'package:flutter/material.dart';

import '../../services/extensions_service.dart';

/// Иконка расширения: берётся из манифеста установленного расширения,
/// а если её нет — показываем значок пазла.
class ExtensionIcon extends StatelessWidget {
  const ExtensionIcon({
    super.key,
    required this.extension,
    this.size = 18,
  });

  final BrowserExtension extension;
  final double size;

  @override
  Widget build(BuildContext context) {
    final path = extension.iconPath;
    if (path != null && path.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: Image.file(
          File(path),
          width: size,
          height: size,
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => _fallback(context),
        ),
      );
    }
    return _fallback(context);
  }

  Widget _fallback(BuildContext context) {
    return Icon(
      Icons.extension_rounded,
      size: size,
      color: Theme.of(context).colorScheme.primary,
    );
  }
}
