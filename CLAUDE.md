# 以越之名 · 代码规范

> **每次修改本项目的任何代码前，必须先完整阅读本文件。**
>
> 本文档于 2026-11-03 按实际源码全量校准（此前版本严重过时）。

---

## 一、项目概览

**以越之名** 是一款情侣恋爱空间 Flutter 应用：本地优先（Isar），可选双人云同步（腾讯云 SCF + COS），支持应用内自动更新（GitHub Releases）。

### 仓库布局（根目录 ≠ Flutter 根）

```
YiYueZhiMing/
├── love_space/                  # Flutter 应用本体（pubspec.yaml 在这里）
├── serverless/                  # 腾讯云 SCF 云函数（双人同步后端，Node.js）
├── version/<x.y.z>/             # 每次发布：更新日志.md + latest.json + .sha256
├── scripts/build_android_release.ps1   # 构建/发布脚本（GitHub: Aetik-yue/NZY）
├── docs/superpowers/            # 各功能的设计 spec 与实施 plan
└── CLAUDE.md                    # 本文件
```

### 技术栈
| 类别 | 选型 |
|---|---|
| 框架 | Flutter 3.x / Dart 3.5+ |
| 状态管理 | Riverpod (`flutter_riverpod` 2.x) |
| 本地数据库 | Isar (`isar` + `isar_flutter_libs`) |
| 路由 | 底部导航（IndexedStack，5 个 Tab）+ 页面内 push |
| 音乐 | `just_audio`（播放）+ `on_audio_query`（扫描于系统 MediaStore） |
| 网络/爬虫 | `http` + `html` + `charset`（GBK 编码） |
| 云同步 | `http` 直连腾讯云 SCF 函数 URL；封面/照片落 COS |
| 应用更新 | `package_info_plus` + `pub_semver` + `crypto`（SHA-256）+ 原生 MethodChannel |
| 其他 | `wakelock_plus`（阅读器常亮）、`shared_preferences`（本机小状态）、`image_picker` |
| 设计系统 | 暖奶油粉主题，AppColors + AppTextStyles |

### 目录结构（love_space/lib）

```
lib/
├── main.dart                  # 入口：串行初始化 Isar → 爬虫默认配置 → 爬取自愈 → runApp
├── app/
│   ├── app.dart               # MaterialApp 根节点；启动后初始化同步引擎 + 检查更新
│   └── theme/                 # AppColors / AppTextStyles / AppTheme
├── core/                      # 跨层共享工具与常量
│   ├── network/               # AppHttpClient（重试/UA/GBK 检测）/ UserAgentRotator
│   ├── sync/                  # 同步协议层：sync_models / sync_client / scf_sync_client / sync_config
│   └── utils/                 # 问候语 / 日期 / streak / 标签 / 纪念日计算
├── data/
│   ├── models/                # Isar @collection 模型（16 个 schema）
│   ├── database/              # isar_provider / isar_bootstrap / seed_service（仅爬虫默认配置）
│   ├── crawler/               # BaseCrawler / BiqugeCrawler / ContentCleaner / DTO
│   ├── repositories/          # 每模型一个 Repository（CRUD + Stream）+ CrawlRepository 协调器
│   ├── providers/             # data_providers.dart：全局业务 Provider 集中定义
│   └── sync/                  # SyncEngine / SyncMapper / PhotoSyncService / sync_providers
├── features/                  # 14 个业务模块（见下表）
└── shared/                    # MainShell / PillNavBar / AppSnackbar / ConfirmDialog / ImagePickerHelper
```

