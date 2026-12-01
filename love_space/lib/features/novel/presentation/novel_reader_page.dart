import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../data/providers/data_providers.dart';
import '../../../data/models/novel.dart';
import '../../../data/models/novel_chapter.dart';
import '../../../data/models/reader_settings.dart';
import '../../../shared/widgets/app_snackbar.dart';
import 'widgets/chapter_list_sheet.dart';
import 'widgets/novel_paginator.dart';
import 'widgets/reader_controls.dart';
import 'widgets/reader_page_mode.dart';
import 'widgets/reader_placeholders.dart';
import 'widgets/reader_scroll_mode.dart';
import 'widgets/reader_settings_sheet.dart';

part 'reader_chapter_fetcher.dart';
part 'reader_interaction.dart';
part 'reader_progress.dart';

/// 距列表底部多少像素内视为"读到章尾"，触发自动追加下一章
const double _appendThreshold = 240;

/// 沉浸式阅读页（核心）
///
/// 支持滚动 / 翻页两种模式，进度按 0..1 记忆。渲染层
/// （ReaderScrollMode/ReaderPageMode）为 StatelessWidget；紧耦合逻辑
/// （抓取/进度/交互）放在 part 文件 mixin 中与主 State 同库，保留私有
/// 可见性。build 不执行副作用（赋值/回调注册已移至 initState 的 listen）。
class NovelReaderPage extends ConsumerStatefulWidget {
  final int novelId;
  final int initialChapterIndex;

  const NovelReaderPage({
    super.key,
    required this.novelId,
    this.initialChapterIndex = 0,
  });

  @override
  ConsumerState<NovelReaderPage> createState() => _NovelReaderPageState();
}

