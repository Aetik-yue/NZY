import 'package:flutter/foundation.dart';
import 'package:isar/isar.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/models/anniversary.dart';
import '../../data/models/check_in.dart';
import '../../data/models/memo.dart';
import '../../data/models/novel_source.dart';
import '../../data/models/timeline_event.dart';
import '../repositories/crawl_config_repository.dart';

/// 爬虫默认配置服务 + 旧种子数据一次性清理
///
/// 仅负责写入/迁移小说爬取源与默认爬取配置——这些是功能性配置，
/// 不属于用户数据。用户数据（设置/打卡/时光线/待办/纪念日等）
/// 一律由用户在应用内产生，启动时不再写入任何种子记录。
class SeedService {
  SeedService(this._isar);
  final Isar _isar;

  /// 确保爬虫默认源与配置存在（幂等，可安全地在每次启动时调用）
  static Future<void> ensureCrawlDefaults(Isar isar) async {
    final service = SeedService(isar);
    await service._seedCrawlDefaults();
  }

  /// 旧种子清理完成标记（SharedPreferences）
  static const _cleanupMarker = 'legacy_seed_cleanup_v1';

  /// 与 SyncEngine 共用的待删除云端文档队列键
  static const _pendingDeleteKey = 'sync_pending_deletes';

  /// 一次性清理旧版本写入的模拟种子数据
  ///
  /// 自本次改动起应用不再写入任何用户数据种子；本迁移用于让已安装旧版本
  /// 的设备也摆脱当年的假数据。只删除可精确识别的旧种子，不动真实数据：
  /// - 打卡：`updatedAt` 与 `note` 均为空的记录（真实打卡会盖 updatedAt；
  ///   已被同步回填的记录同样保留，宁可少删不误删）
  /// - 时光线：标题 + 描述与旧种子完全一致的两条
  /// - 待办：内容与旧种子完全一致的三条
  /// - 纪念日：标题「我们在一起」且备注「故事的开始」
  ///
  /// 若有 cloudId，会把对应文档加入同步待删除队列（与 SyncEngine 共用
  /// SharedPreferences 键），避免下次对账时被云端重新拉回。
  static Future<void> cleanupLegacySeedData(Isar isar) async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_cleanupMarker) ?? false) return;

    final pendingCloudIds = <String>[];

    await isar.writeTxn(() async {
      // 打卡：从未被编辑/同步过的记录
      final checkins =
          await isar.checkIns.filter().updatedAtIsNull().noteIsNull().findAll();
      for (final checkin in checkins) {
        final cloudId = checkin.cloudId;
        if (cloudId != null) pendingCloudIds.add(cloudId);
        await isar.checkIns.delete(checkin.id);
      }

      // 时光线：旧种子两条（标题 + 描述精确匹配）
      const legacyTimelineSeeds = [
        ('表白纪念日', '那天下着小雨，你说了"我愿意"'),
        ('第一次旅行', '去了海边，一起看了日落与星空'),
      ];
      for (final (title, description) in legacyTimelineSeeds) {
        final items = await isar.timelineEvents
            .filter()
            .titleEqualTo(title)
            .descriptionEqualTo(description)
            .findAll();
        for (final event in items) {
          final cloudId = event.cloudId;
          if (cloudId != null) pendingCloudIds.add(cloudId);
          await isar.timelineEvents.delete(event.id);
        }
      }

      // 待办：旧种子三条（内容精确匹配）
      const legacyMemoContents = [
        '第一次牵手的那天，心跳得好快 💕',
        '一起去北海道看雪！#旅行计划',
        '记得买牛奶和面包 #购物',
      ];
      for (final content in legacyMemoContents) {
        final items =
            await isar.memos.filter().contentEqualTo(content).findAll();
        for (final memo in items) {
          final cloudId = memo.cloudId;
          if (cloudId != null) pendingCloudIds.add(cloudId);
          await isar.memos.delete(memo.id);
        }
      }

      // 纪念日：「我们在一起」种子
      final anniversaries = await isar.anniversarys
          .filter()
          .titleEqualTo('我们在一起')
          .noteEqualTo('故事的开始')
          .findAll();
      for (final anniversary in anniversaries) {
        final cloudId = anniversary.cloudId;
        if (cloudId != null) pendingCloudIds.add(cloudId);
        await isar.anniversarys.delete(anniversary.id);
      }
    });

    if (pendingCloudIds.isNotEmpty) {
      final pending = (prefs.getStringList(_pendingDeleteKey) ?? <String>[])
          .toSet()
        ..addAll(pendingCloudIds);
      await prefs.setStringList(_pendingDeleteKey, pending.toList());
    }
    await prefs.setBool(_cleanupMarker, true);
    debugPrint(
      '[SeedService] 旧种子清理完成：${pendingCloudIds.length} 条记录已加入云端墓碑队列',
    );
  }

  /// 写入爬虫默认数据（幂等）
  Future<void> _seedCrawlDefaults() async {
    // 默认爬取源：笔趣阁
    final existingSource =
        await _isar.novelSources.where().keyEqualTo('biquge').findFirst();

    if (existingSource == null) {
      // 新建源
      await _isar.writeTxn(() async {
        await _isar.novelSources.put(NovelSource()
          ..key = 'biquge'
          ..name = '笔趣阁'
          ..baseUrl = 'https://www.biquge2.net'
          ..enabled = true
          ..createdAt = DateTime.now()
          ..selectors = _biqugeSelectors);
      });
    } else if (existingSource.baseUrl.contains('xbiquge.la')) {
      // 迁移：旧域名已失效，更新为新域名
      existingSource.baseUrl = 'https://www.biquge2.net';
      await _isar.writeTxn(() async {
        await _isar.novelSources.put(existingSource);
      });
    }

    // 补充搜索源：bqgbb.cc（搜索有效，作为 biquge2.net 的搜索替代）
    final bqgbbSource =
        await _isar.novelSources.where().keyEqualTo('bqgbb').findFirst();
    if (bqgbbSource == null) {
      await _isar.writeTxn(() async {
        await _isar.novelSources.put(NovelSource()
          ..key = 'bqgbb'
          ..name = '笔趣阁（搜索源）'
          ..baseUrl = 'https://www.bqgbb.cc'
          ..enabled = true
          ..createdAt = DateTime.now()
          ..selectors = _bqgbbSelectors);
      });
    } else if (!bqgbbSource.selectors.contains('#chaptercontent')) {
      // 迁移：老设备已存旧选择器（正文 #content / 标题 .bookname h1），对齐新结构
      bqgbbSource.selectors = _bqgbbSelectors;
      await _isar.writeTxn(() async {
        await _isar.novelSources.put(bqgbbSource);
      });
    }

    // 扩展源：bqge.cc（明文，章节路径 /read/{id}/{chid}.html）
    final bqgeccSource =
        await _isar.novelSources.where().keyEqualTo('bqgecc').findFirst();
    if (bqgeccSource == null) {
      await _isar.writeTxn(() async {
        await _isar.novelSources.put(NovelSource()
          ..key = 'bqgecc'
          ..name = '笔趣阁（bqge.cc）'
          ..baseUrl = 'https://www.bqge.cc'
          ..enabled = true
          ..createdAt = DateTime.now()
          ..selectors = _bqgeccSelectors);
      });
    } else if (bqgeccSource.selectors.contains('/search.html')) {
      // 迁移：旧配置的 POST /search.html 端点已 404（2026-11 实测），
      // 该站站内搜索为 GET /search/?searchkey=，长期失效的根因即在此
      bqgeccSource.selectors = _bqgeccSelectors;
      await _isar.writeTxn(() async {
        await _isar.novelSources.put(bqgeccSource);
      });
    }

    // 扩展源：biqumo.com（base64 加密正文，xacywc.omvymw() 同型加密）
    final biqumoSource =
        await _isar.novelSources.where().keyEqualTo('biqumo').findFirst();
    if (biqumoSource == null) {
      await _isar.writeTxn(() async {
        await _isar.novelSources.put(NovelSource()
          ..key = 'biqumo'
          ..name = '笔趣阁（biqumo）'
          ..baseUrl = 'https://www.biqumo.com'
          ..enabled = true
          ..createdAt = DateTime.now()
          ..selectors = _biqumoSelectors);
      });
    }

    // 扩展源：bxwxorg.com（明文，正文 .word_read、标题 .info-main h1）
    final bxwxorgSource =
        await _isar.novelSources.where().keyEqualTo('bxwxorg').findFirst();
    if (bxwxorgSource == null) {
      await _isar.writeTxn(() async {
        await _isar.novelSources.put(NovelSource()
          ..key = 'bxwxorg'
          ..name = '笔下文学（bxwxorg）'
          ..baseUrl = 'https://www.bxwxorg.com'
          ..enabled = true
          ..createdAt = DateTime.now()
          ..selectors = _bxwxorgSelectors);
      });
    }

    // 扩展源：bgq99.cc（2026-11 实测存活；站内搜索 GET /s?q= 可用，
    // 详情页单页全量目录，与 BiqugeCrawler 通用解析完全兼容）
    final bgq99Source =
        await _isar.novelSources.where().keyEqualTo('bgq99').findFirst();
    if (bgq99Source == null) {
      await _isar.writeTxn(() async {
        await _isar.novelSources.put(NovelSource()
          ..key = 'bgq99'
          ..name = '顶点小说（bgq99）'
          ..baseUrl = 'https://www.bgq99.cc'
          ..enabled = true
          ..createdAt = DateTime.now()
          ..selectors = _bgq99Selectors);
      });
    }

    // 默认爬取配置
    final configRepo = CrawlConfigRepository(_isar);
    await configRepo.getOrCreate();
  }

  /// 笔趣阁默认选择器配置
  static const String _biqugeSelectors = '''
{
  "searchUrl": "/modules/article/search.php?searchkey={keyword}",
  "bookLinkSelector": "table.grid tr td a",
  "titleSelector": "#info h1",
  "authorSelector": "#info p a",
  "introSelector": "#intro",
  "chapterListSelector": "#list dd a",
  "chapterTitleSelector": ".bookname h1",
  "chapterContentSelector": "#content"
}
''';

  /// bqgbb.cc 选择器配置（搜索源）
  ///
  /// 选择器对齐 bqgbb.cc 真实结构（2026-08 实测）：
  /// - 章节标题：.chapter-title（非 .bookname h1）
  /// - 正文容器：id="chaptercontent"（非 #content）
  static const String _bqgbbSelectors = '''
{
  "searchUrl": "/search.php?searchkey={keyword}",
  "bookLinkSelector": "li a[href*=\\"/book/\\"]",
  "titleSelector": ".details h2",
  "authorSelector": ".details p a[href*=\\"/zuozhe/\\"]",
  "introSelector": ".intro .p2",
  "chapterListSelector": ".yanqing_list li a",
  "chapterTitleSelector": ".chapter-title",
  "chapterContentSelector": "#chaptercontent"
}
''';

  /// bqge.cc 选择器配置（明文源，章节路径 /read/{id}/{chid}.html）
  ///
  /// 2026-11 实测：站内搜索为 GET /search/?searchkey=（旧配置的
  /// POST /search.html 已 404）；正文容器为 article#article.content；
  /// 完整章节目录在 /index/{bookId}/{page}/（每页 50 章）。
  /// 选择器仅作元数据记录；实际抓取由 BiqugeCrawler 的硬编码兜底选择器处理。
  static const String _bqgeccSelectors = '''
{
  "searchUrl": "/search/?searchkey={keyword}",
  "bookLinkSelector": ".category-div a[href*=\\"/book/\\"]",
  "titleSelector": "#info h1",
  "authorSelector": "#info p a",
  "introSelector": "#intro, .info-main-intro",
  "chapterListSelector": ".info-chapters a",
  "chapterTitleSelector": ".reader-main h1, .bookname h1",
  "chapterContentSelector": "article#article.content"
}
''';

  /// biqumo.com 选择器配置（base64 加密源，正文 xacywc.omvymw() 同型加密）
  ///
  /// 选择器仅作元数据记录；base64 解密由 BiqugeCrawler._decodeBase64Content 处理。
  static const String _biqumoSelectors = '''
{
  "searchUrl": "/modules/article/search.php?searchkey={keyword}",
  "bookLinkSelector": "#info h1 a",
  "titleSelector": "#info h1",
  "authorSelector": "#info p a",
  "introSelector": "#intro",
  "chapterListSelector": "#list dd a",
  "chapterTitleSelector": ".bookname h1",
  "chapterContentSelector": "#content"
}
''';

  /// bxwxorg.com 选择器配置（明文源，正文 .word_read、标题 .info-main h1）
  ///
  /// 选择器仅作元数据记录；实际抓取由 BiqugeCrawler 的硬编码兜底选择器处理。
  static const String _bxwxorgSelectors = '''
{
  "searchUrl": "/modules/article/search.php?searchkey={keyword}",
  "bookLinkSelector": ".info-main h1 a",
  "titleSelector": ".info-main h1",
  "authorSelector": ".info-main p a",
  "introSelector": "#intro",
  "chapterListSelector": "#list dd a, .chapter-list a",
  "chapterTitleSelector": "h1",
  "chapterContentSelector": ".word_read"
}
''';

  /// bgq99.cc 选择器配置（明文源，#info/.listmain 单页全量目录）
  ///
  /// 2026-11 实测：站内搜索 GET /s?q=（UTF-8）；章节标题为中文数字
  /// （"第一章"），排序依赖 BiqugeCrawler 的中文数字章号解析。
  static const String _bgq99Selectors = '''
{
  "searchUrl": "/s?q={keyword}",
  "bookLinkSelector": "a[href*=\\"/book/\\"]",
  "titleSelector": "#info h1",
  "authorSelector": "#info p a",
  "introSelector": "#intro",
  "chapterListSelector": ".listmain dd a",
  "chapterTitleSelector": "h1",
  "chapterContentSelector": "#content, .showtxt"
}
''';
}
