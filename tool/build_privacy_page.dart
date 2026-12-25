// Makes the web page of the privacy policy, which both stores link to, from the
// text that the app shows. Run it after every change of assets/privacy.md:
// dart run tool/build_privacy_page.dart
import 'dart:io';

import 'package:airapp_flutter/data/simple_markdown.dart';

void main() {
  final text = File('assets/privacy.md').readAsStringSync();
  if (hasGap(text)) {
    stderr.writeln(
      'First write who is responsible and how to reach you into '
      'assets/privacy.md, where it says “to be added”.',
    );
    exit(1);
  }
  File('site/privacy.html')
    ..createSync(recursive: true)
    ..writeAsStringSync(privacyPage(text));
}
