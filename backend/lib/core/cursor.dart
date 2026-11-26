import 'dart:convert';

/// Keyset cursor pagination based on `(created_at, id)` — ZERO `OFFSET`.
class PageCursor {
  PageCursor({required this.createdAt, required this.id});

  final DateTime createdAt;
  final String id;

  String encode() {
    final raw = jsonEncode({
      't': createdAt.toUtc().toIso8601String(),
      'id': id,
    });
    return base64Url.encode(utf8.encode(raw)).replaceAll('=', '');
  }

  static PageCursor? decode(String? encoded) {
    if (encoded == null || encoded.trim().isEmpty) return null;
    try {
      final bytes = base64Url.decode(base64Url.normalize(encoded.trim()));
      final map = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
      final t = DateTime.parse(map['t'] as String).toUtc();
      final id = map['id'] as String;
      return PageCursor(createdAt: t, id: id);
    } catch (_) {
      return null;
    }
  }
}

class CursorPage<T> {
  CursorPage({required this.items, required this.nextCursor, required this.hasMore});

  final List<T> items;
  final String? nextCursor;
  final bool hasMore;
}

/// Applies strict keyset pagination descending by `(createdAt DESC, id DESC)`.
CursorPage<T> paginateByCursor<T>({
  required List<T> sortedDescItems,
  required DateTime Function(T item) createdAtOf,
  required String Function(T item) idOf,
  String? cursor,
  int limit = 20,
}) {
  final safeLimit = limit.clamp(1, 50);
  final parsed = PageCursor.decode(cursor);

  Iterable<T> filtered = sortedDescItems;
  if (parsed != null) {
    filtered = sortedDescItems.where((item) {
      final t = createdAtOf(item).toUtc();
      final cmp = t.compareTo(parsed.createdAt);
      if (cmp < 0) return true;
      if (cmp == 0) return idOf(item).compareTo(parsed.id) < 0;
      return false;
    });
  }

  final chunk = filtered.take(safeLimit + 1).toList();
  final hasMore = chunk.length > safeLimit;
  final items = hasMore ? chunk.sublist(0, safeLimit) : chunk;
  final nextCursor = hasMore && items.isNotEmpty
      ? PageCursor(
          createdAt: createdAtOf(items.last),
          id: idOf(items.last),
        ).encode()
      : null;

  return CursorPage<T>(
    items: items,
    nextCursor: nextCursor,
    hasMore: hasMore,
  );
}
