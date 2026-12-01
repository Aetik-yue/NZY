import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';

/// 阅读器顶部工具栏（返回 / 书名+章节名 / 夜间切换 / 目录）
///
/// 视觉对标番茄/起点：居中两行（小字书名 + 主字章节名），右侧快捷切换。
class ReaderTopBar extends StatelessWidget {
  final int theme;
  final String bookTitle;
  final String title;

  /// 夜间/日间快捷切换（图标按当前主题显示太阳或月亮）
  final VoidCallback onToggleDayNight;
  final VoidCallback onBack;
  final VoidCallback onOpenChapterList;

  const ReaderTopBar({
    super.key,
    required this.theme,
    required this.bookTitle,
    required this.title,
    required this.onToggleDayNight,
    required this.onBack,
    required this.onOpenChapterList,
  });

  @override
  Widget build(BuildContext context) {
    final textColor = AppColors.readerTextOn(theme);
    final isNight = theme == 4;
    final paddingTop = MediaQuery.of(context).padding.top;
    return Container(
      padding: EdgeInsets.only(
        top: paddingTop + 8,
        bottom: 8,
        left: 8,
        right: 8,
      ),
      color: AppColors.readerBg(theme).withValues(alpha: 0.96),
      child: Row(
        children: [
          IconButton(
            icon: Icon(Icons.arrow_back_rounded, color: textColor),
            onPressed: onBack,
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (bookTitle.isNotEmpty)
                  Text(
                    bookTitle,
                    style: AppTextStyles.label.copyWith(
                      color: textColor.withValues(alpha: 0.6),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                Text(
                  title,
                  style: AppTextStyles.body.copyWith(
                    color: textColor,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: isNight ? '切换日间' : '切换夜间',
            icon: Icon(
              isNight ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
              color: textColor,
            ),
            onPressed: onToggleDayNight,
          ),
          IconButton(
            icon: Icon(Icons.format_list_bulleted_rounded, color: textColor),
            onPressed: onOpenChapterList,
          ),
        ],
      ),
    );
  }
}

/// 阅读器底部主菜单（番茄式：图标主行 + 跳章滑条 + 时间/进度信息行）
class ReaderBottomBar extends StatelessWidget {
  final int theme;

  /// 信息行左侧：当前时间（打开菜单时定格）
  final String timeLabel;

  /// 信息行右侧：全书进度（如 "12.3%"）
  final String overallProgressLabel;
  final int chapterCount;
  final int currentChapter;
  final VoidCallback? onPrev;
  final VoidCallback onOpenChapterList;
  final VoidCallback onToggleDayNight;
  final VoidCallback onSettings;
  final VoidCallback? onNext;

  /// 拖动滑块结束时按目标章序号跳章
  final ValueChanged<int> onSeekChapter;

  const ReaderBottomBar({
    super.key,
    required this.theme,
    required this.timeLabel,
    required this.overallProgressLabel,
    required this.chapterCount,
    required this.currentChapter,
    required this.onPrev,
    required this.onOpenChapterList,
    required this.onToggleDayNight,
    required this.onSettings,
    required this.onNext,
    required this.onSeekChapter,
  });

  @override
  Widget build(BuildContext context) {
    final textColor = AppColors.readerTextOn(theme);
    final isNight = theme == 4;
    final paddingBottom = MediaQuery.of(context).padding.bottom;
    // 仅一章时滑块无意义，隐藏
    final showSlider = chapterCount > 1;
    return Container(
      padding: EdgeInsets.only(
        bottom: paddingBottom + 8,
        top: 8,
        left: 12,
        right: 12,
      ),
      color: AppColors.readerBg(theme).withValues(alpha: 0.96),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 主菜单行：五个等距图标按钮（上一章/目录/夜间/设置/下一章）
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _MenuIcon(
                icon: Icons.chevron_left_rounded,
                label: '上一章',
                color: textColor,
                onTap: onPrev,
              ),
              _MenuIcon(
                icon: Icons.format_list_bulleted_rounded,
                label: '目录',
                color: textColor,
                onTap: onOpenChapterList,
              ),
              _MenuIcon(
                icon: isNight
                    ? Icons.light_mode_rounded
                    : Icons.dark_mode_rounded,
                label: isNight ? '日间' : '夜间',
                color: textColor,
                onTap: onToggleDayNight,
              ),
              _MenuIcon(
                icon: Icons.tune_rounded,
                label: '设置',
                color: textColor,
                onTap: onSettings,
              ),
              _MenuIcon(
                icon: Icons.chevron_right_rounded,
                label: '下一章',
                color: textColor,
                onTap: onNext,
              ),
            ],
          ),
          if (showSlider) ...[
            const SizedBox(height: 4),
            Slider(
              // 拖动中不跳章（避免频繁切章），松手时才 onChangeEnd 跳
              value: currentChapter
                  .toDouble()
                  .clamp(0, (chapterCount - 1).toDouble()),
              min: 0,
              max: (chapterCount - 1).toDouble(),
              divisions: chapterCount - 1,
              activeColor: AppColors.accentRose,
              onChanged: (_) {},
              onChangeEnd: (v) => onSeekChapter(v.round()),
            ),
          ],
          // 信息行：时间 · 全书进度
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                timeLabel,
                style: AppTextStyles.label
                    .copyWith(color: textColor.withValues(alpha: 0.6)),
              ),
              Text(
                overallProgressLabel,
                style: AppTextStyles.label
                    .copyWith(color: textColor.withValues(alpha: 0.6)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 主菜单图标按钮（纯图标 + 底部小字，禁用时半透明）
class _MenuIcon extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  const _MenuIcon({
    required this.icon,
    required this.label,
    required this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final active = onTap != null;
    final effectiveColor = active ? color : color.withValues(alpha: 0.4);
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: effectiveColor, size: 24),
            const SizedBox(height: 4),
            Text(
              label,
              style: AppTextStyles.label.copyWith(color: effectiveColor),
            ),
          ],
        ),
      ),
    );
  }
}