### 模块职责速览（14 个）
| 模块 | 职责 | 入口 | 关键文件 |
|---|---|---|---|
| home | 问候语、纪念日 Hero 卡、下一个纪念日倒数、每日打卡（幂等+streak）、快捷入口、时光线 | Tab 1「时光」 | `home_page.dart` |
| album | 照片九宫格、分类筛选、照片时间轴、全屏查看器（含云同步） | Tab 2「相册」 | `album_page.dart` / `photo_timeline_page.dart` |
| wishes | 愿望清单、完成统计、完成时可选记录到时光线 | Tab 3「愿望」 | `wishes_page.dart` |
| novel | 书架、搜索/分类浏览、爬虫增量更新、滚动/翻页双模式阅读器 | Tab 4「小说」 | `novel_page.dart` / `novel_reader_page.dart` |
| profile | 情侣头部卡、统计行、同步配对入口、功能卡、全部功能页、设置页 | Tab 5「我的」 | `profile_page.dart` / `settings_page.dart` |
| memo | 待办：快速录入、详细编辑（截止日/优先级/颜色/作者）、完成态切换、搜索、#标签 | 「我的」→ 功能卡 push（非 Tab） | `memo_page.dart` |
| anniversary | 多节点纪念日管理（按月日年度循环、倒数、提前提醒字段） | 首页 Hero 卡 / 全部功能 | `anniversary_page.dart` |
| secrets | 双人私密留言（悄悄话），发送即触发同步、进页全部已读 | 首页 / 全部功能 | `secrets_page.dart` |
| music | 「回忆唱片」：仅识别文件名以 `yyzm` 开头的专属录音；迷你播放条 + 全屏页 + 相册照片轮播封面 | 迷你条 / 我的页 | `music_player_page.dart` |
| pomodoro | 番茄钟（基于截止时间戳的状态机）+ 专注统计 | 首页快捷入口 | `pomodoro_page.dart` |
| games | 打砖块 / 俄罗斯方块 / 公路闪避 + 游戏中心页 | 我的页 → 游戏中心 | `games/` |
| couple_fun | 恋爱测试（双人轮流答题）+ 每日缘分签（纯前端、零持久化） | 全部功能 | `couple_fun/` |
| tools | 随机数 + 秒表（纯 StatefulWidget、零持久化） | 全部功能 | `tools/` |
| update | 应用内自更新：GitHub Releases / 静态镜像 → 下载 → SHA-256 校验 → 原生安装 | 设置页 / 启动自动检查 | `update/` |

> 音乐播放器、番茄钟、游戏、待办都**不是**底部 Tab；新增 Tab 需同时改 `NavTab` 枚举、`MainShell.children`、`NavTabX.label/icon`。

---

## 二、架构规范

### 2.1 分层原则（严格遵守）

```
UI 层 (features/*/presentation/)
    ↓ 调用
Provider 层 (data/providers/ 或模块内 providers/)
    ↓ 调用
数据层 (data/repositories/)
    ↓ 操作
数据库 (Isar)
```

- ❌ **禁止**在 Widget 中直接操作 Isar 实例
- ❌ **禁止**跨层调用（如 `core/` import `data/repositories/`）
- ✅ Widget 只通过 `ref.watch` / `ref.read` 与 Provider 交互
- ✅ Provider 调用 Repository，Repository 操作 Isar
- ✅ Repository 暴露 `Stream<T>` 供 Provider 监听，实现 UI 自动刷新

### 2.2 Riverpod 使用规范

**Provider 定义位置：**
- 通用业务 Provider（数据流、筛选状态、衍生计算）**全部集中在** `lib/data/providers/data_providers.dart`
- **允许**在模块目录内定义自成体系的 Provider（既有约定，勿再扩散）：
  - `features/music/providers/`（播放后端、播放器、曲库扫描）
  - `features/update/application/app_update_controller.dart`（更新控制器）
  - `data/sync/sync_providers.dart`（同步客户端、引擎、照片同步、同步状态）

```dart
// ✅ 正确：Repository Provider
final wishRepositoryProvider =
    Provider((ref) => WishRepository(ref.watch(isarProvider)));

// ✅ 正确：Stream Provider（自动刷新 UI）
final wishesProvider = StreamProvider<List<Wish>>(
    (ref) => ref.watch(wishRepositoryProvider).watchAll());

// ✅ 正确：StateProvider（简单状态）
final currentTabProvider = StateProvider<NavTab>((ref) => NavTab.home);
```

