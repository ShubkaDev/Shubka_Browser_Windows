import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

class BrowserExtension {
  const BrowserExtension({
    required this.id,
    required this.name,
    required this.enabled,
    this.iconPath,
    this.popupPath,
    this.folderPath,
  });

  final String id;
  final String name;
  final bool enabled;

  /// Полный путь к иконке из манифеста (если она есть в архиве).
  final String? iconPath;

  /// Страница расширения (popup/options) относительно его папки.
  final String? popupPath;

  /// Папка с распакованным расширением на диске.
  final String? folderPath;

  factory BrowserExtension.fromMap(Map<dynamic, dynamic> map) {
    return BrowserExtension(
      id: map['id'] as String? ?? '',
      name: map['name'] as String? ?? '',
      enabled: map['enabled'] as bool? ?? true,
      iconPath: map['iconPath'] as String?,
      popupPath: map['popupPath'] as String?,
      folderPath: map['folderPath'] as String?,
    );
  }

  BrowserExtension copyWith({
    String? iconPath,
    String? popupPath,
    String? folderPath,
  }) {
    return BrowserExtension(
      id: id,
      name: name,
      enabled: enabled,
      iconPath: iconPath ?? this.iconPath,
      popupPath: popupPath ?? this.popupPath,
      folderPath: folderPath ?? this.folderPath,
    );
  }
}

/// РЈРїСЂР°РІР»РµРЅРёРµ СЂР°СЃС€РёСЂРµРЅРёСЏРјРё WebView2: СЃРїРёСЃРѕРє, РґРѕР±Р°РІР»РµРЅРёРµ РёР· РїР°РїРєРё Рё
/// СѓСЃС‚Р°РЅРѕРІРєР° РёР· Chrome Web Store (СЃРєР°С‡РёРІР°РµРј .crx Рё СЂР°СЃРїР°РєРѕРІС‹РІР°РµРј Р»РѕРєР°Р»СЊРЅРѕ).
class ExtensionsService {
  static const MethodChannel _channel =
      MethodChannel('ru.shubka.browser/extensions');

  static const String _chromeUserAgent =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36';

  static Future<List<BrowserExtension>> list() async {
    final raw = await _channel.invokeMethod<List<dynamic>>('list') ?? const [];
    final items = raw
        .whereType<Map<dynamic, dynamic>>()
        .map(BrowserExtension.fromMap)
        .toList();
    final root = await _extensionsDirectory();
    return items.map((item) => _withManifestInfo(item, root)).toList();
  }

  static BrowserExtension _withManifestInfo(
    BrowserExtension extension,
    Directory root,
  ) {
    var dir = Directory(
      '${root.path}${Platform.pathSeparator}${extension.id}',
    );
    if (!dir.existsSync()) {
      // Старые установки названы id из магазина: находим папку по имени
      // расширения и переименовываем под id, который выдал WebView2.
      final found = _findFolderByName(root, extension.name);
      if (found == null) return extension;
      final target = Directory(
        '${root.path}${Platform.pathSeparator}${extension.id}',
      );
      try {
        found.renameSync(target.path);
        dir = target;
      } catch (_) {
        dir = found;
      }
    }
    final manifest = _readManifest(dir);
    if (manifest == null) return extension;
    return extension.copyWith(
      iconPath: _iconFromManifest(dir, manifest),
      popupPath: _popupFromManifest(manifest),
      folderPath: dir.path,
    );
  }

  static Directory? _findFolderByName(Directory root, String name) {
    if (name.isEmpty) return null;
    for (final entity in root.listSync().whereType<Directory>()) {
      final manifest = _readManifest(entity);
      if (manifest == null) continue;
      if ('${manifest['name'] ?? ''}'.trim() == name.trim()) return entity;
    }
    return null;
  }

