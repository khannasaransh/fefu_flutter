import 'dart:ui' as ui;

import 'package:airapp_flutter/ui/mochi_lung.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lung_model/lung_model.dart';

void main() {
  final box = GlobalKey();

  Future<void> show(
    WidgetTester tester, {
    double health = 100,
    Mood mood = Mood.content,
    int coughs = 0,
    bool still = true,
  }) async {
    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(disableAnimations: still),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: RepaintBoundary(
              key: box,
              child: SizedBox(
                width: 300,
                height: 300,
                child: MochiLung(health: health, mood: mood, coughs: coughs),
              ),
            ),
          ),
        ),
      ),
    );
    if (still) await tester.pumpAndSettle();
  }

  /// What is on screen, as red, green, blue and alpha.
  Future<Uint8List> look(WidgetTester tester) async {
    final data = await tester.runAsync(() async {
      final image =
          await (box.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary)
              .toImage();
      final bytes = await image.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      );
      image.dispose();
      return bytes!.buffer.asUint8List();
    });
    return data!;
  }

  testWidgets('every mood has its own face', (tester) async {
    final faces = <Mood, Uint8List>{};
    for (final mood in Mood.values) {
      await show(tester, health: 60, mood: mood);
      faces[mood] = await look(tester);
    }
    for (final a in Mood.values) {
      for (final b in Mood.values) {
        if (a.index < b.index) {
          expect(
            listEquals(faces[a], faces[b]),
            isFalse,
            reason: '${a.name} looks the same as ${b.name}',
          );
        }
      }
    }
  });

  testWidgets('the worse its health, the less pink it is', (tester) async {
    final pink = <double>[];
    for (final health in [100.0, 70.0, 40.0, 10.0]) {
      await show(tester, health: health, mood: Mood.uneasy);
      final p = await look(tester);
      var sum = 0.0;
      for (var i = 0; i < p.length; i += 4) {
        if (p[i + 3] == 255) sum += p[i] - p[i + 1];
      }
      pink.add(sum);
    }
    expect(pink, [...pink]..sort((a, b) => b.compareTo(a)));
    expect(pink.last, lessThan(pink.first / 2));
  });

  testWidgets('can be turned, and a double tap turns it back', (tester) async {
    await show(tester);
    final front = await look(tester);
    await tester.drag(find.byType(MochiLung), const Offset(80, 0));
    await tester.pumpAndSettle();
    expect(listEquals(await look(tester), front), isFalse);
    await tester.tap(find.byType(MochiLung));
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tap(find.byType(MochiLung));
    await tester.pumpAndSettle();
    expect(listEquals(await look(tester), front), isTrue);
  });

  testWidgets('stays still when animations are off, even when it coughs', (
    tester,
  ) async {
    await show(tester);
    final before = await look(tester);
    await show(tester, coughs: 1);
    await tester.pump(const Duration(milliseconds: 200));
    expect(listEquals(await look(tester), before), isTrue);
  });
}