**Widget 中消费：** 必须处理 `AsyncValue` 的三种状态（`data` / `loading` / `error`）。

**禁止：**
- ❌ 在 Widget 中 `await` 后不使用 `context.mounted` 检查
- ❌ 在 `build()` 中调用 `ref.read()` 执行副作用（写入数据库等）
- ❌ 创建全局单例替代 Riverpod Provider

### 2.3 Isar 模型规范

```dart
import 'package:isar/isar.dart';

part 'wish.g.dart';  // build_runner 生成

@collection
class Wish {
  Id id = Isar.autoIncrement;  // 自增主键

  String title = '';           // 有默认值用初始化
  String? description;         // 可空用 ?
  bool done = false;
  DateTime? dueDate;
  DateTime createdAt = DateTime.now();

  @Enumerated(EnumType.name)   // 枚举存字符串
  Priority priority = Priority.none;
}
```

**当前 16 个 Schema**（`isar_provider.dart` 的 `isarSchemas` 集中注册）：
`Wish` / `TimelineEvent` / `AlbumPhoto` / `CheckIn` / `AppSettings` / `Anniversary` / `Novel` / `NovelChapter` / `ReaderSettings` / `NovelSource` / `CrawlConfig` / `CrawlLog` / `Memo` / `SecretMessage` / `PomodoroSettings` / `FocusSession`

**云同步字段三件套**：参与同步的 7 类数据模型（Wish/TimelineEvent/CheckIn/Anniversary/AlbumPhoto/Memo/SecretMessage）必须带：
```dart
String? cloudId;      // 云端文档 id，null = 未同步
DateTime? updatedAt;  // LWW 冲突解决时间戳（写操作时盖 now）
String? ownerId;      // 云端用户 id（本机创建为 null）
```
`AlbumPhoto` 额外有 `cloudPath`（COS 对象名）。**新增可同步数据模型时必须照此办理，并在 `SyncDataType` / `SyncMapper` / `SyncEngine` 登记。**

**命名约定：** 模型类名大驼峰单数；Isar 访问器以 `.g.dart` 生成为准（注意 `wishs` / `anniversarys` / `memos` 等不规则复数）。

### 2.4 Repository 规范

每个 Repository 必须提供：`getAll()` / `watchAll()`（`fireImmediately: true`）/ `add` / `update` / `delete`（可选 `getById`）。所有写操作包裹 `_isar.writeTxn()`；Repository 不处理 UI 逻辑（不 import Flutter Widget）。

**约定的例外：**
- `RacingScoreRepository` 用 SharedPreferences（本机单一最高分），不涉及 Isar
- `CrawlRepository` 是协调器：聚合 5 个子仓库，负责搜索/加书/增量更新/按需抓章（含缓存、取消令牌、有界并发、失败回滚），自身不直接写库

### 2.5 启动与种子数据规范

- `main()` 串行执行：`openAppIsar` → `SeedService.ensureCrawlDefaults` → `SeedService.cleanupLegacySeedData`（一次性，精确匹配删除旧版假数据并把 cloudId 加入同步墓碑队列）→ `NovelRepository.recoverInterruptedCrawls` → `runApp`
- **应用不写入任何用户数据种子。** 打卡、时光线、待办、纪念日、设置一律由用户在应用内产生。
- `SeedService` 只负责幂等写入/迁移小说爬取源与默认爬取配置（功能性配置，非用户数据）。
- 设置未配置是合法状态：`AppSettings.partner1Name/partner2Name` 默认 `''`，`togetherSince` 可空；UI 必须有「未设置」引导文案（首页 Hero 卡 → 设置页）。
- ❌ 禁止新增「开箱即有假数据」的种子逻辑。
- ❌ 禁止在 `Isar.open` 失败时删除数据库（`isar_bootstrap.dart` 有明确注释与测试守护）。

