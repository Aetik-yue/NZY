import 'package:isar/isar.dart';
import '../models/reader_settings.dart';

/// 阅读设置数据仓库（单例行）
class ReaderSettingsRepository {
  ReaderSettingsRepository(this._isar);
  final Isar _isar;

  /// 读取设置（首条为空则写入默认值）
  Future<ReaderSettings> getOrCreate() async {
    final existing = await _isar.readerSettings.where().findFirst();
    if (existing != null) {
      // 老数据新增字段可能读出 0 或 NaN（Isar 新增字段向前兼容），兜底默认值
      var migrated = false;
      if (!existing.brightness.isFinite || existing.brightness <= 0) {
        existing.brightness = 1.0;
        migrated = true;
      }
      if (existing.animStyle < 0 || existing.animStyle > 2) {
        existing.animStyle = 0;
        migrated = true;
      }
      if (existing.lastDayBgTheme < 0 || existing.lastDayBgTheme > 3) {
        existing.lastDayBgTheme = 0;
        migrated = true;
      }
      if (migrated) await save(existing);
      return existing;
    }
    final defaults = ReaderSettings()
      ..fontSize = 18
      ..lineHeight = 1.6
      ..paragraphSpacing = 12
      ..pageMode = 0
      ..bgTheme = 0
      ..keepScreenOn = true
      ..brightness = 1.0
      ..animStyle = 0
      ..lastDayBgTheme = 0;
    await _isar.writeTxn(() async => _isar.readerSettings.put(defaults));
    return defaults;
  }

  /// 监听设置变化（实时流）
  Stream<ReaderSettings?> watch() => _isar.readerSettings
      .where()
      .watch(fireImmediately: true)
      .map((list) => list.isEmpty ? null : list.first);

  /// 保存设置
  Future<void> save(ReaderSettings settings) =>
      _isar.writeTxn(() async => _isar.readerSettings.put(settings));
}
