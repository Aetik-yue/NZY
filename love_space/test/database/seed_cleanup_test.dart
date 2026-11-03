// 旧种子数据一次性清理测试
//
// 验证：只删除可精确识别的旧种子记录，真实数据保留；
// 已同步种子记录的 cloudId 进入云端墓碑队列；迁移只执行一次。
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:love_space/data/database/seed_service.dart';
import 'package:love_space/data/models/album_photo.dart';
import 'package:love_space/data/models/anniversary.dart';
import 'package:love_space/data/models/check_in.dart';
import 'package:love_space/data/models/memo.dart';
import 'package:love_space/data/models/timeline_event.dart';

Future<Isar> _openIsar(String directory) {
  return Isar.open(
    [
      CheckInSchema,
      TimelineEventSchema,
      MemoSchema,
      AnniversarySchema,
      AlbumPhotoSchema,
    ],
    directory: directory,
    name: 'seed_cleanup_test',
  );
}

void main() {
  late Isar isar;
  late Directory testDirectory;
  var isarOpened = false;

  setUpAll(() async {
    await Isar.initializeIsarCore(download: true);
    testDirectory = await Directory.systemTemp.createTemp('love_space_seed_');
  });

  setUp(() async {
    isarOpened = false;
    try {
      isar = await _openIsar(testDirectory.path);
      isarOpened = true;
      SharedPreferences.setMockInitialValues({});
    } catch (_) {
      isarOpened = false;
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

  test('清理旧种子记录、保留真实数据、同步墓碑入队且只执行一次', () async {
    if (!isarOpened) {
      markTestSkipped('Isar 原生库不可用，跳过种子清理测试');
      return;
    }
    final now = DateTime.now();
    await isar.writeTxn(() async {
      // 旧种子打卡（updatedAt/note 均为空）
      await isar.checkIns.put(CheckIn()
        ..date = now.subtract(const Duration(days: 5))
        ..updatedAt = null
        ..note = null);
      // 已被同步回填的旧种子打卡：保守保留
      await isar.checkIns.put(CheckIn()
        ..date = now.subtract(const Duration(days: 4))
        ..updatedAt = now
        ..note = null);
      // 真实打卡（带备注）
      await isar.checkIns.put(CheckIn()
        ..date = now
        ..updatedAt = now
        ..note = '今天很忙');

      // 旧种子时光线（一条已同步，需墓碑）
      await isar.timelineEvents.put(TimelineEvent()
        ..date = DateTime(2024, 5, 20)
        ..title = '表白纪念日'
        ..description = '那天下着小雨，你说了"我愿意"'
        ..dotColorValue = 0xFFFF6B9D
        ..cloudId = 'timeline-cloud');
      await isar.timelineEvents.put(TimelineEvent()
        ..date = DateTime(2024, 8, 8)
        ..title = '第一次旅行'
        ..description = '去了海边，一起看了日落与星空'
        ..dotColorValue = 0xFFFF8FB1);
      // 同名但不同描述的真实事件：精确匹配不命中，必须保留
      await isar.timelineEvents.put(TimelineEvent()
        ..date = DateTime(2025, 1, 1)
        ..title = '第一次旅行'
        ..description = '我们自己的旅行记录'
        ..dotColorValue = 0xFFFF8FB1);

      // 旧种子待办（一条已同步，需墓碑）
      await isar.memos.put(Memo()
        ..content = '第一次牵手的那天，心跳得好快 💕'
        ..author = 1
        ..isPinned = true
        ..colorValue = 0xFFFF8FB1
        ..createdAt = now.subtract(const Duration(days: 30))
        ..done = false
        ..priority = TodoPriority.none
        ..cloudId = 'memo-cloud');
      await isar.memos.put(Memo()
        ..content = '一起去北海道看雪！#旅行计划'
        ..author = 2
        ..isPinned = false
        ..colorValue = 0xFFFFD1BF
        ..createdAt = now.subtract(const Duration(days: 15))
        ..done = false
        ..priority = TodoPriority.none);
      await isar.memos.put(Memo()
        ..content = '记得买牛奶和面包 #购物'
        ..author = 1
        ..isPinned = false
        ..colorValue = 0xFFFF8FB1
        ..createdAt = now.subtract(const Duration(hours: 3))
        ..done = false
        ..priority = TodoPriority.none);
      // 真实待办
      await isar.memos.put(Memo()
        ..content = '真实的待办 #生活'
        ..author = 1
        ..isPinned = false
        ..colorValue = 0xFFFF8FB1
        ..createdAt = now
        ..done = false
        ..priority = TodoPriority.high);

      // 旧种子纪念日（已同步，需墓碑）
      await isar.anniversarys.put(Anniversary()
        ..title = '我们在一起'
        ..date = DateTime(2025, 10, 16)
        ..note = '故事的开始'
        ..colorValue = 0xFFFF6B9D
        ..remindEnabled = true
        ..remindDays = 3
        ..createdAt = now
        ..cloudId = 'anniv-cloud');
      // 同名但自定义备注的真实纪念日：必须保留
      await isar.anniversarys.put(Anniversary()
        ..title = '我们在一起'
        ..date = DateTime(2025, 10, 16)
        ..note = '我们自己写的备注'
        ..colorValue = 0xFFFF6B9D
        ..remindEnabled = false
        ..remindDays = 0
        ..createdAt = now);
    });

    await SeedService.cleanupLegacySeedData(isar);

    // 打卡：只删从未编辑/同步的种子，其余保留
    final checkins = await isar.checkIns.where().findAll();
    expect(checkins, hasLength(2));
    expect(checkins.any((c) => c.note == '今天很忙'), isTrue);
    expect(
      checkins.any((c) => c.updatedAt != null && c.note == null),
      isTrue,
    );

    // 时光线：两条种子删除，自定义描述的保留
    final timelines = await isar.timelineEvents.where().findAll();
    expect(timelines, hasLength(1));
    expect(timelines.first.description, '我们自己的旅行记录');

    // 待办：3 条种子删除，真实待办保留
    final memos = await isar.memos.where().findAll();
    expect(memos, hasLength(1));
    expect(memos.first.content, '真实的待办 #生活');

    // 纪念日：种子删除，自定义备注保留
    final anniversaries = await isar.anniversarys.where().findAll();
    expect(anniversaries, hasLength(1));
    expect(anniversaries.first.note, '我们自己写的备注');

    // 云端墓碑队列
    final prefs = await SharedPreferences.getInstance();
    final pending = prefs.getStringList('sync_pending_deletes') ?? [];
    expect(
      pending.toSet(),
      containsAll(<String>{'timeline-cloud', 'memo-cloud', 'anniv-cloud'}),
    );

    // 只执行一次：再次插入同形记录后重复调用不会再删
    await isar.writeTxn(() async {
      await isar.memos.put(Memo()
        ..content = '记得买牛奶和面包 #购物'
        ..author = 1
        ..isPinned = false
        ..colorValue = 0xFFFF8FB1
        ..createdAt = now
        ..done = false
        ..priority = TodoPriority.none);
    });
    await SeedService.cleanupLegacySeedData(isar);
    expect(await isar.memos.where().findAll(), hasLength(2));
  });
}
