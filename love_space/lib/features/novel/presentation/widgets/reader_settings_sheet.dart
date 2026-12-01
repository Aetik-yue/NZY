import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../data/providers/data_providers.dart';
import '../../../../data/models/reader_settings.dart';
import 'novel_paginator.dart';

/// 阅读设置底部面板（起点式分组）
///
/// 顶部实时预览行 + 分组调节：亮度 / 字号步进 / 行距段距 / 背景 /
/// 翻页模式与动画 / 常亮。改动即防抖写回 ReaderSettings，阅读页通过
/// readerSettingsProvider 自动刷新。
class ReaderSettingsSheet extends ConsumerStatefulWidget {
  const ReaderSettingsSheet({super.key});

  /// 弹出设置面板
  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const ReaderSettingsSheet(),
    );
  }

  @override
  ConsumerState<ReaderSettingsSheet> createState() =>
      _ReaderSettingsSheetState();
}

class _ReaderSettingsSheetState extends ConsumerState<ReaderSettingsSheet> {
  static const double _minFontSize = 14;
  static const double _maxFontSize = 26;

  double _fontSize = 18;
  double _lineHeight = 1.6;
  double _paragraphSpacing = 12;
  int _pageMode = 0;
  int _bgTheme = 0;
  bool _keepScreenOn = true;
  double _brightness = 1.0;
  int _animStyle = 0;
  bool _initialized = false;
  ReaderSettings? _cachedSettings;
  Timer? _debounceTimer;

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _flushSave();
    super.dispose();
  }

  /// 立即保存当前设置（用于 dispose 时刷入未提交的防抖写入）
  Future<void> _flushSave() async {
    final repo = ref.read(readerSettingsRepositoryProvider);
    final current = _cachedSettings ?? await repo.getOrCreate();
    _applyTo(current);
    _cachedSettings = current;
    await repo.save(current);
  }

  void _applyTo(ReaderSettings s) {
    s
      ..fontSize = _fontSize
      ..lineHeight = _lineHeight
      ..paragraphSpacing = _paragraphSpacing
      ..pageMode = _pageMode
      ..bgTheme = _bgTheme
      ..keepScreenOn = _keepScreenOn
      ..brightness = _brightness
      ..animStyle = _animStyle;
  }

  void _syncFrom(ReaderSettings? settings) {
    if (settings == null) return;
    _cachedSettings = settings;
    // 老数据新增字段可能读出 0 或 NaN（Isar 向前兼容），兜底为有效默认值，
    // 否则 Slider 的取值断言会抛异常把整个面板变成错误页
    _fontSize = settings.fontSize.clamp(_minFontSize, _maxFontSize);
    _lineHeight = settings.lineHeight.isFinite && _lineHeight >= 1.2
        ? settings.lineHeight.clamp(1.2, 2.0)
        : 1.6;
    _paragraphSpacing =
        settings.paragraphSpacing == 0 ? 12 : settings.paragraphSpacing;
    _brightness = (settings.brightness.isFinite &&
            settings.brightness >= 0.35 &&
            settings.brightness <= 1.0)
        ? settings.brightness
        : 1.0;
    _pageMode = settings.pageMode;
    _bgTheme = settings.bgTheme;
    _keepScreenOn = settings.keepScreenOn;
    _animStyle = settings.animStyle;
  }

  /// 保存当前设置到数据库（防抖 300ms，避免滑块拖动时频繁写 DB）
  void _save() {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 300), () async {
      final repo = ref.read(readerSettingsRepositoryProvider);
      final current = _cachedSettings ?? await repo.getOrCreate();
      _applyTo(current);
      _cachedSettings = current;
      await repo.save(current);
    });
  }

  @override
  Widget build(BuildContext context) {
    final settingsAsync = ref.watch(readerSettingsProvider);

    return settingsAsync.when(
      data: (settings) {
        if (!_initialized) {
          _syncFrom(settings);
          _initialized = true;
        }
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 标题栏
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('阅读设置', style: AppTextStyles.titleMedium),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),

                  // 实时预览（随下方调节即时刷新）
                  _buildPreview(),
                  const SizedBox(height: 16),

                  // 亮度
                  _buildGroupLabel('亮度'),
                  Slider(
                    value: _brightness,
                    min: 0.35,
                    max: 1.0,
                    divisions: 13,
                    activeColor: AppColors.accentRose,
                    onChanged: (v) {
                      setState(() => _brightness = v);
                      _save();
                    },
                  ),

                  // 字号（A− / 值 / A+ 步进）
                  _buildGroupLabel('字号'),
                  _buildFontSizeStepper(),

                  // 行距 / 段距
                  _buildGroupLabel('行距 ${_lineHeight.toStringAsFixed(1)}'),
                  Slider(
                    value: _lineHeight,
                    min: 1.2,
                    max: 2.0,
                    divisions: 8,
                    activeColor: AppColors.accentRose,
                    onChanged: (v) {
                      setState(() => _lineHeight = v);
                      _save();
                    },
                  ),
                  _buildGroupLabel('段距 ${_paragraphSpacing.round()}'),
                  Slider(
                    value: _paragraphSpacing,
                    min: 8,
                    max: 24,
                    divisions: 16,
                    activeColor: AppColors.accentRose,
                    onChanged: (v) {
                      setState(() => _paragraphSpacing = v);
                      _save();
                    },
                  ),

                  // 背景
                  _buildGroupLabel('背景'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (var i = 0; i < 5; i++) _buildThemeSwatch(i),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // 翻页模式 + 动画
                  _buildGroupLabel('翻页模式'),
                  const SizedBox(height: 8),
                  SegmentedButton<int>(
                    selected: {_pageMode},
                    style: _segmentStyle(),
                    segments: const [
                      ButtonSegment(value: 0, label: Text('滚动')),
                      ButtonSegment(value: 1, label: Text('翻页')),
                    ],
                    onSelectionChanged: (set) {
                      setState(() => _pageMode = set.first);
                      _save();
                    },
                  ),
                  if (_pageMode == 1) ...[
                    const SizedBox(height: 12),
                    _buildGroupLabel('翻页动画'),
                    const SizedBox(height: 8),
                    SegmentedButton<int>(
                      selected: {_animStyle},
                      style: _segmentStyle(),
                      segments: const [
                        ButtonSegment(value: 0, label: Text('平移')),
                        ButtonSegment(value: 1, label: Text('覆盖')),
                        ButtonSegment(value: 2, label: Text('无')),
                      ],
                      onSelectionChanged: (set) {
                        setState(() => _animStyle = set.first);
                        _save();
                      },
                    ),
                  ],
                  const SizedBox(height: 16),

                  // 常亮
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('保持屏幕常亮', style: AppTextStyles.body),
                      Switch(
                        value: _keepScreenOn,
                        activeThumbColor: AppColors.accentRose,
                        onChanged: (v) {
                          setState(() => _keepScreenOn = v);
                          _save();
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
      loading: () => const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
      error: (_, __) => const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text('设置加载失败'),
        ),
      ),
    );
  }

  Widget _buildGroupLabel(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text, style: AppTextStyles.label),
      );

  /// 实时预览行：当前背景主题 + 当前字号/行距/缩进/对齐的示例正文
  Widget _buildPreview() {
    final paragraphs = formatParagraphs(
      '这是排版预览。改动会实时生效，段落两端对齐，首行缩进两字符。',
    ).split('\n');
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.readerBg(_bgTheme),
        border: Border.all(color: AppColors.borderSoft),
        borderRadius: BorderRadius.circular(AppColors.radiusSm),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < paragraphs.length; i++) ...[
            if (i > 0) SizedBox(height: _paragraphSpacing),
            Text(
              paragraphs[i],
              textAlign: TextAlign.justify,
              style: TextStyle(
                fontSize: _fontSize,
                height: _lineHeight,
                color: AppColors.readerTextOn(_bgTheme),
                fontFamily: AppTextStyles.cjkFontFamily,
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// 字号步进器：A− / 当前值 / A+（起点式）
  Widget _buildFontSizeStepper() {
    final canDecrease = _fontSize > _minFontSize;
    final canIncrease = _fontSize < _maxFontSize;
    return Row(
      children: [
        _fontSizeButton(
          icon: Icons.text_decrease_rounded,
          tooltip: '减小字号',
          enabled: canDecrease,
          onTap: () {
            setState(() =>
                _fontSize = (_fontSize - 1).clamp(_minFontSize, _maxFontSize));
            _save();
          },
        ),
        Expanded(
          child: Center(
            child: Text(
              '${_fontSize.round()}',
              style: AppTextStyles.titleMedium,
            ),
          ),
        ),
        _fontSizeButton(
          icon: Icons.text_increase_rounded,
          tooltip: '增大字号',
          enabled: canIncrease,
          onTap: () {
            setState(() =>
                _fontSize = (_fontSize + 1).clamp(_minFontSize, _maxFontSize));
            _save();
          },
        ),
      ],
    );
  }

  Widget _fontSizeButton({
    required IconData icon,
    required String tooltip,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: enabled ? onTap : null,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: enabled
                  ? AppColors.accentRose
                  : AppColors.accentRose.withValues(alpha: 0.3),
            ),
          ),
          child: Icon(
            icon,
            size: 22,
            color: enabled
                ? AppColors.accentRose
                : AppColors.accentRose.withValues(alpha: 0.3),
          ),
        ),
      ),
    );
  }

  ButtonStyle _segmentStyle() => ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected)
                ? AppColors.accentRose
                : AppColors.bgCard),
      );

  Widget _buildThemeSwatch(int index) {
    final color = AppColors.readerBg(index);
    final isSelected = _bgTheme == index;
    return GestureDetector(
      onTap: () {
        setState(() => _bgTheme = index);
        _save();
      },
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: color,
          border: Border.all(
            color: isSelected ? AppColors.accentRose : AppColors.borderSoft,
            width: isSelected ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(AppColors.radiusSm),
        ),
        child: isSelected
            ? const Center(
                child: Icon(Icons.check_rounded,
                    color: AppColors.accentRose, size: 20),
              )
            : null,
      ),
    );
  }
}
