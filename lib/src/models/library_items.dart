class Bookmark {
  Bookmark({
    required this.url,
    required this.title,
    required this.createdAt,
  });

  final String url;
  final String title;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
        'url': url,
        'title': title,
        'createdAt': createdAt.toIso8601String(),
      };

  factory Bookmark.fromJson(Map<String, dynamic> json) => Bookmark(
        url: json['url'] as String? ?? '',
        title: json['title'] as String? ?? '',
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.now(),
      );
}

class HistoryEntry {
  HistoryEntry({
    required this.url,
    required this.title,
    required this.visitedAt,
    this.visits = 1,
  });

  final String url;
  String title;
  DateTime visitedAt;
  int visits;

  Map<String, dynamic> toJson() => {
        'url': url,
        'title': title,
        'visitedAt': visitedAt.toIso8601String(),
        'visits': visits,
      };

  factory HistoryEntry.fromJson(Map<String, dynamic> json) => HistoryEntry(
        url: json['url'] as String? ?? '',
        title: json['title'] as String? ?? '',
        visitedAt: DateTime.tryParse(json['visitedAt'] as String? ?? '') ??
            DateTime.now(),
        visits: json['visits'] as int? ?? 1,
      );
}

/// Заметка пользователя — собственный контент приложения.
class Note {
  Note({
    required this.id,
    required this.title,
    required this.body,
    required this.createdAt,
    required this.updatedAt,
    this.pinned = false,
  });

  final String id;
  String title;
  String body;
  DateTime createdAt;
  DateTime updatedAt;
  bool pinned;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'body': body,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'pinned': pinned,
      };

  factory Note.fromJson(Map<String, dynamic> json) => Note(
        id: json['id'] as String? ?? '',
        title: json['title'] as String? ?? '',
        body: json['body'] as String? ?? '',
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.now(),
        updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
            DateTime.now(),
        pinned: json['pinned'] as bool? ?? false,
      );
}

/// Сохранённая статья для офлайн-чтения.
class ReadingItem {
  ReadingItem({
    required this.id,
    required this.url,
    required this.title,
    required this.savedAt,
    this.byline = '',
    this.text = '',
    this.read = false,
  });

  final String id;
  final String url;
  String title;
  String byline;
  String text;
  final DateTime savedAt;
  bool read;

  int get minutes => text.isEmpty ? 1 : (text.split(' ').length / 180).ceil();

  Map<String, dynamic> toJson() => {
        'id': id,
        'url': url,
        'title': title,
        'byline': byline,
        'text': text,
        'savedAt': savedAt.toIso8601String(),
        'read': read,
      };

  factory ReadingItem.fromJson(Map<String, dynamic> json) => ReadingItem(
        id: json['id'] as String? ?? '',
        url: json['url'] as String? ?? '',
        title: json['title'] as String? ?? '',
        byline: json['byline'] as String? ?? '',
        text: json['text'] as String? ?? '',
        savedAt: DateTime.tryParse(json['savedAt'] as String? ?? '') ??
            DateTime.now(),
        read: json['read'] as bool? ?? false,
      );
}

class CollectionLink {
  CollectionLink({required this.url, required this.title});

  final String url;
  String title;

  Map<String, dynamic> toJson() => {'url': url, 'title': title};

  factory CollectionLink.fromJson(Map<String, dynamic> json) => CollectionLink(
        url: json['url'] as String? ?? '',
        title: json['title'] as String? ?? '',
      );
}

/// Коллекция ссылок пользователя.
class LinkCollection {
  LinkCollection({
    required this.id,
    required this.name,
    required this.createdAt,
    List<CollectionLink>? links,
  }) : links = links ?? <CollectionLink>[];

  final String id;
  String name;
  final DateTime createdAt;
  final List<CollectionLink> links;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'createdAt': createdAt.toIso8601String(),
        'links': links.map((link) => link.toJson()).toList(),
      };

  factory LinkCollection.fromJson(Map<String, dynamic> json) => LinkCollection(
        id: json['id'] as String? ?? '',
        name: json['name'] as String? ?? '',
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.now(),
        links: (json['links'] as List<dynamic>? ?? [])
            .whereType<Map<String, dynamic>>()
            .map(CollectionLink.fromJson)
            .toList(),
      );
}
