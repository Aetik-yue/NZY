import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';

/// 音乐页共用的暖色环境背景；装饰圆只承担氛围，不参与点击。
class MusicBackdrop extends StatelessWidget {
  const MusicBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: AppColors.musicAmbientGradient),
      child: Stack(
        children: [
          const Positioned(
            top: -120,
            right: -100,
            child: _GlowCircle(size: 300, color: AppColors.accentPinkSoft),
          ),
          const Positioned(
            bottom: -140,
            left: -120,
            child: _GlowCircle(size: 320, color: AppColors.accentPeach),
          ),
          child,
        ],
      ),
    );
  }
}

class _GlowCircle extends StatelessWidget {
  const _GlowCircle({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [color.withValues(alpha: 0.5), color.withValues(alpha: 0)],
          ),
        ),
      ),
    );
  }
}

/// 音乐页顶栏：中央标题与播放状态，左侧圆形收起按钮。
class MusicTopBar extends StatelessWidget {
  const MusicTopBar({
    super.key,
    required this.title,
    required this.status,
    required this.onClose,
  });

  final String title;
  final String status;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 72,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppColors.spacingLg),
        child: Row(
          children: [
            MusicRoundButton(
              icon: Icons.keyboard_arrow_down_rounded,
              tooltip: '收起播放器',
              onPressed: onClose,
            ),
            const Spacer(),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(title, style: AppTextStyles.titleSmall),
                const SizedBox(height: AppColors.spacing2xs),
                Text(
                  status,
                  style: AppTextStyles.playerEyebrow.copyWith(
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
            const Spacer(),
            const SizedBox.square(dimension: 48),
          ],
        ),
      ),
    );
  }
}

/// 半透明圆形控件，用于次要音乐操作。
class MusicRoundButton extends StatelessWidget {
  const MusicRoundButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.selected = false,
    this.size = 48,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final bool selected;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.accentRose : AppColors.textPrimary;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: Material(
          color: selected
              ? AppColors.accentRose.withValues(alpha: 0.1)
              : AppColors.musicSurface.withValues(alpha: 0.7),
          shape: const CircleBorder(
            side: BorderSide(color: AppColors.borderSoft),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onPressed,
            child: SizedBox.square(
              dimension: size,
              child: Icon(icon, color: color, size: 22),
            ),
          ),
        ),
      ),
    );
  }
}

/// 胶囊式次要操作，文字直接说明当前模式或列表数量。
class MusicSecondaryAction extends StatelessWidget {
  const MusicSecondaryAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.selected = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.accentRose : AppColors.textSecondary;
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: selected
            ? AppColors.accentRose.withValues(alpha: 0.08)
            : AppColors.musicSurface.withValues(alpha: 0.55),
        shape: const StadiumBorder(
          side: BorderSide(color: AppColors.borderSoft),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppColors.spacingMd,
              vertical: AppColors.spacingSm,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 20, color: color),
                const SizedBox(width: AppColors.spacingXs),
                Text(label,
                    style: AppTextStyles.caption.copyWith(color: color)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 唱片封套：一张微微旋转的暖色衬纸，突出中央的回忆照片。
class MusicSleeve extends StatelessWidget {
  const MusicSleeve({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          top: AppColors.spacingSm,
          left: AppColors.spacingSm,
          right: -AppColors.spacingSm,
          bottom: -AppColors.spacingSm,
          child: Transform.rotate(
            angle: -0.045,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: AppColors.musicSleeveGradient,
                borderRadius: BorderRadius.circular(AppColors.radiusCard),
                boxShadow: const [
                  BoxShadow(
                    color: AppColors.musicCoverShadow,
                    blurRadius: 24,
                    offset: Offset(0, 10),
                    spreadRadius: -10,
                  ),
                ],
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// 左对齐曲目信息与右侧序号，避免长歌名挤压播放序号。
class MusicSongHeading extends StatelessWidget {
  const MusicSongHeading({
    super.key,
    required this.title,
    required this.artist,
    required this.trackLabel,
  });

  final String title;
  final String artist;
  final String trackLabel;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppColors.spacingXl),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyles.playerTitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: AppColors.spacingXs),
                Text(
                  artist,
                  style: AppTextStyles.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppColors.spacingMd),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppColors.spacingSm,
              vertical: AppColors.spacingXs,
            ),
            decoration: BoxDecoration(
              color: AppColors.bgCard.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(AppColors.radiusPill),
              border: Border.all(color: AppColors.borderSoft),
            ),
            child: Text(
              trackLabel,
              style: AppTextStyles.caption.copyWith(
                color: AppColors.accentRose,
                fontWeight: FontWeight.w600,
                fontFamily: AppTextStyles.latinFontFamily,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