---

## 三、UI 编码规范

### 3.1 Widget 类型选择
| 场景 | 使用 |
|---|---|
| 需要读取/监听 Provider | `ConsumerWidget` |
| 需要 StatefulWidget 特性（TextEditingController 等） | `ConsumerStatefulWidget` |
| 纯展示、无 Provider 依赖 | `StatelessWidget` |

### 3.2 交互组件规范

```dart
// ✅ 无 onTap 的容器用 GestureDetector + HitTestBehavior.opaque
GestureDetector(
  onTap: () => _handleTap(context, ref),
  behavior: HitTestBehavior.opaque,
  child: Container(...),
)
```

**表单弹窗：** `showModalBottomSheet(isScrollControlled: true)` + `MediaQuery.viewInsets.bottom` 键盘避让。

**异步后检查 mounted：** `if (!context.mounted) return;` / `if (!mounted) return;`

### 3.3 反馈规范
- 统一使用 `AppSnackbar.show` / `AppSnackbar.showUndo`，禁止 Widget 层直接调 `ScaffoldMessenger`
- 删除操作必须：确认对话框 → 删除 → `showUndo` 撤销
- **删除可同步数据时必须成对处理云同步**：删除后 `syncEngine.markDeleted(cloudId)`；撤销时 `restoreDeleted(cloudId)` + 恢复记录

### 3.4 空状态处理
数据为空时显示友好提示 + 操作引导（图标 + 文案 + 按钮），不得直接留白。

---

## 四、命名规范

### 4.1 文件命名
- 全部 **snake_case**，文件名清晰表达内容：`add_wish_sheet.dart`、`wish_repository.dart`
- 页面：`xxx_page.dart`；底部表单：`xxx_sheet.dart`；私有子组件可放在同文件（下划线前缀）

### 4.2 代码命名
| 类型 | 规范 | 示例 |
|---|---|---|
| 类名 | 大驼峰 | `WishRepository`, `AddWishSheet` |
| 方法名 | 小驼峰 | `watchAll()`, `toggleDone()` |
| 私有成员 | 下划线前缀 | `_isar`, `_handleTap()` |
| 常量 | lowerCamelCase | `accentRose`, `bgPrimary` |
| Provider | 小驼峰 + Provider 后缀 | `wishesProvider`, `currentTabProvider` |
| 枚举值 | 小驼峰 | `PhotoCategory.travel` |

页面内私有子 Widget 用下划线前缀：`class _CheckinCard extends ConsumerStatefulWidget`。

---

## 五、设计系统使用规范

### 5.1 颜色 — 禁止硬编码
```dart
// ✅
color: AppColors.accentRose
// ❌
color: Color(0xFFFF6B9D) / Colors.pink
```
新颜色必须先加到 `lib/app/theme/app_colors.dart`。现有令牌包括：背景/强调/文字/边框/阴影、渐变组、圆角（`radiusCard`/`radiusButton`/`radiusMd`/`radiusSm`/`radiusXs`/`radiusPill`/`radiusTab`/`radiusSheet`）、间距（`spacing2xs`~`spacing2xl`），以及阅读器 5 套背景、游戏与公路闪避专用色板。

### 5.2 文字样式 — 禁止内联定义
`Text('标题', style: AppTextStyles.titleMedium)`；特殊单次场景才允许 `copyWith` 微调字号。新样式先加到 `app_text_styles.dart`。

### 5.3 圆角/阴影 — 使用设计令牌
```dart
borderRadius: BorderRadius.circular(AppColors.radiusCard)
// ❌ BorderRadius.circular(13)
```

---

## 六、import 规范

### 6.1 分组顺序（每组空一行）
```dart
// 1. Dart SDK
import 'dart:async';
import 'dart:io';

// 2. 第三方包
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// 3. 项目内（相对路径）
import '../../../app/theme/app_colors.dart';
import '../../../data/providers/data_providers.dart';
```

