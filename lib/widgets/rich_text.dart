import 'package:flutter/material.dart';

import '../data/models.dart';
import '../theme/odyssey_theme.dart';

/// The Flutter alignment for a paragraph's.
TextAlign textAlignOf(ParagraphAlign align) => switch (align) {
  ParagraphAlign.left => TextAlign.left,
  ParagraphAlign.center => TextAlign.center,
  ParagraphAlign.right => TextAlign.right,
  ParagraphAlign.justify => TextAlign.justify,
};

/// Paragraphs are separated by a blank line.
final _paragraphBreak = RegExp(r'\n\s*\n');

/// Splits [text] around the paragraph that holds [offset]: the paragraphs
/// before it, that paragraph, and the paragraphs after it — so one
/// paragraph can be lined up differently from its neighbours.
({String before, String current, String after}) splitParagraph(
  String text,
  int offset,
) {
  final at = offset.clamp(0, text.length);
  var start = 0;
  var end = text.length;
  for (final m in _paragraphBreak.allMatches(text)) {
    if (m.end <= at) {
      start = m.end;
    } else if (m.start >= at) {
      end = m.start;
      break;
    } else {
      // The cursor is in the blank line itself: take the next paragraph.
      start = m.end;
    }
  }
  if (end < start) end = text.length;
  return (
    before: text.substring(0, start).trimRight(),
    current: text.substring(start, end).trim(),
    after: text.substring(end).trimLeft(),
  );
}

/// `**bold**` and `*italic*` runs in a paragraph.
final _emphasis = RegExp(r'\*\*([^*]+)\*\*|\*([^*]+)\*');

/// Splits [text] into spans, with `**bold**` and `*italic*` styled and the
/// marks themselves hidden — for reading.
List<InlineSpan> emphasisSpans(String text, TextStyle base) {
  final spans = <InlineSpan>[];
  var last = 0;
  for (final m in _emphasis.allMatches(text)) {
    if (m.start > last) {
      spans.add(TextSpan(text: text.substring(last, m.start)));
    }
    final bold = m.group(1);
    spans.add(
      TextSpan(
        text: bold ?? m.group(2),
        style: bold != null
            ? const TextStyle(fontWeight: FontWeight.w700)
            : const TextStyle(fontStyle: FontStyle.italic),
      ),
    );
    last = m.end;
  }
  if (last < text.length) spans.add(TextSpan(text: text.substring(last)));
  return spans;
}

/// A paragraph with its emphasis shown.
class EmphasisText extends StatelessWidget {
  const EmphasisText(
    this.text, {
    super.key,
    required this.style,
    this.maxLines,
    this.textAlign,
  });

  final String text;
  final TextStyle style;
  final int? maxLines;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(style: style, children: emphasisSpans(text, style)),
      textAlign: textAlign,
      maxLines: maxLines,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
    );
  }
}

/// A text controller that shows `**bold**` and `*italic*` as you write:
/// the words take the style and the marks fade back, so it's always clear
/// what is emphasised and the marks can still be edited.
class EmphasisController extends TextEditingController {
  EmphasisController({super.text});

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final faint = (style ?? const TextStyle()).copyWith(
      color: AppColors.muted.withValues(alpha: 0.6),
      fontWeight: FontWeight.w400,
      fontStyle: FontStyle.normal,
    );
    final children = <InlineSpan>[];
    var last = 0;
    for (final m in _emphasis.allMatches(text)) {
      if (m.start > last) {
        children.add(TextSpan(text: text.substring(last, m.start)));
      }
      final bold = m.group(1) != null;
      final mark = bold ? '**' : '*';
      children
        ..add(TextSpan(text: mark, style: faint))
        ..add(
          TextSpan(
            text: m.group(1) ?? m.group(2),
            style: bold
                ? const TextStyle(fontWeight: FontWeight.w700)
                : const TextStyle(fontStyle: FontStyle.italic),
          ),
        )
        ..add(TextSpan(text: mark, style: faint));
      last = m.end;
    }
    if (last < text.length) children.add(TextSpan(text: text.substring(last)));
    return TextSpan(style: style, children: children);
  }

  /// Wraps the selection in [mark] (`**` or `*`), or unwraps it if it is
  /// already wrapped. With nothing selected it inserts a pair of marks and
  /// puts the cursor between them.
  void toggle(String mark) {
    final sel = selection;
    if (!sel.isValid) return;
    final start = sel.start, end = sel.end;
    final before = text.substring(0, start);
    final picked = text.substring(start, end);
    final after = text.substring(end);
    final n = mark.length;

    final wrappedOutside =
        before.endsWith(mark) &&
        after.startsWith(mark) &&
        // `*` inside `**` is bold, not italic.
        !(n == 1 && before.endsWith('**') && after.startsWith('**'));
    if (picked.isNotEmpty && wrappedOutside) {
      value = TextEditingValue(
        text:
            before.substring(0, before.length - n) +
            picked +
            after.substring(n),
        selection: TextSelection(baseOffset: start - n, extentOffset: end - n),
      );
      return;
    }
    if (picked.length > 2 * n &&
        picked.startsWith(mark) &&
        picked.endsWith(mark)) {
      final inner = picked.substring(n, picked.length - n);
      value = TextEditingValue(
        text: before + inner + after,
        selection: TextSelection(
          baseOffset: start,
          extentOffset: start + inner.length,
        ),
      );
      return;
    }
    value = TextEditingValue(
      text: before + mark + picked + mark + after,
      selection: picked.isEmpty
          ? TextSelection.collapsed(offset: start + n)
          : TextSelection(baseOffset: start + n, extentOffset: end + n),
    );
  }
}
