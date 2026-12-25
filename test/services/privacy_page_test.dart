import 'dart:io';

import 'package:airapp_flutter/data/simple_markdown.dart';
import 'package:flutter_test/flutter_test.dart';

/// The stores and the app show the same policy, from one text.
void main() {
  final text = File('assets/privacy.md').readAsStringSync();

  test('the web page says what the app says, once nothing is missing', () {
    final page = File('site/privacy.html');
    if (hasGap(text)) {
      expect(page.existsSync(), isFalse, reason: 'It would be published.');
      return;
    }
    expect(
      page.readAsStringSync().replaceAll('\r\n', '\n'),
      privacyPage(text),
      reason: 'Run: dart run tool/build_privacy_page.dart',
    );
  });

  test('text becomes headings, points and bold words', () {
    expect(
      [
        for (final b in blocksOf(
          '# Title\n\nSome **bold** text\n\n- One\n- Two',
        ))
          (b.kind, [for (final s in b.spans) (s.text, s.bold)]),
      ].toString(),
      [
        (BlockKind.title, [('Title', false)]),
        (
          BlockKind.paragraph,
          [('Some ', false), ('bold', true), (' text', false)],
        ),
        (BlockKind.point, [('One', false)]),
        (BlockKind.point, [('Two', false)]),
      ].toString(),
    );
  });

  test('nothing in the text can break the page', () {
    expect(
      privacyPage('# A\n\n1 < 2 & 3'),
      contains('<p>1 &lt; 2 &amp; 3</p>'),
    );
  });
}
