import 'dart:io';

import 'package:airapp_flutter/data/app_store.dart';
import 'package:airapp_flutter/data/database.dart';
import 'package:airapp_flutter/ui/lung_character.dart';
import 'package:airapp_flutter/ui/share_card.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes.dart';

void main() {
  // The test font is far wider than the one on phones.
  setUpAll(() async {
    final fonts =
        '${Platform.environment['FLUTTER_ROOT']}'
        '/bin/cache/artifacts/material_fonts';
    final roboto = FontLoader('Roboto');
    for (final weight in ['regular', 'medium', 'bold']) {
      final file = File('$fonts/roboto-$weight.ttf').readAsBytesSync();
      roboto.addFont(Future.value(ByteData.sublistView(file)));
    }
    await roboto.load();
  });

  test('years lost read like a sentence in every unit', () {
    String title(double before, double now) =>
        yearsLostTitle(before, now).replaceAll('\u00A0', ' ');
    expect(title(6.1, 2.4), 'From 6.1 to 2.4 years lost');
    expect(title(2, 1), 'From 2 to 1 year lost');
    expect(title(1.2, 0.67), 'From 1.2 years to 8 months lost');
    expect(title(0.67, 0.08), 'From 8 to 1 month lost');
    expect(title(0.67, 0.01), 'From 8 months lost to none');
  });

  for (final shape in CardShape.values) {
    testWidgets('the longest words fit on a ${shape.name} card, beside the '
        'lung', (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final store = AppStore(
        db: db,
        clock: () => DateTime(2026, 3, 1, 9),
        air: FakeAir(),
      );
      await store.completeOnboarding(
        lungName: 'Puff',
        age: 30,
        baseline: 10,
        place: delhi,
      );
      final app = await store.load();
      for (final title in [
        '3650 smoke-free days in a row',
        yearsLostTitle(11.4, 10.4),
        yearsLostTitle(1.9, 0.9),
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            home: Center(
              child: ShareCard(
                app: app,
                shape: shape,
                words: CardWords(
                  when: '30 Sep 2026',
                  title: title,
                  note: 'at this rate',
                  cigarettes: 'From about 9.5 to 8.5 cigarettes a day',
                  name: 'WWWWWWWWWWWWWWWWWWWW', // As long as one can be.
                ),
                city: 'Thiruvananthapuram',
                showCigarettes: true,
                showName: true,
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        final lung = tester.getRect(find.byType(LungCharacter));
        expect(lung.height, greaterThan(80));
        for (final text in find.byType(Text).evaluate()) {
          final words = (text.widget as Text).data!;
          final at = tester.getRect(find.byWidget(text.widget));
          expect(lung.deflate(1).overlaps(at), isFalse, reason: words);
          if (words.startsWith('W')) continue; // This one may be cut short.
          final paragraph = find.descendant(
            of: find.byWidget(text.widget),
            matching: find.byType(RichText),
          );
          expect(
            tester.renderObject<RenderParagraph>(paragraph).didExceedMaxLines,
            isFalse,
            reason: words,
          );
        }
      }
    });
  }
}
