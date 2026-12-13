import 'dart:io';

enum DownloadStatus { running, done, failed, canceled }

class DownloadItem {
  DownloadItem({
    required this.id,
    required this.url,
    required this.fileName,
    required this.path,
    required this.createdAt,
    this.totalBytes = 0,
    this.receivedBytes = 0,
    this.mimeType,
    this.status = DownloadStatus.running,
    this.error,
    this.cancelToken,
  });

  final String id;
  final String url;
  String fileName;
  String path;
  final DateTime createdAt;
  int totalBytes;
  int receivedBytes;
  final String? mimeType;
  DownloadStatus status;
  String? error;

  /// Динамический токен отмены (dio.CancelToken), живёт только в памяти.
  Object? cancelToken;

  double get progress {
    if (totalBytes <= 0) return 0;
    return (receivedBytes / totalBytes).clamp(0.0, 1.0);
  }

  bool get isActive => status == DownloadStatus.running;
  bool get fileExists => File(path).existsSync();

  Map<String, dynamic> toJson() => {
        'id': id,
        'url': url,
        'fileName': fileName,
        'path': path,
        'createdAt': createdAt.toIso8601String(),
        'totalBytes': totalBytes,
        'receivedBytes': receivedBytes,
        'mimeType': mimeType,
        'status': status.name,
        'error': error,
      };

  factory DownloadItem.fromJson(Map<String, dynamic> json) {
    final status = DownloadStatus.values.firstWhere(
      (value) => value.name == json['status'],
      orElse: () => DownloadStatus.done,
    );
    return DownloadItem(
      id: json['id'] as String? ?? DateTime.now().microsecondsSinceEpoch.toString(),
      url: json['url'] as String? ?? '',
      fileName: json['fileName'] as String? ?? 'file',
      path: json['path'] as String? ?? '',
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
      totalBytes: json['totalBytes'] as int? ?? 0,
      receivedBytes: json['receivedBytes'] as int? ?? 0,
      mimeType: json['mimeType'] as String?,
      status: status == DownloadStatus.running ? DownloadStatus.failed : status,
      error: json['error'] as String?,
    );
  }

  DownloadItem copyWith({
    String? fileName,
    String? path,
    int? totalBytes,
    int? receivedBytes,
    DownloadStatus? status,
    String? error,
  }) {
    return DownloadItem(
      id: id,
      url: url,
      fileName: fileName ?? this.fileName,
      path: path ?? this.path,
      createdAt: createdAt,
      totalBytes: totalBytes ?? this.totalBytes,
      receivedBytes: receivedBytes ?? this.receivedBytes,
      mimeType: mimeType,
      status: status ?? this.status,
      error: error ?? this.error,
    );
  }
}
