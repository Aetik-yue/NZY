import 'package:isar/isar.dart';
import '../models/crawl_config.dart';

/// 全局爬取配置数据仓库（单例行）
class CrawlConfigRepository {
  CrawlConfigRepository(this._isar);
  final Isar _isar;

  /// 默认配置
  ///
  /// 请求间隔：1000ms → 500ms → 250ms。间隔按 host 独立计时（AppHttpClient），
  /// 同一站点最多 4 请求/秒，配合 UA 轮换仍在礼貌爬取范围；跨源并行不再互拖。
  /// 重试次数 3 → 2：正文失败由阅读器按需重抓兜底，死链快速失败不拖住整批。
  /// 章节正文由阅读器按需加载并自动预取下一章，加入书架阶段只预取首章。
  static const int defaultIntervalMs = 250;
  static const int defaultMaxRetries = 2;
  static const int defaultTimeoutMs = 15000;
  static const bool defaultRotateUserAgent = true;
  static const int defaultPrefetchChapters = 1;

  /// 旧版本没有爬虫设置 UI，以下值只能来自历史默认配置，可安全迁移。
  static const int _legacyDefaultPrefetchChapters = 5;
  static const int _legacyDefaultIntervalMs = 500;
  static const int _legacyDefaultMaxRetries = 3;

  /// 默认硬广告短语（URL 子串由 ContentCleaner 内部的正则统一处理，不在此列表）
  static const List<String> defaultAdKeywords = [
    '笔趣阁',
    '请记住',
    '本章未完',
    '点击下载',
    '推荐本书',
    '天才一秒',
    '最快更新',
    '无弹窗推荐',
    '免费阅读',
    '请收藏本站',
    '顶点小说',
    '八一中文网',
    '请记住本站',
    '手机版阅读网址',
    '手机用户请',
    '请记住:域名',
    '章节错误',
    '点此举报',
    '加入书签',
    '方便下次阅读',
    '目录下载',
    '笔趣阁首发',
    '『章节错误',
    '顶点网址',
    '请记住:八一阵营',
    '天才地址',
    '燃文小说',
    '最快更新网站地址',
    '新域名',
    '请记住:新域名',
    'biqg.cc',
    'xbiquge.la',
  ];

  /// 获取配置，不存在则用默认值创建（幂等，线程安全）
  Future<CrawlConfig> getOrCreate() async {
    return _isar.writeTxn(() async {
      final existing = await _isar.crawlConfigs.where().findFirst();
      if (existing != null) {
        var migrated = false;
        if (existing.prefetchChapters == _legacyDefaultPrefetchChapters) {
          existing.prefetchChapters = defaultPrefetchChapters;
          migrated = true;
        }
        if (existing.requestIntervalMs == _legacyDefaultIntervalMs) {
          existing.requestIntervalMs = defaultIntervalMs;
          migrated = true;
        }
        if (existing.maxRetries == _legacyDefaultMaxRetries) {
          existing.maxRetries = defaultMaxRetries;
          migrated = true;
        }
        if (migrated) {
          await _isar.crawlConfigs.put(existing);
        }
        return existing;
      }

      final config = CrawlConfig()
        ..requestIntervalMs = defaultIntervalMs
        ..maxRetries = defaultMaxRetries
        ..timeoutMs = defaultTimeoutMs
        ..rotateUserAgent = defaultRotateUserAgent
        ..adKeywords = List<String>.from(defaultAdKeywords)
        ..prefetchChapters = defaultPrefetchChapters;

      await _isar.crawlConfigs.put(config);
      return config;
    });
  }

  /// 更新配置
  Future<void> update(CrawlConfig config) =>
      _isar.writeTxn(() async => _isar.crawlConfigs.put(config));
}
