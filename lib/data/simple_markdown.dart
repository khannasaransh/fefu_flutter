import 'dart:convert';

enum BlockKind { title, heading, paragraph, point }

typedef Span = ({String text, bool bold});
typedef Block = ({BlockKind kind, List<Span> spans});

/// The little of Markdown that the privacy policy uses: each line is a title, a
/// heading, a point of a list or a paragraph, with **bold** words.
List<Block> blocksOf(String text) => [
  for (final line in const LineSplitter().convert(text))
    if (line.trim().isNotEmpty)
      switch (line) {
        _ when line.startsWith('# ') => _block(BlockKind.title, line, 2),
        _ when line.startsWith('## ') => _block(BlockKind.heading, line, 3),
        _ when line.startsWith('- ') => _block(BlockKind.point, line, 2),
        _ => _block(BlockKind.paragraph, line, 0),
      },
];

Block _block(BlockKind kind, String line, int skip) => (
  kind: kind,
  spans: [
    for (final (i, part) in line.substring(skip).split('**').indexed)
      if (part.isNotEmpty) (text: part, bold: i.isOdd),
  ],
);

/// Whether the owner still has to fill something in.
bool hasGap(String text) => text.contains('to be added]');

/// The same text as a web page, for the stores. It needs nothing from anywhere
/// else, so that reading it tells nobody.
String privacyPage(String text) {
  const escape = HtmlEscape(HtmlEscapeMode.element);
  String inside(Block b) => [
    for (final s in b.spans)
      s.bold ? '<b>${escape.convert(s.text)}</b>' : escape.convert(s.text),
  ].join();
  final body = StringBuffer();
  var inList = false;
  for (final b in blocksOf(text)) {
    if ((b.kind == BlockKind.point) != inList) {
      inList = !inList;
      body.writeln(inList ? '<ul>' : '</ul>');
    }
    final tag = switch (b.kind) {
      BlockKind.title => 'h1',
      BlockKind.heading => 'h2',
      BlockKind.paragraph => 'p',
      BlockKind.point => 'li',
    };
    body.writeln('<$tag>${inside(b)}</$tag>');
  }
  if (inList) body.writeln('</ul>');
  return '''
<!DOCTYPE html>
<!-- Written by tool/build_privacy_page.dart from assets/privacy.md. -->
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Privacy policy for FeFu</title>
<style>
:root { color-scheme: light dark; }
body { max-width: 42rem; margin: 0 auto; padding: 2rem 1rem 4rem; font: 1.05rem/1.6 system-ui, sans-serif; }
h1, h2 { line-height: 1.25; }
h2 { margin-top: 2.5rem; }
li { margin: .5rem 0; }
</style>
</head>
<body>
$body</body>
</html>
''';
}