class _NovelReaderPageState extends ConsumerState<NovelReaderPage>
    with _ReaderProgress, _ReaderChapterFetcher, _ReaderInteraction {
  @override
  late final ScrollController _scrollController;
  @override
  late final PageController _pageController;

  @override
  int _currentChapterIndex = 0;
  @override
  bool _showToolbars = true;
  @override
  Novel? _novel;
  @override
  ReaderSettings? _settings;
  @override
  List<NovelChapter> _latestChapters = [];

  @override
  final ValueNotifier<double> _pagePosition = ValueNotifier<double>(0);

  @override
  final ValueNotifier<double> _scrollProgress = ValueNotifier<double>(0);

  /// post-frame 调度守卫（恢复进度 / 抓取正文 / 预取，仅每帧注册一次）
  bool _postFrameScheduled = false;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _currentChapterIndex = widget.initialChapterIndex;
    _scrollController = ScrollController()..addListener(_onScroll);
    _pageController = PageController();
    ref.read(readerSettingsRepositoryProvider).getOrCreate();
    ref.listenManual<AsyncValue<ReaderSettings?>>(
      readerSettingsProvider,
      (prev, next) {
        next.whenData((s) {
          _settings = s;
          _schedulePostFrameWork();
        });
        final keep = next.valueOrNull?.keepScreenOn ?? false;
        if (keep) {
          WakelockPlus.enable();
        } else {
          WakelockPlus.disable();
        }
      },
      fireImmediately: true,
    );
    ref.listenManual<AsyncValue<List<NovelChapter>>>(
      chaptersProvider(widget.novelId),
      (prev, next) {
        next.whenData((list) {
          _latestChapters = [...list]
            ..sort((a, b) => a.chapterIndex.compareTo(b.chapterIndex));
          _schedulePostFrameWork();
        });
      },
      fireImmediately: true,
    );
    ref.read(novelRepositoryProvider).getById(widget.novelId).then((n) {
      if (!mounted) return;
      _novel = n;
      setState(() {});
      _schedulePostFrameWork();
    });
  }

  /// 调度 post-frame 工作（恢复进度 + 按需抓取正文 + 预取下一章）
  ///
  /// 用 _postFrameScheduled 守卫每帧仅注册一次；回调在帧末布局完成后执行。
  /// 由 listen 回调 / _novel 就绪 / _goToChapter / _retryChapter 触发。
  @override
  void _schedulePostFrameWork() {
    if (_postFrameScheduled) return;
    _postFrameScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _postFrameScheduled = false;
      if (!mounted) return;
      final s = _settings;
      final chapters = _latestChapters;
      if (s == null || chapters.isEmpty || _novel == null) return;
      final idx = _currentChapterIndex.clamp(0, chapters.length - 1);
      _maybeRestore(s, idx);
      _ensureChapterContent(chapters, idx);
      _prefetchNextChapter(chapters, idx);
    });
  }

  /// 日间/夜间快捷切换（夜间 → 回日间记忆主题；日间 → 记住当前再进夜间）
  Future<void> _toggleDayNight() async {
    final s = _settings;
    if (s == null) return;
    if (s.bgTheme == 4) {
      s.bgTheme = s.lastDayBgTheme.clamp(0, 3);
    } else {
      s.lastDayBgTheme = s.bgTheme;
      s.bgTheme = 4;
    }
    await ref.read(readerSettingsRepositoryProvider).save(s);
  }

  /// 显式跳章（目录/滑条/上一章/下一章），附带切章提示浮层
  void _jumpToChapter(int index, List<NovelChapter> chapters) {
    _goToChapter(index, chapters);
    if (chapters.isEmpty) return;
    final clamped = index.clamp(0, chapters.length - 1);
    _showChapterToast('第 ${clamped + 1} 章 ${chapters[clamped].title}');
  }

  @override
  Widget build(BuildContext context) {
    final chaptersAsync = ref.watch(chaptersProvider(widget.novelId));
    final settingsAsync = ref.watch(readerSettingsProvider);
    return chaptersAsync.when(
      data: (chapters) {
        final sorted = [...chapters]
          ..sort((a, b) => a.chapterIndex.compareTo(b.chapterIndex));
        final effectiveIndex = sorted.isEmpty
            ? 0
            : _currentChapterIndex.clamp(0, sorted.length - 1);
        return settingsAsync.when(
          data: (settings) => (settings == null)
              ? const Scaffold(
                  body:
                      Center(child: CircularProgressIndicator(strokeWidth: 2)))
              : _buildReader(context, settings, sorted, effectiveIndex),
          loading: () => const Scaffold(
              body: Center(child: CircularProgressIndicator(strokeWidth: 2))),
          error: (_, __) => const Scaffold(body: Center(child: Text('设置加载失败'))),
        );
      },
      loading: () => const Scaffold(
          body: Center(child: CircularProgressIndicator(strokeWidth: 2))),
      error: (_, __) => const Scaffold(body: Center(child: Text('加载失败'))),
    );
  }

  Widget _buildReader(
    BuildContext context,
    ReaderSettings settings,
    List<NovelChapter> chapters,
    int effectiveIndex,
  ) {
    final theme = settings.bgTheme;
    final bg = AppColors.readerBg(theme);
    final textColor = AppColors.readerTextOn(theme);
    final chapter = chapters.isEmpty ? null : chapters[effectiveIndex];
    final content = chapter?.content ?? '';
    final chapterTitle = chapter?.title ?? '';
    final paddingTop = MediaQuery.of(context).padding.top;
    final paddingBottom = MediaQuery.of(context).padding.bottom;

    final Widget readingArea;
    if (settings.pageMode == 0) {
      _syncScrollChapters(settings, chapters, effectiveIndex);
      final showEmpty =
          _scrollChapters.isEmpty || _scrollChapters.first.content.isEmpty;
      readingArea = showEmpty
          ? _buildEmptyContent(settings, textColor, chapterTitle)
          : ReaderScrollMode(
              settings: settings,
              textColor: textColor,
              scrollChapters: _scrollChapters,
              showEndHint: _scrollLastIndex >= chapters.length - 1,
              fetchingNext: _scrollFetchingNext,
              controller: _scrollController,
            );
    } else if (content.isEmpty) {
      readingArea = _buildEmptyContent(settings, textColor, chapterTitle);
    } else {
      readingArea = LayoutBuilder(
        builder: (context, constraints) {
          // 预留每页页脚（页码）高度；首页标题预留由分页器按 fontSize 处理。
          // 另留一行安全边距：吸收字体回退等造成的行高度量残差（实测 ~20px），
          // 保证任何内容下渲染高度不超过分页计算。
          final availWidth = constraints.maxWidth - 48;
          final availHeight = constraints.maxHeight -
              pageFooterHeight -
              settings.fontSize * settings.lineHeight;
          final pages =
              _computePages(content, settings, availWidth, availHeight);
          return NotificationListener<ScrollNotification>(
            onNotification: (n) {
              // 桥接连续页位置给覆盖/无动画转场
              final metrics = n.metrics;
              final p = metrics is PageMetrics ? metrics.page : null;
              if (p != null && _pagePosition.value != p) {
                _pagePosition.value = p;
              }
              return false;
            },
            child: ReaderPageMode(
              settings: settings,
              textColor: textColor,
              backgroundColor: bg,
              pages: pages,
              chapterTitle: chapterTitle,
              pagePosition: _pagePosition,
              isLastChapter: effectiveIndex >= chapters.length - 1,
              controller: _pageController,
              onPageChanged: _onPageChanged,
              onChapterEnd: () =>
                  _handleNextChapterPage(chapters, effectiveIndex),
              onChapterEndRetry: _autoAdvanceFailed
                  ? () => _handleNextChapterPage(chapters, effectiveIndex)
                  : null,
              autoAdvancing: _autoAdvancing,
              autoAdvanceFailed: _autoAdvanceFailed,
            ),
          );
        },
      );
    }

    // 滚动模式：底部悬浮全书进度细条（番茄式），菜单打开时不显示
    final Widget scrollProgressBar = (settings.pageMode == 0 && !_showToolbars)
        ? Positioned(
            left: 24,
            right: 24,
            bottom: paddingBottom + 4,
            child: IgnorePointer(
              child: ValueListenableBuilder<double>(
                valueListenable: _scrollProgress,
                builder: (_, value, __) => LinearProgressIndicator(
                  value: value,
                  minHeight: 2,
                  backgroundColor: textColor.withValues(alpha: 0.15),
                  color: AppColors.accentRose,
                  borderRadius: BorderRadius.circular(1),
                ),
              ),
            ),
          )
        : const SizedBox.shrink();

    return Scaffold(
      backgroundColor: bg,
      body: Stack(
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => _handleRegionTap(
              d.localPosition.dx,
              MediaQuery.of(context).size.width,
            ),
            child: Container(
              color: bg,
              padding: EdgeInsets.only(top: paddingTop, bottom: paddingBottom),
              child: readingArea,
            ),
          ),
          // 亮度遮罩（叠加在正文上、工具栏下，不挡手势）
          if (settings.brightness < 1.0)
            Positioned.fill(
              child: IgnorePointer(
                child: Container(
                  color:
                      Colors.black.withValues(alpha: 1 - settings.brightness),
                ),
              ),
            ),
          if (settings.pageMode == 0) scrollProgressBar,
          if (_showToolbars)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: ReaderTopBar(
                theme: theme,
                bookTitle: _novel?.title ?? '',
                title: chapterTitle,
                onToggleDayNight: _toggleDayNight,
                onBack: () => Navigator.of(context).pop(),
                onOpenChapterList: () => ChapterListSheet.show(
                  context,
                  novelId: widget.novelId,
                  currentIndex: _currentChapterIndex,
                  onSelect: (i) => _jumpToChapter(i, chapters),
                ),
              ),
            ),
          if (_showToolbars)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: ReaderBottomBar(
                theme: theme,
                timeLabel: TimeOfDay.now().format(context),
                overallProgressLabel: chapters.isEmpty
                    ? ''
                    : '全书 ${((((effectiveIndex + _currentRatio()) / chapters.length) * 100)).toStringAsFixed(1)}%',
                chapterCount: chapters.length,
                currentChapter: chapters.isEmpty ? 0 : effectiveIndex,
                onPrev: (chapters.isEmpty || effectiveIndex <= 0)
                    ? null
                    : () => _jumpToChapter(effectiveIndex - 1, chapters),
                onOpenChapterList: () => ChapterListSheet.show(
                  context,
                  novelId: widget.novelId,
                  currentIndex: _currentChapterIndex,
                  onSelect: (i) => _jumpToChapter(i, chapters),
                ),
                onToggleDayNight: _toggleDayNight,
                onSettings: () => ReaderSettingsSheet.show(context),
                onNext:
                    (chapters.isEmpty || effectiveIndex >= chapters.length - 1)
                        ? null
                        : () => _jumpToChapter(effectiveIndex + 1, chapters),
                onSeekChapter: (i) => _jumpToChapter(i, chapters),
              ),
            ),
        ],
      ),
    );
  }
}