  static Map<String, dynamic>? _readManifest(Directory dir) {
    final file = File('${dir.path}${Platform.pathSeparator}manifest.json');
    if (!file.existsSync()) return null;
    try {
      final decoded = jsonDecode(file.readAsStringSync());
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  static String? _iconFromManifest(
    Directory dir,
    Map<String, dynamic> manifest,
  ) {
    final candidates = <String>[];
    final icons = manifest['icons'];
    if (icons is Map) {
      final entries = icons.entries.toList()
        ..sort((a, b) => (int.tryParse('${a.key}') ?? 0)
            .compareTo(int.tryParse('${b.key}') ?? 0));
      for (final entry in entries.reversed) {
        final value = entry.value;
        if (value is String) candidates.add(value);
      }
    }
    final action = manifest['action'] ?? manifest['browser_action'];
    if (action is Map) {
      final icon = action['default_icon'];
      if (icon is String) {
        candidates.add(icon);
      } else if (icon is Map) {
        for (final value in icon.values) {
          if (value is String) candidates.add(value);
        }
      }
    }
    for (final candidate in candidates) {
      final path = '${dir.path}${Platform.pathSeparator}'
          '${candidate.replaceAll('/', Platform.pathSeparator)}';
      if (File(path).existsSync()) return path;
    }
    return null;
  }

  static String? _popupFromManifest(Map<String, dynamic> manifest) {
    final action = manifest['action'] ?? manifest['browser_action'];
    if (action is Map && action['default_popup'] is String) {
      return action['default_popup'] as String;
    }
    final optionsUi = manifest['options_ui'];
    if (optionsUi is Map && optionsUi['page'] is String) {
      return optionsUi['page'] as String;
    }
    final optionsPage = manifest['options_page'];
    if (optionsPage is String) return optionsPage;
    return null;
  }

  static Future<BrowserExtension> addFromFolder(String path) async {
    final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>(
      'add',
      {'path': path},
    );
    if (raw == null) {
      throw Exception('Не удалось загрузить расширение');
    }
    return BrowserExtension.fromMap(raw);
  }

  static Future<void> remove(String id) =>
      _channel.invokeMethod('remove', {'id': id});

  /// Переименовывает распакованную папку под ID, который выдал WebView2:
  /// по этой папке ищутся иконка и страница расширения.
  static Future<void> adoptFolder(String folder, String extensionId) async {
    if (extensionId.isEmpty) return;
    final root = await _extensionsDirectory();
    final target = Directory(
      '${root.path}${Platform.pathSeparator}$extensionId',
    );
    final source = Directory(folder);
    if (!source.existsSync()) return;
    if (source.path.toLowerCase() == target.path.toLowerCase()) return;
    if (target.existsSync()) {
      target.deleteSync(recursive: true);
    }
    try {
      source.renameSync(target.path);
    } catch (_) {
      // Папку могли занять — просто копируем содержимое.
      _extractZipDir(source, target);
    }
  }

  static void _extractZipDir(Directory source, Directory target) {
    target.createSync(recursive: true);
    for (final entity in source.listSync(recursive: true)) {
      final relative = entity.path.substring(source.path.length + 1);
      final destination = '${target.path}${Platform.pathSeparator}$relative';
      if (entity is Directory) {
        Directory(destination).createSync(recursive: true);
      } else if (entity is File) {
        File(destination).parent.createSync(recursive: true);
        entity.copySync(destination);
      }
    }
  }

  static String? extensionIdFrom(String input) {
    final text = input.trim();
    if (text.isEmpty) return null;
    final match = RegExp(r'[a-p]{32}').firstMatch(text);
    return match?.group(0);
  }

  /// Ставит расширение из уже скачанного файла .crx: магазин отдаёт его
  /// обычной загрузкой, мы её не отменяем и ставим файл по завершении.
  static Future<BrowserExtension> installFromFile(String crxPath) async {
    final file = File(crxPath);
    final bytes = await file.readAsBytes();
    if (bytes.length < 16) {
      throw Exception('Файл расширения пуст или повреждён');
    }
    final match = RegExp(r'[a-p]{32}').firstMatch(file.uri.pathSegments.last);
    final folderName =
        match?.group(0) ?? DateTime.now().microsecondsSinceEpoch.toString();
    final root = await _extensionsDirectory();
    final target = Directory(
      '${root.path}${Platform.pathSeparator}$folderName',
    );
    if (target.existsSync()) {
      target.deleteSync(recursive: true);
    }
    _extractZip(_stripCrxHeader(Uint8List.fromList(bytes)), target);
    final extensionRoot = _manifestRoot(target);
    if (extensionRoot == null) {
      throw Exception('В архиве нет manifest.json');
    }
    final extension = await addFromFolder(extensionRoot.path);
    await adoptFolder(extensionRoot.path, extension.id);
    try {
      file.deleteSync();
    } catch (_) {
      // временный файл мог остаться открытым — не критично
    }
    return extension;
  }

  static Future<String> installFromStore(
    String input, {
    void Function(double progress)? onProgress,
  }) async {
    final id = extensionIdFrom(input);
    if (id == null) {
      throw const FormatException(
        'Не удалось распознать ссылку или ID расширения',
      );
    }

    final url = 'https://clients2.google.com/service/update2/crx'
        '?response=redirect&prodversion=131.0.0.0&acceptformat=crx2,crx3'
        '&x=id%3D$id%26uc';

    final response = await Dio().get<List<int>>(
      url,
      options: Options(
        responseType: ResponseType.bytes,
        followRedirects: true,
        headers: {'User-Agent': _chromeUserAgent},
        validateStatus: (status) => status != null && status < 400,
      ),
      onReceiveProgress: (received, total) {
        if (total > 0) onProgress?.call(received / total);
      },
    );

    final bytes = Uint8List.fromList(response.data ?? const <int>[]);
    if (bytes.length < 16) {
      throw Exception('Магазин вернул пустой файл расширения');
    }

    final zipBytes = _stripCrxHeader(bytes);
    final root = await _extensionsDirectory();
    final target = Directory('${root.path}${Platform.pathSeparator}$id');
    if (target.existsSync()) {
      target.deleteSync(recursive: true);
    }
    _extractZip(zipBytes, target);

    final extensionRoot = _manifestRoot(target);
    if (extensionRoot == null) {
      throw Exception('В архиве нет manifest.json');
    }
    return extensionRoot.path;
  }

  static Uint8List _stripCrxHeader(Uint8List bytes) {
    final isCrx = bytes.length > 12 &&
        bytes[0] == 0x43 &&
        bytes[1] == 0x72 &&
        bytes[2] == 0x32 &&
        bytes[3] == 0x34;
    if (!isCrx) return bytes;

    final version = _readUint32(bytes, 4);
    if (version == 3) {
      final headerSize = _readUint32(bytes, 8);
      final offset = 12 + headerSize;
      return Uint8List.sublistView(bytes, offset);
    }
    final publicKeySize = _readUint32(bytes, 8);
    final signatureSize = _readUint32(bytes, 12);
    final offset = 16 + publicKeySize + signatureSize;
    return Uint8List.sublistView(bytes, offset);
  }

  static int _readUint32(Uint8List bytes, int offset) {
    return bytes[offset] |
        (bytes[offset + 1] << 8) |
        (bytes[offset + 2] << 16) |
        (bytes[offset + 3] << 24);
  }

  static void _extractZip(Uint8List bytes, Directory target) {
    final archive = ZipDecoder().decodeBytes(bytes);
    target.createSync(recursive: true);
    for (final entry in archive) {
      final name = entry.name.replaceAll('\\', '/');
      if (name.isEmpty || name.contains('..')) continue;
      final destination =
          '${target.path}${Platform.pathSeparator}${name.replaceAll('/', Platform.pathSeparator)}';
      if (entry.isFile) {
        final file = File(destination);
        file.parent.createSync(recursive: true);
        final content = entry.content;
        if (content is List<int>) {
          file.writeAsBytesSync(content);
        } else if (content is Uint8List) {
          file.writeAsBytesSync(content);
        }
      } else {
        Directory(destination).createSync(recursive: true);
      }
    }
  }

  static Directory? _manifestRoot(Directory target) {
    if (File('${target.path}${Platform.pathSeparator}manifest.json')
        .existsSync()) {
      return target;
    }
    final children = target.listSync().whereType<Directory>().toList();
    if (children.length == 1) {
      final candidate = children.first;
      if (File('${candidate.path}${Platform.pathSeparator}manifest.json')
          .existsSync()) {
        return candidate;
      }
    }
    return null;
  }

  static Future<Directory> _extensionsDirectory() async {
    final support = await getApplicationSupportDirectory();
    final dir = Directory('${support.path}${Platform.pathSeparator}extensions');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    return dir;
  }
}
