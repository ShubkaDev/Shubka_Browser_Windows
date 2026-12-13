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
  });

  final String id;
  final String name;
  final bool enabled;

  factory BrowserExtension.fromMap(Map<dynamic, dynamic> map) {
    return BrowserExtension(
      id: map['id'] as String? ?? '',
      name: map['name'] as String? ?? '',
      enabled: map['enabled'] as bool? ?? true,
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
    return raw
        .whereType<Map<dynamic, dynamic>>()
        .map(BrowserExtension.fromMap)
        .toList();
  }

  static Future<BrowserExtension> addFromFolder(String path) async {
    final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>(
      'add',
      {'path': path},
    );
    if (raw == null) {
      throw Exception('РќРµ СѓРґР°Р»РѕСЃСЊ Р·Р°РіСЂСѓР·РёС‚СЊ СЂР°СЃС€РёСЂРµРЅРёРµ');
    }
    return BrowserExtension.fromMap(raw);
  }

  static Future<void> remove(String id) =>
      _channel.invokeMethod('remove', {'id': id});

  static String? extensionIdFrom(String input) {
    final text = input.trim();
    if (text.isEmpty) return null;
    final match = RegExp(r'[a-p]{32}').firstMatch(text);
    return match?.group(0);
  }

  static Future<String> installFromStore(
    String input, {
    void Function(double progress)? onProgress,
  }) async {
    final id = extensionIdFrom(input);
    if (id == null) {
      throw const FormatException(
        'РќРµ СѓРґР°Р»РѕСЃСЊ СЂР°СЃРїРѕР·РЅР°С‚СЊ СЃСЃС‹Р»РєСѓ РёР»Рё ID СЂР°СЃС€РёСЂРµРЅРёСЏ',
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
      throw Exception('РњР°РіР°Р·РёРЅ РІРµСЂРЅСѓР» РїСѓСЃС‚РѕР№ С„Р°Р№Р» СЂР°СЃС€РёСЂРµРЅРёСЏ');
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
      throw Exception('Р’ Р°СЂС…РёРІРµ РЅРµС‚ manifest.json');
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
