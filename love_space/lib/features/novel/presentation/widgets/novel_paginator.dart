import 'package:flutter/material.dart';
import '../../../../app/theme/app_text_styles.dart';

/// 段落首行缩进（两个全角空格，中文小说排版惯例）
const String _paragraphIndent = '\u3000\u3000';

/// 对整章正文按段加首行缩进（分页与渲染共用同一格式，保证两者一致）
///
/// 空段（\n 连续处）不加缩进。
String formatParagraphs(String content) => content
    .split('\n')
    .map((p) => p.isEmpty ? p : '$_paragraphIndent$p')
    .join('\n');

/// 翻页模式首页章节标题块的预留高度（分页与渲染共用，两处必须一致）
///
/// 按标题最多两行（fontSize+6，行高 1.5）+ 标题与正文的间距计算。
double firstPageHeaderHeight(double fontSize) => (fontSize + 6) * 1.5 * 2 + 20;

/// 翻页模式每页页脚（页码）的高度（分页时每页预留）
const double pageFooterHeight = 24;

/// 翻页模式分页（纯函数，计入段距 / 首行缩进 / 首页标题预留）
///
/// 用 TextPainter 行度量按行分页；段末行（源串对应位置为 `\n`）之后插入
/// [paragraphSpacing] 额外间距，计入下一行起始高度，保证段距不被截断。
/// 以「行」为分页粒度保证不截断字符；空内容返回单页空串。
///
/// [indent] 为 true 时先按段加首行缩进再分页，返回的页切片即含缩进的
/// 文本（`pages.join() == formatParagraphs(content)`）。切片还原的等式
/// 始终对"格式化后"的文本成立。
/// [firstPageHeaderHeight] 为首页顶部章节标题预留的高度（正文首页可用
/// 高度相应减小），渲染层须以相同高度渲染标题块。
List<String> paginateChapter(
  String content,
  double width,
  double availHeight,
  double fontSize,
  double lineHeight,
  double paragraphSpacing, {
  bool indent = true,
  double firstPageHeaderHeight = 0,
}) {
  if (content.isEmpty) return [''];
  final text = indent ? formatParagraphs(content) : content;
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontSize: fontSize,
        height: lineHeight,
        fontFamily: AppTextStyles.cjkFontFamily,
      ),
    ),
    textDirection: TextDirection.ltr,
    // 锁定字体缩放：渲染层 Text 同样传 noScaling，保证分页与渲染行高一致
    // （否则系统字体缩放会让实际行高大于分页计算，导致页面底部溢出）
    textScaler: TextScaler.noScaling,
    maxLines: null,
  );
  painter.layout(maxWidth: width);
  final metrics = painter.computeLineMetrics();
  if (metrics.isEmpty) return [text];
  final lineHeightPx = metrics.first.height;
  if (lineHeightPx <= 0) return [text];

  // 标记段末行：取下一行起始 offset，若前一字符为 \n 则当前行段末
  final n = metrics.length;
  final endsParagraph = List<bool>.filled(n, false);
  for (var i = 0; i < n; i++) {
    final nextStart = (i + 1 < n)
        ? painter
            .getPositionForOffset(Offset(
                0, metrics[i + 1].baseline - metrics[i + 1].height * 0.5))
            .offset
        : text.length;
    if (nextStart > 0 && text.substring(nextStart - 1).startsWith('\n')) {
      endsParagraph[i] = true;
    }
  }

  // 按累计高度分页（首页首行不加段距；非首行且前一行段末才加段距）。
  // 首页可用高度扣掉章节标题预留。
  // 注意：必须用每行自身的 metrics[i].height——含 "——""……" 等触发字体
  // 回退的字符的行比首行更高，统一用首行高度会低估累计高度，导致渲染
  // 时页面底部溢出。
  final pages = <String>[];
  var pageStart = 0;
  var used = 0.0;
  for (var i = 0; i < n; i++) {
    final firstOnPage = i == pageStart;
    final lineH = metrics[i].height;
    final gap =
        firstOnPage ? 0.0 : (endsParagraph[i - 1] ? paragraphSpacing : 0.0);
    final pageAvail =
        pages.isEmpty ? availHeight - firstPageHeaderHeight : availHeight;
    if (!firstOnPage && used + gap + lineH > pageAvail) {
      pages.add(_slice(text, painter, metrics, pageStart, i));
      pageStart = i;
      used = lineH;
    } else {
      used += gap + lineH;
    }
  }
  if (pageStart < n) {
    pages.add(_slice(text, painter, metrics, pageStart, n));
  }
  return pages;
}

/// 取 [start, end) 行的文本切片（复用 offset 计算）
String _slice(
  String content,
  TextPainter painter,
  List<LineMetrics> m,
  int start,
  int end,
) {
  final startOffset = painter
      .getPositionForOffset(
          Offset(0, m[start].baseline - m[start].height * 0.5))
      .offset;
  final endOffset = end < m.length
      ? painter
          .getPositionForOffset(
              Offset(0, m[end].baseline - m[end].height * 0.5))
          .offset
      : content.length;
  return content.substring(startOffset, endOffset);
}
