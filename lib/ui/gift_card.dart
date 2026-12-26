import 'package:flutter/material.dart';
import 'package:lung_model/lung_model.dart' show Mood;

import '../data/app_state.dart';
import '../data/purchases.dart';
import 'lung_character.dart';
import 'open_sky.dart';
import 'words.dart';

/// What the lung on a gift card looks like. It is always a healthy sample, and
/// never the giver's own (ADR-0054).
enum GiftDesign {
  meadow(CharacterLook.fefu, Backdrop.meadow),
  mountains(CharacterLook.sprout, Backdrop.mountains),
  coast(CharacterLook.duo, Backdrop.coast),
  aurora(CharacterLook.nova, Backdrop.aurora);

  const GiftDesign(this.look, this.backdrop);
  final CharacterLook look;
  final Backdrop backdrop;
}

/// The longest message that fits on a card.
const giftMessageLength = 120;

/// The words that go along with the picture, because nobody can tap a link on
/// it. [webAddress] is empty while there is no page for gifts.
String giftText(String code, {required String webAddress}) {
  final typed = codeInGroups(code);
  return webAddress.isEmpty
      ? 'A digital lung for you. Get the $appName app and enter this code: '
            '$typed'
      // After the #, it is not sent to whoever runs the web page.
      : 'A digital lung for you, in $appName: $webAddress/gift/#$typed\n'
            'Or enter this code in the app: $typed';
}

/// The picture that a lung is given with. The same on every device, whatever
/// its text size.
class GiftCard extends StatelessWidget {
  const GiftCard({
    super.key,
    required this.design,
    required this.code,
    this.message = '',
  });
  final GiftDesign design;

  /// Null on an example.
  final String? code;
  final String message;

  static const size = Size(360, 450);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    TextStyle style(double size, FontWeight weight) =>
        theme.textTheme.bodyMedium!.copyWith(
          color: theme.colorScheme.onSurface,
          fontSize: size,
          fontWeight: weight,
          height: 1.25,
          letterSpacing: 0,
        );
    return MediaQuery(
      data: const MediaQueryData(disableAnimations: true),
      child: SizedBox.fromSize(
        size: size,
        child: Stack(
          fit: StackFit.expand,
          children: [
            OpenSky(pm25: 5, backdrop: design.backdrop, hasSun: false),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 16),
              child: Column(
                children: [
                  Text(
                    'A lung for you',
                    style: style(
                      34,
                      FontWeight.w700,
                    ).copyWith(height: 1.1, letterSpacing: -0.8),
                  ),
                  if (message.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        message,
                        textAlign: TextAlign.center,
                        // Someone can press Enter often.
                        maxLines: 5,
                        overflow: TextOverflow.ellipsis,
                        style: style(17, FontWeight.w500),
                      ),
                    ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: AspectRatio(
                      aspectRatio: lungShape,
                      child: Semantics(
                        image: true,
                        label: 'A healthy digital lung',
                        child: LungCharacter(
                          look: design.look,
                          health: 100,
                          mood: Mood.happy,
                          playful: false,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface.withValues(alpha: 0.86),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 8,
                      ),
                      child: Column(
                        children: [
                          Text(
                            'Enter this code in the $appName app',
                            style: style(13, FontWeight.w500),
                          ),
                          Text(
                            code == null
                                ? '•••• •••• ••••'
                                : codeInGroups(code!),
                            semanticsLabel: code == null ? 'Your code' : null,
                            style: style(
                              25,
                              FontWeight.w700,
                            ).copyWith(letterSpacing: 1),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(appName, style: style(18, FontWeight.w700)),
                      Text(
                        'Look after a digital lung',
                        style: style(13, FontWeight.w500),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
