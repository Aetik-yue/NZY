import 'package:flutter/material.dart';

/// 设计令牌 · 严格还原 Ardot 设计稿
/// 配色：暖奶油粉主题，玫瑰粉为主色，珊瑚/樱花粉为辅
class AppColors {
  AppColors._();

  // ──────── 背景 ────────
  /// 主背景 暖奶油粉 #FFF2F7
  static const bgPrimary = Color(0xFFFFF2F7);

  /// 卡片背景 纯白
  static const bgCard = Color(0xFFFFFFFF);

  /// 浅腮红背景 #FFF0F2
  static const bgBlush = Color(0xFFFFF0F2);

  /// 奶油背景 #FFF5F7
  static const bgCream = Color(0xFFFFF5F7);

  // ──────── 强调色 ────────
  /// 主玫瑰粉 #FF6B9D（CTA / 激活态）
  static const accentRose = Color(0xFFFF6B9D);

  /// 柔粉 #FF8FB1
  static const accentPink = Color(0xFFFF8FB1);

  /// 樱花粉（浅）#FFD4E0
  static const accentPinkSoft = Color(0xFFFFD4E0);

  /// 桃色 #FFD1BF
  static const accentPeach = Color(0xFFFFD1BF);

  /// 珊瑚 #FFB5A1
  static const accentCoral = Color(0xFFFFB5A1);

  /// 锦葵紫 #B57DBA
  static const accentMauve = Color(0xFFB57DBA);

  /// 金色 #F5D78A（俄罗斯方块 O）
  static const accentGold = Color(0xFFF5D78A);

  /// 鼠尾草绿 #A8C9A0（俄罗斯方块 S）
  static const accentSage = Color(0xFFA8C9A0);

  /// 青色 #8FD4D0（俄罗斯方块 I）
  static const accentTeal = Color(0xFF8FD4D0);

  // ──────── 文字 ────────
  /// 主文字 柔深紫 #33263B
  static const textPrimary = Color(0xFF33263B);

  /// 次要文字 #7D7582
  static const textSecondary = Color(0xFF7D7582);

  /// 三级文字 #B0A8B5
  static const textTertiary = Color(0xFFB0A8B5);

  /// 粉色背景上的文字 纯白
  static const textOnPink = Color(0xFFFFFFFF);

  // ──────── 边框 / 分割 ────────
  /// 柔边框 #F7E6F0
  static const borderSoft = Color(0xFFF7E6F0);

  // ──────── 阴影 ────────
  /// 粉色阴影 rgba(255,107,143,0.12)
  static const shadowPink = Color(0x1FFF6B8F);

  /// 中粉色阴影 rgba(255,107,143,0.20)（渐变卡片）
  static const shadowPinkMedium = Color(0x33FF6B8F);

  /// 纪念日主卡阴影 rgba(255,107,143,0.25)
  static const shadowPinkHero = Color(0x40FF6B8F);

  /// 强粉色阴影 rgba(255,107,157,0.35)（圆形悬浮按钮）
  static const shadowPinkStrong = Color(0x59FF6B9D);

  /// 打卡按钮阴影 rgba(255,107,157,0.40)
  static const shadowPinkDeep = Color(0x66FF6B9D);

  /// 卡片阴影 rgba(80,43,57,0.06)
  static const shadowCard = Color(0x0F502B39);

