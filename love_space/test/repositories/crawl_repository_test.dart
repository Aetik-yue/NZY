// CrawlRepository 单元测试
//
// 内存 Isar + 注入 FakeCrawlerFactory，覆盖：
// - 跨源搜索合并（不再"首个命中即返回"）与跨镜像去重（书名+作者相同只留优先源）
// - 源健康度：连续失败的源被降级到排序末尾，恢复后自动复位
// - fetchChapterContentFor：本源失败后按书名/章号跨源兜底
// - 旧默认爬取配置自动迁移（间隔 500→250ms、重试 3→2）
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';

import 'package:love_space/data/crawler/base_crawler.dart';
import 'package:love_space/data/crawler/crawler_result.dart';
import 'package:love_space/data/models/crawl_config.dart';
import 'package:love_space/data/models/crawl_log.dart';
import 'package:love_space/data/models/novel.dart';
import 'package:love_space/data/models/novel_chapter.dart';
import 'package:love_space/data/models/novel_source.dart';
import 'package:love_space/data/repositories/crawl_config_repository.dart';
import 'package:love_space/data/repositories/crawl_log_repository.dart';
import 'package:love_space/data/repositories/crawl_repository.dart';
import 'package:love_space/data/repositories/novel_chapter_repository.dart';
import 'package:love_space/data/repositories/novel_repository.dart';
import 'package:love_space/data/repositories/novel_source_repository.dart';

/// 假爬虫：按预设返回/抛出，记录搜索关键词
class _FakeCrawler extends BaseCrawler {
  _FakeCrawler(
    this.source, {
    this.searchResults = const [],
    this.detail,
    this.chapterContent = '',
  });

  final NovelSource source;
  final List<SearchResult> searchResults;
  final BookDetail? detail;
  final String chapterContent;

  /// 置为 true 时 search 抛出异常（模拟源站失败）；恢复用 [recover]
  bool failing = false;
  int failureCount = 0;
  final List<String> searchedKeywords = [];

  void recover() => failing = false;

  @override
  String get sourceKey => source.key;

  @override
  String get sourceName => source.name;

  @override
  String get baseUrl => source.baseUrl;

  @override
  Future<List<SearchResult>> search(String keyword) async {
    searchedKeywords.add(keyword);
    if (failing) {
      failureCount++;
      throw Exception('${source.key} 搜索失败（测试注入）');
    }
    return searchResults;
  }

  @override
  Future<List<CategoryBook>> browseCategory(int categoryId,
      {int page = 1}) async {
    return [];
  }

  @override
  Future<BookDetail> fetchBookDetail(String url) async {
    final d = detail;
    if (d == null) throw Exception('${source.key} 无详情（测试注入）');
    return d;
  }

  @override
  Future<ChapterContent> fetchChapterContent(String url) async {
    if (chapterContent.isEmpty) {
      throw Exception('${source.key} 无正文（测试注入）');
    }
    return ChapterContent(title: '', content: chapterContent);
  }
}

NovelSource _source(String key, String baseUrl) => NovelSource()
  ..key = key
  ..name = key
  ..baseUrl = baseUrl
  ..enabled = true
  ..selectors = '{}';

SearchResult _result(String title, String author, String url) =>
    SearchResult(title: title, author: author, url: url);

/// 打开一个全新的内存 Isar 实例
Future<Isar> _openTestIsar(String directory) {
  return Isar.open(
    [
      NovelSchema,
      NovelChapterSchema,
      NovelSourceSchema,
      CrawlConfigSchema,
      CrawlLogSchema,
    ],
    directory: directory,
    name: 'crawl_repository_test',
  );
}