### 6.2 路径规范
- 项目内 import 使用**相对路径**（不用 `package:love_space/...`，测试除外——测试可用 package 路径）
- 深层引用不超过 4 级 `../`，超过考虑提升到 `shared/` 或 `core/`

---

## 七、注释规范

- 类定义、公开方法用文档注释 `///`；非显而易见的逻辑解释 **为什么**
- `TODO` 标记待办：`// TODO: 待实现 xxx`
- 禁止无意义注释（如 `/// 构造函数`）
- 修改既有行为时，同步更新对应注释（避免注释漂移）

---

## 八、异步处理规范

```dart
// AsyncValue 三态
final data = ref.watch(wishesProvider);
return data.when(
  data: (list) => _buildList(list),
  loading: () => const Center(child: CircularProgressIndicator(strokeWidth: 2)),
  error: (err, stack) => Center(child: Text('加载失败')),
);

// try-catch + 用户反馈
try {
  await repository.add(item);
  if (mounted) {
    Navigator.of(context).pop();
    AppSnackbar.show(context, '添加成功');
  }
} catch (e) {
  debugPrint('[PageName] 操作失败: $e');
  if (mounted) AppSnackbar.show(context, '操作失败，请重试');
}
```

- 错误日志统一 `debugPrint`，禁止 `print`
- 需要撤销的异步回调（Snackbar Undo）必须在**排定撤销时**捕获目标对象/仓库实例，不得在执行时依赖页面 `context` 或重算「今天」

---

## 九、测试规范

### 9.1 测试目录（与实际模块对应，共 33 个文件）
```
test/
├── widget_test.dart                 # 冒烟测试：统一 provider override + 4 个用例
├── core/                            # streak / greeting / anniversary_utils 纯函数
├── crawler/                         # BiqugeCrawler 解析与清洗
├── database/                        # isar_bootstrap 防删库守护
├── repositories/                    # 内存 Isar 仓库测试 + racing score
├── sync/                            # sync_engine / scf_sync_client
├── update/                          # 更新控制器 / 下载器 / 版本源 / 发布模型
├── music/                           # 播放器控制器 / 曲库 / 权限时机 / 组件（7 个文件）
├── games/                           # breakout / tetris / racing（6 个文件）
├── pomodoro/                        # 计时状态机
├── novel/                           # 分页算法
├── memo/                            # 待办页面
├── couple_fun/                      # 模型 + 页面
└── platform/                        # AndroidManifest / MainActivity 配置守卫
```

### 9.2 Provider 测试覆盖
修改任何被页面 `watch` 的 Provider 后，必须同步更新 `widget_test.dart` 的 override 列表。新增可同步/原生依赖的 Provider 尤其容易漏。

### 9.3 Repository 测试
新增 Repository 方法时必须写单测。注意：`data_repositories_test.dart` 在 Isar 原生库不可用时会 `markTestSkipped`——若怀疑测试「静默通过」，先确认 Isar core 能加载。

### 9.4 计时类逻辑测试
番茄钟等时间相关逻辑必须通过注入时钟（`setClockForTesting`）测试，禁止真实 sleep；音频/HTTP 用 Fake/手工替身，不引入 mock 库。

### 9.5 完成标准
提交前必须：`dart format` → `flutter analyze` 0 问题 → `flutter test` 全绿。

---

## 十、禁止事项（红线）