  // ──────── 渐变 ────────
  /// 首页纪念日主卡片渐变（玫瑰粉 → 樱花粉 → 桃色）
  static const heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFF8FB1), Color(0xFFFFB5CC), Color(0xFFFFD1BF)],
  );

  /// 情侣头像渐变组（首页顶部重叠头像）
  static const avatarGradients = <LinearGradient>[
    LinearGradient(colors: [Color(0xFFFFB5CC), Color(0xFFFF8FB1)]), // 女友头像
    LinearGradient(colors: [Color(0xFFFFD1BF), Color(0xFFFFA1A1)]), // 我的头像
  ];

  /// 粉色按钮渐变（柔粉 → 玫瑰粉）
  static const pinkButtonGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFF8FB1), Color(0xFFFF6B9D)],
  );

  /// 头部渐变（玫瑰粉 → 樱花粉）
  static const headerGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFF8FB1), Color(0xFFFFB5CC)],
  );

  /// 情侣合照封面的渐暗遮罩，保证任何照片上的白色文字都清晰可读。
  static const profileCoverOverlay = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0x26000000), Color(0xA6000000)],
  );

  /// 音乐迷你播放卡渐变（樱花粉 → 柔玫瑰粉）
  static const musicCardGradient = LinearGradient(
    colors: [Color(0xFFFFD4E0), Color(0xFFFFA1C6)],
  );

  /// 音乐封面渐变组（无封面图时按 id 取模占位）
  static const coverGradients = <LinearGradient>[
    LinearGradient(colors: [Color(0xFFFFBFD0), Color(0xFFFF8FB1)]),
    LinearGradient(colors: [Color(0xFFFFD1BF), Color(0xFFFFB5A1)]),
    LinearGradient(colors: [Color(0xFFFFB5CC), Color(0xFFFFD4E0)]),
    LinearGradient(colors: [Color(0xFFFFBFCC), Color(0xFFFFA1B5)]),
    LinearGradient(colors: [Color(0xFFFFE0D4), Color(0xFFFFB5CC)]),
    LinearGradient(colors: [Color(0xFFFF8FB1), Color(0xFFFF6B9D)]),
  ];

  /// 音乐播放器暖色环境光（顶部奶油粉 → 浅腮红）
  static const musicAmbientGradient = RadialGradient(
    center: Alignment.topRight,
    radius: 1.35,
    colors: [AppColors.bgBlush, AppColors.bgPrimary, AppColors.bgCream],
    stops: [0, 0.58, 1],
  );

  /// 音乐播放器封套衬纸（封面后方的暖色层次）
  static const musicSleeveGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.accentPeach, AppColors.accentPinkSoft],
  );

  /// 音乐迷你播放条表面（白色 → 浅腮红）
  static const musicMiniGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [Color(0xF5FFFFFF), Color(0xF0FFF0F2)],
  );

  /// 音乐控件半透明表面
  static const musicSurface = Color(0xFFFFF8FB);

  /// 音乐封面相框阴影
  static const musicCoverShadow = Color(0x33A14E78);

  /// 小说封面色板（按书名哈希取色占位，见 CrawlRepository）
  static const coverPalette = <Color>[
    accentRose,
    accentPink,
    accentCoral,
    accentPeach,
    accentMauve,
  ];

  // ──────── 圆角（Primitives）────────
  static const radiusCard = 24.0;
  static const radiusButton = 50.0;
  static const radiusMd = 16.0;
  static const radiusSm = 12.0;
  static const radiusLg = 20.0;
  static const radiusXs = 8.0;
  static const radiusPill = 26.0;
  static const radiusTab = 36.0;

  /// 底部弹窗/操作单圆角 20
  static const radiusSheet = 20.0;

  // ──────── 阅读器背景主题 ────────
  /// 阅读器背景·白 #FFFFFF
  static const readerBgWhite = Color(0xFFFFFFFF);

  /// 阅读器背景·米黄 #F5EFE0
  static const readerBgCream = Color(0xFFF5EFE0);

  /// 阅读器背景·粉 #FCE9EF
  static const readerBgPink = Color(0xFFFCE9EF);

  /// 阅读器背景·护眼绿 #E3EDD9
  static const readerBgGreen = Color(0xFFE3EDD9);

  /// 阅读器背景·夜间 #222226
  static const readerBgDark = Color(0xFF222226);

  /// 阅读器文字·白底 #33263B
  static const readerTextOnWhite = Color(0xFF33263B);

  /// 阅读器文字·米黄底 #5A5142
  static const readerTextOnCream = Color(0xFF5A5142);

  /// 阅读器文字·粉底 #6B4753
  static const readerTextOnPink = Color(0xFF6B4753);

  /// 阅读器文字·护眼绿底 #3F5135
  static const readerTextOnGreen = Color(0xFF3F5135);

  /// 阅读器文字·夜间底 #C8C8CC
  static const readerTextOnDark = Color(0xFFC8C8CC);

  /// 根据背景主题下标返回背景色（0白 1米黄 2粉 3护眼绿 4夜间）
  static Color readerBg(int theme) {
    switch (theme) {
      case 1:
        return readerBgCream;
      case 2:
        return readerBgPink;
      case 3:
        return readerBgGreen;
      case 4:
        return readerBgDark;
      default:
        return readerBgWhite;
    }
  }

  /// 根据背景主题下标返回对应文字色
  static Color readerTextOn(int theme) {
    switch (theme) {
      case 1:
        return readerTextOnCream;
      case 2:
        return readerTextOnPink;
      case 3:
        return readerTextOnGreen;
      case 4:
        return readerTextOnDark;
      default:
        return readerTextOnWhite;
    }
  }

  // ──────── 游戏 ────────
  /// 游戏深色背景（打砖块等经典游戏暗底）#1A1220
  static const gameBgDark = Color(0xFF1A1220);

  /// 游戏状态遮罩半透明黑 rgba(0,0,0,0.6)
  static const gameScrim = Color(0x99000000);

  /// 公路闪避 · 日间天空
  static const racingSky = Color(0xFF8FD8EF);

  /// 公路闪避 · 草地
  static const racingGrass = Color(0xFFA8DDA0);

  /// 公路闪避 · 树冠
  static const racingTree = Color(0xFF55A96B);

  /// 公路闪避 · 树干
  static const racingTreeTrunk = Color(0xFF79523E);

  /// 公路闪避 · 沥青路面
  static const racingRoad = Color(0xFF505A62);

  /// 公路闪避 · 道路远端提亮
  static const racingRoadFar = Color(0xFF737D82);

  /// 公路闪避 · 黄色车道分隔线
  static const racingLaneYellow = Color(0xFFF5D64E);

  /// 公路闪避 · 玩家赛车
  static const racingPlayerCar = Color(0xFFE94F70);

  /// 公路闪避 · 障碍车辆色板
  static const racingTrafficCars = <Color>[
    Color(0xFF4A98E3),
    Color(0xFFF3B44D),
    Color(0xFF51AD78),
  ];

  /// 公路闪避 · 施工障碍
  static const racingConstruction = Color(0xFFF08B45);

  /// 公路闪避 · 车窗
  static const racingWindshield = Color(0xFFD9F3FA);

  /// 公路闪避 · 轮胎与车辆暗部
  static const racingTire = Color(0xFF26323A);

  /// 公路闪避 · 碰撞闪光
  static const racingCrashFlash = Color(0xFFE93F52);

  // ──────── 间距（Primitives）────────
  static const spacing2xs = 4.0;
  static const spacingXs = 8.0;
  static const spacingSm = 12.0;
  static const spacingMd = 16.0;
  static const spacingLg = 20.0;
  static const spacingXl = 24.0;
  static const spacing2xl = 32.0;
}
