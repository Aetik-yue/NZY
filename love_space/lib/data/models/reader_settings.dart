import 'package:isar/isar.dart';

part 'reader_settings.g.dart';

/// 阅读器设置（单例行，全局唯一）
///
/// bgTheme 映射：0=白 / 1=米黄 / 2=粉 / 3=护眼绿 / 4=夜间。
@collection
class ReaderSettings {
  Id id = Isar.autoIncrement;

  /// 正文字号（14~26）
  late double fontSize;

  /// 行距倍率（1.2~2.0）
  late double lineHeight;

  /// 段间距（8~24，默认 12）
  late double paragraphSpacing;

  /// 翻页模式：0=滚动 / 1=翻页
  late int pageMode;

  /// 背景主题（0~4，详见 AppColors.readerBg）
  late int bgTheme;

  /// 常亮（进入阅读页时按此开关控制 WakelockPlus）
  late bool keepScreenOn;

  /// 亮度遮罩透明度反值（0.35~1.0，1.0 = 不减光）。
  /// 纯 Flutter 遮罩实现：正文区叠 IgnorePointer 黑色遮罩，值越小越暗。
  late double brightness = 1.0;

  /// 翻页动画（仅 pageMode=1 时生效）：0=平移 / 1=覆盖 / 2=无
  late int animStyle = 0;

  /// 日间主题记忆（夜间快捷切换回日间时恢复的 bgTheme，0~3）
  late int lastDayBgTheme = 0;
}