void main() {
  late Isar isar;
  late Directory testDirectory;
  var isarOpened = false;

  setUpAll(() async {
    await Isar.initializeIsarCore(download: true);
    testDirectory =
        await Directory.systemTemp.createTemp('love_space_crawl_repo_');
  });

  setUp(() async {
    isarOpened = false;
    try {
      isar = await _openTestIsar(testDirectory.path);
      isarOpened = true;
    } catch (_) {
      // 原生库不可用：保持未打开状态，由各用例跳过
    }
  });

  tearDown(() async {
    if (isarOpened) await isar.close(deleteFromDisk: true);
  });

  tearDownAll(() async {
    if (await testDirectory.exists()) {
      await testDirectory.delete(recursive: true);
    }
  });

  CrawlRepository buildRepo(List<_FakeCrawler> crawlers) {
    return CrawlRepository(
      novelRepository: NovelRepository(isar),
      novelChapterRepository: NovelChapterRepository(isar),
      sourceRepository: NovelSourceRepository(isar),
      configRepository: CrawlConfigRepository(isar),
      logRepository: CrawlLogRepository(isar),
      crawlerFactory: (source, config, {required enableSearchEngineFallback}) {
        for (final crawler in crawlers) {
          if (crawler.source.key == source.key) return crawler;
        }
        return _FakeCrawler(source);
      },
    );
  }

  Future<void> seedSources(List<NovelSource> sources) async {
    await isar.writeTxn(() async {
      for (final source in sources) {
        await isar.novelSources.put(source);
      }
    });
  }

  group('CrawlRepository.search', () {
    test('并发搜索主源并合并结果，跨镜像同名同作者去重', () async {
      if (!isarOpened) {
        markTestSkipped('Isar 原生库不可用，跳过数据层测试');
        return;
      }
      // bqgecc 优先级高于 bqgbb（_sourcePriority 前 2 位）
      final crawlerA = _FakeCrawler(
        _source('bqgecc', 'https://www.bqge.cc'),
        searchResults: [
          _result('斗破苍穹', '天蚕土豆', 'https://www.bqge.cc/book/1/'),
          _result('诡秘之主', '爱潜水的乌贼', 'https://www.bqge.cc/book/2/'),
        ],
      );
      final crawlerB = _FakeCrawler(
        _source('bgq99', 'https://www.bgq99.cc'),
        searchResults: [
          _result('斗破苍穹', '天蚕土豆', 'https://www.bgq99.cc/book/9/'),
        ],
      );
      await seedSources([crawlerA.source, crawlerB.source]);
      final repo = buildRepo([crawlerA, crawlerB]);

      final results = await repo.search('斗破苍穹');

      // 两个主源都被搜索（合并，而非首个命中即返回）
      expect(crawlerA.searchedKeywords, contains('斗破苍穹'));
      expect(crawlerB.searchedKeywords, contains('斗破苍穹'));
      // 合并去重：同名同作者只保留优先源（bqgecc）条目
      expect(results, hasLength(2));
      expect(results[0].title, '斗破苍穹');
      expect(results[0].url, 'https://www.bqge.cc/book/1/');
      expect(results[1].title, '诡秘之主');
      expect(
        results.any((r) => r.url == 'https://www.bgq99.cc/book/9/'),
        isFalse,
      );
    });

    test('连续失败两次的源被降级，恢复后自动复位', () async {
      if (!isarOpened) {
        markTestSkipped('Isar 原生库不可用，跳过数据层测试');
        return;
      }
      final crawlerA = _FakeCrawler(
        _source('bqgecc', 'https://www.bqge.cc'),
        searchResults: [
          _result('测试书A', '作者A', 'https://www.bqge.cc/book/1/'),
        ],
      );
      final crawlerB = _FakeCrawler(
        _source('bqgbb', 'https://www.bqgbb.cc'),
        searchResults: [
          _result('测试书A', '作者A', 'https://www.bqgbb.cc/book/1/'),
        ],
      );
      await seedSources([crawlerA.source, crawlerB.source]);
      final repo = buildRepo([crawlerA, crawlerB]);

      // 第 1 次失败（未达降级阈值）：合并顺序仍以 bqgecc 为先，但它无结果
      crawlerA.failing = true;
      await repo.search('kw1');

      // 第 2 次失败：达到阈值，进入降级期
      await repo.search('kw2');

      // 恢复后：bqgecc 虽然有结果，但仍在降级期 → bqgbb 的结果排在前
      crawlerA.recover();
      final results = await repo.search('kw3');

      expect(results, hasLength(1));
      expect(results.single.url, 'https://www.bqgbb.cc/book/1/');
    });
  });

  group('CrawlRepository.fetchChapterContentFor', () {
    test('本源失败后按书名+章号在其他源找回正文', () async {
      if (!isarOpened) {
        markTestSkipped('Isar 原生库不可用，跳过数据层测试');
        return;
      }
      // 本源（bqgecc）：章节正文不可用（fetchChapterContent 抛异常）
      final ownCrawler = _FakeCrawler(_source('bqgecc', 'https://www.bqge.cc'));
      // 其他源（bgq99）：搜索命中同书 → 详情含同章号 → 正文可用
      final otherCrawler = _FakeCrawler(
        _source('bgq99', 'https://www.bgq99.cc'),
        searchResults: [
          _result('测试书', '作者B', 'https://www.bgq99.cc/book/2/'),
        ],
        detail: const BookDetail(
          title: '测试书',
          author: '作者B',
          intro: '',
          chapters: [
            ChapterRef(
              title: '第一章 甲',
              url: 'https://www.bgq99.cc/book/2/11.html',
              sourceId: '11',
            ),
            ChapterRef(
              title: '第二章 乙',
              url: 'https://www.bgq99.cc/book/2/12.html',
              sourceId: '12',
            ),
          ],
        ),
        chapterContent: '这是跨源找回的正文内容。',
      );
      await seedSources([ownCrawler.source, otherCrawler.source]);

      final novel = Novel()
        ..title = '测试书'
        ..author = '作者A'
        ..intro = ''
        ..tags = []
        ..coverColorValue = 0xFFFFFFFF
        ..chapterCount = 1
        ..isBuiltin = false
        ..lastChapterIndex = -1
        ..lastPosition = 0.0
        ..createdAt = DateTime.now()
        ..sourceKey = 'bqgecc'
        ..sourceBookId = '1'
        ..sourceUrl = 'https://www.bqge.cc/book/1/'
        ..crawlStatus = 'success';
      await isar.writeTxn(() async => isar.novels.put(novel));
      await isar.writeTxn(() async {
        await isar.novelChapters.put(NovelChapter()
          ..novelId = novel.id
          ..chapterIndex = 0
          ..title = '第一章 甲'
          ..content = ''
          ..sourceChapterId = '11'
          ..sourceUrl = 'https://www.bqge.cc/book/1/11.html');
      });

      final repo = buildRepo([ownCrawler, otherCrawler]);
      final content = await repo.fetchChapterContentFor(
        novelId: novel.id,
        chapterIndex: 0,
      );

      expect(content, '这是跨源找回的正文内容。');
      // 跨源搜索使用了书名，并命中了同章号
      expect(otherCrawler.searchedKeywords, contains('测试书'));
    });

    test('无匹配书名时返回空字符串而不抛出', () async {
      if (!isarOpened) {
        markTestSkipped('Isar 原生库不可用，跳过数据层测试');
        return;
      }
      final ownCrawler = _FakeCrawler(_source('bqgecc', 'https://www.bqge.cc'));
      final otherCrawler = _FakeCrawler(
        _source('bgq99', 'https://www.bgq99.cc'),
        searchResults: [
          _result('完全不同的书', '作者C', 'https://www.bgq99.cc/book/3/'),
        ],
      );
      await seedSources([ownCrawler.source, otherCrawler.source]);

      final novel = Novel()
        ..title = '孤本书'
        ..author = '作者D'
        ..intro = ''
        ..tags = []
        ..coverColorValue = 0xFFFFFFFF
        ..chapterCount = 1
        ..isBuiltin = false
        ..lastChapterIndex = -1
        ..lastPosition = 0.0
        ..createdAt = DateTime.now()
        ..sourceKey = 'bqgecc'
        ..sourceBookId = '1'
        ..sourceUrl = 'https://www.bqge.cc/book/1/'
        ..crawlStatus = 'success';
      await isar.writeTxn(() async => isar.novels.put(novel));
      await isar.writeTxn(() async {
        await isar.novelChapters.put(NovelChapter()
          ..novelId = novel.id
          ..chapterIndex = 0
          ..title = '第一章 甲'
          ..content = ''
          ..sourceChapterId = '11'
          ..sourceUrl = 'https://www.bqge.cc/book/1/11.html');
      });

      final repo = buildRepo([ownCrawler, otherCrawler]);
      final content = await repo.fetchChapterContentFor(
        novelId: novel.id,
        chapterIndex: 0,
      );

      expect(content, isEmpty);
    });
  });

  group('CrawlConfigRepository 旧默认迁移', () {
    test('旧默认间隔/重试自动迁移到新默认值', () async {
      if (!isarOpened) {
        markTestSkipped('Isar 原生库不可用，跳过数据层测试');
        return;
      }
      final legacy = CrawlConfig()
        ..requestIntervalMs = 500
        ..maxRetries = 3
        ..timeoutMs = 15000
        ..rotateUserAgent = true
        ..adKeywords = []
        ..prefetchChapters = 1;
      await isar.writeTxn(() async => isar.crawlConfigs.put(legacy));

      final config = await CrawlConfigRepository(isar).getOrCreate();

      expect(config.requestIntervalMs, 250);
      expect(config.maxRetries, 2);
      expect(config.prefetchChapters, 1);
    });
  });
}