| 禁止 | 正确做法 |
|---|---|
| 在 Widget 中直接操作 Isar | 通过 Repository → Provider |
| 硬编码颜色/字号 | 使用 AppColors / AppTextStyles |
| `print()` 输出调试 | 使用 `debugPrint()` |
| 在 `build()` 中执行副作用 | 在 `onTap` / `initState` 中执行 |
| 异步操作后不检查 `mounted` | `if (!context.mounted) return;` |
| Widget 层直接用 `ScaffoldMessenger` | 使用 `AppSnackbar.show()` / `showUndo()` |
| 删除可同步数据不通知同步引擎 | `markDeleted` / `restoreDeleted` 成对使用 |
| 应用启动写入用户数据种子 | 只写功能性配置（爬虫源/爬取配置） |
| 超过 300 行的 Widget 文件 | 拆分子 Widget（存量超限文件逐步拆分，新代码不得再超） |
| 超过 3 层嵌套的 if/for | 提取方法或 early return |
| 魔法数字（圆角、间距等） | 使用设计令牌 / `SizedBox(height: 8/12/16/24)` |
| `var` 声明（类型明显时） | 精确类型或 `final` |

---

## 十一、新增功能 Checklist

- [ ] 是否需要在 `data/models/` 新增/修改模型？需要则跑 `dart run build_runner build --delete-conflicting-outputs`，并在 `isarSchemas` 注册
- [ ] 若数据需双人同步：模型加 `cloudId/updatedAt/ownerId` 三件套，并在 `SyncDataType`/`SyncMapper`/`SyncEngine` 登记
- [ ] 是否需要在 `data/repositories/` 新增方法？是否补了单测？
- [ ] 是否需要在 `data_providers.dart`（或模块 providers/）新增 Provider？
- [ ] 是否需要 `shared/widgets/` 新增可复用组件？
- [ ] `AsyncValue` 三态是否处理？
- [ ] 异步后是否检查 `mounted`？
- [ ] 用户反馈是否使用 `AppSnackbar`？
- [ ] 删除操作是否有确认 + 撤销（+ 云同步 markDeleted/restoreDeleted）？
- [ ] 空状态是否有友好提示？「未设置」状态是否有引导？
- [ ] 颜色/样式/圆角是否使用设计系统？
- [ ] `widget_test.dart` 的 override 是否同步更新？
- [ ] 新文件是否有 `part '*.g.dart'`（Isar 模型）？
- [ ] 是否误加了种子/假数据？**不允许**。

---

## 十二、跨模块约定

### 12.1 云同步（core/sync + data/sync + serverless/）
- 同步 7 类业务数据 + 照片文件；60 秒轮询；LWW（`updatedAt` 新者胜）+ 墓碑删除
- 本地删除 → `markDeleted(cloudId)`；撤销 → `restoreDeleted(cloudId)` + 恢复记录
- `SyncEngine.syncOnce()` 顺序固定：先清待删队列 → 拉取对账 → 推送本地改动
- 未配置（`--dart-define=SYNC_API_URL/SYNC_SECRET` 缺失）或未配对时静默降级纯本地，**任何同步错误不得中断本地功能**
- 照片：本地文件在 `documents/photos/`，云端对象名 `<roomCode>-<cloudId>.jpg`；本机删除记录后延迟 8 秒复查引用再清理文件（撤销会取消清理任务）；同步收到对方墓碑删除时立即清理本地文件（无撤销窗口）
- 云函数代码在 `serverless/index.js`，修改后同步其 `index.test.js`

### 12.2 应用内更新（features/update + scripts/）
- 版本唯一来源：`love_space/pubspec.yaml` 的 `version: x.y.z+build`
- 发布：`scripts/build_android_release.ps1`（可加 `-Publish`）→ 产物进 `version/<x.y.z>/` → GitHub Release（仓库 `Aetik-yue/NZY`）
- APK 必须带 SHA-256 校验；原生安装走 MethodChannel `com.lovespace.love_space/update`，路径白名单限定 `cacheDir/love_updates/update.apk`
- 更新日志 `version/<x.y.z>/更新日志.md` 三段式：功能变更 / 升级兼容性 / 验证范围

