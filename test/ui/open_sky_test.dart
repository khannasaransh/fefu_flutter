import 'dart:math';

import 'package:airapp_flutter/data/app_state.dart';
import 'package:airapp_flutter/ui/open_sky.dart';
import 'package:airapp_flutter/ui/share_card.dart';
import 'package:airapp_flutter/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

double _contrast(double a, double b) => (max(a, b) + 0.05) / (min(a, b) + 0.05);

void main() {
  // Words stand anywhere in front of the air, with nothing behind them.
  for (final (where, size, hasSun) in [
    ('the screen', const Size(390, 844), true),
    for (final shape in CardShape.values)
      ('a ${shape.name} card', shape.size, false),
  ]) {
    for (final backdrop in Backdrop.values) {
      testWidgets('words can be read on $where in front of: ${backdrop.name}', (
        tester,
      ) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final box = GlobalKey();
        for (final brightness in Brightness.values) {
          for (final pm25 in [0.0, 45.0, 200.0]) {
            final theme = lungTheme(brightness);
            await tester.pumpWidget(
              MediaQuery(
                data: const MediaQueryData(disableAnimations: true),
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Theme(
                    data: theme,
                    child: RepaintBoundary(
                      key: box,
                      child: OpenSky(
                        key: UniqueKey(),
                        pm25: pm25,
                        backdrop: backdrop,
                        hasSun: hasSun,
                      ),
                    ),
                  ),
                ),
              ),
            );
            final pixels = await tester.runAsync(() async {
              final image =
                  await (box.currentContext!.findRenderObject()!
                          as RenderRepaintBoundary)
                      .toImage();
              final data = await image.toByteData();
              image.dispose();
              return data!.buffer.asUint8List();
            });
            final ink = theme.colorScheme.onSurface.computeLuminance();
            var total = 0, poor = 0;
            for (var i = 0; i < pixels!.length; i += 4 * 7) {
              final light = Color.fromARGB(
                255,
                pixels[i],
                pixels[i + 1],
                pixels[i + 2],
              ).computeLuminance();
              total++;
              if (_contrast(light, ink) < 4.5) poor++;
            }
            // Small things such as the boat or a flower may be darker.
            expect(
              poor / total,
              lessThan(0.02),
              reason: '${brightness.name}, PM2.5 of $pm25',
            );
          }
        }
      });
    }
  }
}
