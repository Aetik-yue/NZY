import 'package:isar/isar.dart';

part 'app_settings.g.dart';

/// 应用/情侣设置（单例集合，只读第一条记录）
///
/// 首次启动不写入任何种子记录：本行为空即代表「未设置」，
/// 由用户在设置页主动填写昵称与起始日期。
@collection
class AppSettings {
  Id id = Isar.autoIncrement;

  /// 伴侣 1 昵称（空字符串 = 未设置）
  String partner1Name = '';

  /// 伴侣 2 昵称（空字符串 = 未设置）
  String partner2Name = '';

  /// 在一起的起始日期（归一化为当天 00:00）；null = 未设置
  DateTime? togetherSince;

  /// 隐私开关：隐藏首页/我的页的「在一起天数」
  bool hideDaysTogether = false;

  /// 「我的」页顶部情侣卡背景图；null 时使用默认粉色渐变。
  String? profileCoverPath;
}
