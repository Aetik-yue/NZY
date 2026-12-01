import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../data/models/reader_settings.dart';
import 'novel_paginator.dart';
import 'reader_placeholders.dart';

/// 翻页模式阅读区渲染（纯展示 StatelessWidget）
///
/// PageView.builder：itemCount = pages.length + (isLastChapter ? 0 : 1)，
/// 末页为"下一章"哨兵页（ReaderChapterEndPage）。分页缓存留主 State。
///
/// 排版：首页顶部渲染章节标题（高度与分页预留一致）、正文按段两端对齐
/// 渲染、每页底部居中页码。页与页的转场支持三档动画（animStyle）：
/// 0=平移（PageView 原生）/ 1=覆盖（下层静止、新页带阴影盖入）/ 2=无
/// （页面原地切换）。动画由 [pagePosition]（连续页位置 0..n）驱动。
class ReaderPageMode extends StatelessWidget {
  final ReaderSettings settings;
  final Color textColor;

  /// 页面背景色（覆盖/无动画模式下页面需不透明才能遮挡下层）
  final Color backgroundColor;
  final List<String> pages;

  /// 章节标题（首页正文顶部渲染；空串不渲染）
  final String chapterTitle;

  /// 当前连续页位置（PageView metrics.page），驱动非平移动画
  final ValueListenable<double> pagePosition;

  final bool isLastChapter;
  final PageController controller;
  final ValueChanged<int> onPageChanged;
  final VoidCallback onChapterEnd;
  final VoidCallback? onChapterEndRetry;
  final bool autoAdvancing;
  final bool autoAdvanceFailed;

  const ReaderPageMode({
    super.key,
    required this.settings,
    required this.textColor,
    required this.backgroundColor,
    required this.pages,
    required this.chapterTitle,
    required this.pagePosition,
    required this.isLastChapter,
    required this.controller,
    required this.onPageChanged,
    required this.onChapterEnd,
    this.onChapterEndRetry,
    required this.autoAdvancing,
    required this.autoAdvanceFailed,
  });

  @override
  Widget build(BuildContext context) {
    final itemCount = pages.length + (isLastChapter ? 0 : 1);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return PageView.builder(
          controller: controller,
          itemCount: itemCount,
          onPageChanged: (page) {
            if (page < pages.length) {
              onPageChanged(page);
            } else {
              onChapterEnd();
            }
          },
          itemBuilder: (_, i) {
            if (i >= pages.length) {
              return ReaderChapterEndPage(
                autoAdvancing: autoAdvancing,
                autoAdvanceFailed: autoAdvanceFailed,
                textColor: textColor,
                onRetry: onChapterEndRetry,
              );
            }
            final page = _buildContentPage(context, i);
            return AnimatedBuilder(
              animation: pagePosition,
              builder: (_, __) =>
                  _applyTransition(context, i, pagePosition.value, width, page),
            );
          },
        );
      },
    );
  }

  /// 正文页：首页章节标题 + 按段两端对齐正文 + 底部页码
  ///
  /// 高度与分页器约定一致：垂直 padding 由外层提供，标题块高度为
  /// [firstPageHeaderHeight]，页脚为 [pageFooterHeight]。
  Widget _buildContentPage(BuildContext context, int index) {
    final showHeader = index == 0 && chapterTitle.isNotEmpty;
    final headerHeight = firstPageHeaderHeight(settings.fontSize);
    final paragraphs = _buildParagraphs(pages[index]);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showHeader)
            SizedBox(
              height: headerHeight,
              child: Align(
                alignment: Alignment.bottomLeft,
                child: Text(
                  chapterTitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: settings.fontSize + 6,
                    height: 1.5,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                    fontFamily: AppTextStyles.cjkFontFamily,
                  ),
                ),
              ),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: paragraphs,
            ),
          ),
          SizedBox(
            height: pageFooterHeight,
            child: Center(
              child: Text(
                '${index + 1} / ${pages.length}',
                style: AppTextStyles.caption.copyWith(
                  color: textColor.withValues(alpha: 0.55),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 按段（`\n`）渲染整页正文，段间 paragraphSpacing，两端对齐
  ///
  /// 空段也渲染等高的空 Text（与分页器的空行盒高度一致，保证不溢出）。
  List<Widget> _buildParagraphs(String pageText) {
    final parts = pageText.split('\n');
    return [
      for (var i = 0; i < parts.length; i++) ...[
        if (i > 0) SizedBox(height: settings.paragraphSpacing),
        Text(
          parts[i],
          textAlign: TextAlign.justify,
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            fontSize: settings.fontSize,
            height: settings.lineHeight,
            color: textColor,
            fontFamily: AppTextStyles.cjkFontFamily,
          ),
        ),
      ],
    ];
  }

  /// 按 animStyle 应用页转场变换
  ///
  /// 平移：不加变换（PageView 原生）。
  /// 覆盖：下层页补偿静止，新页自右侧滑入并带左缘阴影。
  /// 无：所有页补偿到原位，按 round(p) 硬切换（近于瞬时换页）。
  Widget _applyTransition(
    BuildContext context,
    int index,
    double p,
    double width,
    Widget child,
  ) {
    switch (settings.animStyle) {
      case 1:
        final dx = index <= p.floor() ? (p - index) * width : 0.0;
        final coverProgress = (index - p).clamp(0.0, 1.0); // 1=完全在右侧外，0=完全盖住
        return Transform.translate(
          offset: Offset(dx, 0),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: backgroundColor,
              boxShadow: [
                BoxShadow(
                  color: Colors.black
                      .withValues(alpha: 0.35 * (1 - coverProgress)),
                  blurRadius: 12,
                  offset: const Offset(-6, 0),
                ),
              ],
            ),
            child: child,
          ),
        );
      case 2:
        final dx = (p - index) * width;
        final visible = index == p.round();
        return Opacity(
          opacity: visible ? 1 : 0,
          child: Transform.translate(
            offset: Offset(dx, 0),
            child: ColoredBox(color: backgroundColor, child: child),
          ),
        );
      default:
        return child;
    }
  }
}