### 12.3 小说爬虫（data/crawler + CrawlRepository）
- 多镜像源（笔趣阁系列 + bgq99），搜索三级降级 + 缓存；正文清洗走 `ContentCleaner`
- 搜索端点按源定制：jieqi 系 `/search.php` 必须 **GBK 编码**关键词，bqge/bgq99 为 GET + UTF-8（2026-11 实测；POST `/search.html` 已 404）
- 章节标题支持中文数字（"第一百九十九章"），排序必须走稳定排序（`_sortChaptersStable`，Dart sort 不稳定）
- 目录抓取优先解析分页导航得总页数（`ml_{N}.html` / `/index/{id}/{N}/`）按已知页数滑窗并发，无导航时退回"连续空页"探测
- 源健康度（纯内存）：连续失败 ≥2 次（15 分钟内）的源在 `_orderSources` 降级到末尾
- 阅读器空章节/本源失败时走 `fetchChapterContentFor` 跨源兜底（按书名+章号在其他启用源找回，写库仍由阅读器完成）
- 增量更新依赖 `NovelChapter.sourceChapterId` 去重 + 章节索引规范重排
- 任何抓取失败必须可回滚（半成品小说/章节不得残留）
- 请求统一走 `AppHttpClient`（**按 host** 限速/重试/退避/UA 轮换/GBK 检测；默认间隔 250ms、重试 2 次）

### 12.4 游戏模块（features/games）
- 结构：纯 Dart 模型/引擎（可测试）→ 页面 State + `Ticker` 帧循环 → `CustomPainter`
- 帧循环首行检查 `mounted`；丢弃异常大 `dt`（后台恢复）；锁竖屏
- 公路闪避唯一使用持久化（SharedPreferences 最高分）；游戏内状态可不走 Riverpod

### 12.5 音乐模块（features/music）
- 只扫描文件名以 `yyzm` 开头的专属录音（`MusicFilenamePolicy`）
- 播放后端经 `AudioBackend` 抽象 + `audioBackendProvider` 注入（生产 `JustAudioBackend`，测试 `FakeAudioBackend`）
- 权限只在打开音乐页时请求；日志不得输出本地文件路径
- 全屏页以“唱片封套 + 相册照片轮播”为主视觉；封套、环境背景、圆形/胶囊控件统一放在 `music_player_surface.dart`，颜色走 AppColors 音乐令牌
- 封面轮播时序与播放控制器竞态逻辑不属于纯 UI 美化范围；改动须保留“暂停冻结、切歌换照、12 秒轮播”和迷你条滑动关闭行为

---

## 十三、常见问题

### Q: 如何添加新的页面/Tab？
1. `NavTab` 枚举加值（`shared/widgets/pill_nav_bar.dart`）
2. `NavTabX` 补 `label` / `icon`
3. `MainShell.children` 加页面（IndexedStack 预构建全部 Tab，注意 widget_test override）
4. 非 Tab 页面直接 `Navigator.push(MaterialPageRoute(...))`，并从「我的」页或全部功能页挂入口

### Q: 如何添加新的数据模型？
1. `data/models/` 创建 `@collection` 类（有默认值优先用初始化而非 `late`）
2. `dart run build_runner build --delete-conflicting-outputs`
3. 创建 `XxxRepository`（`writeTxn` + `watch(fireImmediately: true)`）
4. `data_providers.dart` 添加 Repository / Stream / 衍生 Provider
5. `isar_provider.dart` 的 `isarSchemas` 注册 Schema
6. 需同步则在同步三层登记；**不要**加种子数据
7. 补测试 + 更新 widget_test override

### Q: 如何添加新的交互功能？
1. 确认 Repository 有所需 CRUD；同步数据记得 markDeleted 等约定
2. Provider 层加状态（若简单状态用 StateProvider）
3. 表单 Widget 放 `features/*/presentation/widgets/`
4. `showModalBottomSheet`（`isScrollControlled: true`）或 `showDialog`
5. 提交后 Repository + `AppSnackbar`；删除走确认 + Undo
6. 补充测试

---

> **本规范是活的文档。发现更好的模式时，更新本文件并同步到全项目。**
