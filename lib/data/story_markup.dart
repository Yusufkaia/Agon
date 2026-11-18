/// Highlight markup for Arena stories: `[[kind:text]]` or `[[kind:text|note]]`.
///
/// Kinds map to colors in the reader (score = gold, time = orange,
/// name = sport color, record = purple). Unknown kinds render as plain text.
library;

enum HighlightKind { score, time, name, record }

sealed class StorySegment {
  const StorySegment();
}

class PlainSegment extends StorySegment {
  const PlainSegment(this.text);
  final String text;
}

class HighlightSegment extends StorySegment {
  const HighlightSegment(this.kind, this.text, [this.note]);
  final HighlightKind kind;
  final String text;
  final String? note;
}

final _pattern = RegExp(r'\[\[(\w+):([^\]|]+)(?:\|([^\]]+))?\]\]');

List<StorySegment> parseStoryMarkup(String input) {
  final out = <StorySegment>[];
  var last = 0;
  for (final m in _pattern.allMatches(input)) {
    if (m.start > last) out.add(PlainSegment(input.substring(last, m.start)));
    final kind = HighlightKind.values.where((k) => k.name == m[1]).firstOrNull;
    final text = m[2]!.trim();
    out.add(kind == null ? PlainSegment(text) : HighlightSegment(kind, text, m[3]?.trim()));
    last = m.end;
  }
  if (last < input.length) out.add(PlainSegment(input.substring(last)));
  return out;
}

/// Plain text without markup (summaries, accessibility, search).
String stripStoryMarkup(String input) =>
    parseStoryMarkup(input).map((s) => switch (s) {
          PlainSegment(:final text) => text,
          HighlightSegment(:final text) => text,
        }).join();
