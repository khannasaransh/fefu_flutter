import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/simple_markdown.dart';
import 'theme.dart';

/// Opens it over whatever is on the screen, also before there is a lung.
Future<void> showPrivacyPolicy(BuildContext context) =>
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => const PrivacyScreen(),
      ),
    );

/// The privacy policy. It comes with the app, so it can be read without a
/// connection and always fits the version that is installed.
class PrivacyScreen extends StatefulWidget {
  const PrivacyScreen({super.key});

  @override
  State<PrivacyScreen> createState() => _PrivacyScreenState();
}

class _PrivacyScreenState extends State<PrivacyScreen> {
  late final _text = rootBundle.loadString('assets/privacy.md');

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(),
    body: FutureBuilder(
      future: _text,
      builder: (context, text) => PageBody(
        children: [
          for (final block in blocksOf(text.data ?? '')) _show(context, block),
        ],
      ),
    ),
  );

  Widget _show(BuildContext context, Block block) {
    final styles = Theme.of(context).textTheme;
    final text = Text.rich(
      TextSpan(
        children: [
          for (final span in block.spans)
            TextSpan(
              text: span.text,
              style: span.bold
                  ? const TextStyle(fontWeight: FontWeight.w700)
                  : null,
            ),
        ],
      ),
      style: switch (block.kind) {
        BlockKind.title => styles.headlineMedium,
        BlockKind.heading => styles.titleLarge,
        _ => styles.bodyLarge,
      },
    );
    return switch (block.kind) {
      BlockKind.title => Semantics(header: true, child: text),
      BlockKind.heading => Padding(
        padding: const EdgeInsets.only(top: 32),
        child: Semantics(header: true, child: text),
      ),
      BlockKind.paragraph => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: text,
      ),
      BlockKind.point => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const ExcludeSemantics(
              child: SizedBox(width: 20, child: Text('•')),
            ),
            Expanded(child: text),
          ],
        ),
      ),
    };
  }
}
