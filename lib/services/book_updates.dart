import '../models/book_detail.dart';
import '../models/media_item.dart';
import 'api_client.dart';
import 'plugin_manager.dart';

typedef BookDirectoryLoader = Future<List<Chapter>> Function(String bookId);
typedef BookChapterCountLoader = Future<int> Function(String bookId);

Future<List<Chapter>> loadBookDirectory(
  String bookId, {
  String source = 'fanqie',
}) async {
  if (!PluginManager.instance.usesCore(source)) {
    final plugin = PluginManager.instance.resolvePluginForItemSource(source);
    if (plugin == null || !plugin.supportsChapters) {
      throw StateError('原书源不可用或不支持目录，请检查插件');
    }
    final list = await PluginManager.instance.chapters(plugin, bookId);
    return list
        .map(
          (c) => Chapter(
            itemId: c.chapterId,
            title: c.title,
            volumeName: c.volume,
          ),
        )
        .toList(growable: false);
  }
  return (await ApiClient.instance.directoryChapters(
    bookId,
  )).expand((volume) => volume).toList(growable: false);
}

class BookUpdateSnapshot {
  const BookUpdateSnapshot({
    this.chapterCount = 0,
    this.title = '',
    this.cover = '',
    this.author = '',
  });

  final int chapterCount;
  final String title;
  final String cover;
  final String author;
}

Future<BookUpdateSnapshot> loadBookUpdateSnapshot(
  String bookId, {
  String source = 'fanqie',
}) async {
  if (!PluginManager.instance.usesCore(source)) {
    final plugin = PluginManager.instance.resolvePluginForItemSource(source);
    if (plugin == null || !plugin.supportsDetail) {
      return const BookUpdateSnapshot();
    }
    final detail = await PluginManager.instance.detail(plugin, bookId);
    return BookUpdateSnapshot(
      chapterCount: detail.chapterCount,
      title: detail.title,
      cover: detail.coverUrl,
      author: detail.author,
    );
  }
  final detail = BookDetail.fromPayload(
    await ApiClient.instance.detail(bookId),
  );
  return BookUpdateSnapshot(
    chapterCount: detail.serialCount,
    title: detail.title,
    cover: detail.cover,
    author: detail.author.name,
  );
}

Future<int> loadBookChapterCount(
  String bookId, {
  String source = 'fanqie',
}) async {
  return (await loadBookUpdateSnapshot(bookId, source: source)).chapterCount;
}
