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
import 'package:lung_model/lung_model.dart';

import '../fakes.dart';

typedef _Card = (String, String, String?, List<CardLung>);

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
    // A comparison can also go the other way.
    expect(title(2.4, 6.1), 'From 2.4 to 6.1 years lost');
    expect(title(0, 6.1), 'From 0 to 6.1 years lost');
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
      const good = (health: 90.0, mood: Mood.happy, caption: 'What if');
      const bad = (health: 20.0, mood: Mood.sad, caption: 'If nothing changes');
      const question =
          'What if I did not smoke, lived elsewhere, wore an N95 outside and '
          'had an air purifier?';
      for (final (title, date, note, lungs) in <_Card>[
        ('3650 smoke-free days in a row', '30 Sep 2026', null, []),
        (yearsLostTitle(11.4, 10.4), '30 Sep 2026', null, []),
        (
          yearsLostTitle(1.9, 0.9),
          '29 Dec 2026 to 4 Jan 2027',
          'at this rate, because the air was better',
          [],
        ),
        (
          yearsLostTitle(1.9, 0.9),
          question,
          'in 30 days, at this rate',
          [bad, good],
        ),
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            home: Center(
              child: ShareCard(
                app: app,
                shape: shape,
                words: CardWords(
                  when: date,
                  title: title,
                  note: note ?? 'at this rate',
                  lungs: lungs,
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
        final drawn = find.byType(LungCharacter);
        final lungsAt = [
          for (var i = 0; i < drawn.evaluate().length; i++)
            tester.getRect(drawn.at(i)),
        ];
        expect(lungsAt, hasLength(lungs.isEmpty ? 1 : 2));
        for (final lung in lungsAt) {
          expect(lung.height, greaterThan(lungs.isEmpty ? 80 : 60));
        }
        for (final text in find.byType(Text).evaluate()) {
          final words = (text.widget as Text).data!;
          final at = tester.getRect(find.byWidget(text.widget));
          for (final lung in lungsAt) {
            expect(lung.deflate(1).overlaps(at), isFalse, reason: words);
          }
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
