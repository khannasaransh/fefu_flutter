import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show WidgetsBinding;
import 'package:lung_model/lung_model.dart';

import '../data/app_state.dart';
import '../ui/lung_character.dart';
import '../ui/words.dart';
import 'home_widget.dart';

/// The widget on Android. Its words and its picture are made here, so that
/// LungWidget.kt only has to lay them out.
class DeviceHomeWidget implements HomeWidget {
  static const _channel = MethodChannel('fefu/home_widget');

  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Drawing takes a moment, and most changes leave the lung as it is.
  Uint8List? _image;
  (CharacterLook, int, Mood)? _drawn;

  @override
  Future<void> show(AppSnapshot app) async {
    if (app.phase == AppPhase.onboarding) {
      return _channel.invokeMethod('clear');
    }
    final words = homeWidgetWords(
      app,
      clock24: WidgetsBinding.instance.platformDispatcher.alwaysUse24HourFormat,
    );
    if (words == null) return;
    await _channel.invokeMethod('show', {
      'now': _page(words.now),
      'day': words.after?.day,
      'after': words.after == null ? null : _page(words.after!.page),
      'image': switch (app.lung) {
        final lung? => await _draw(app.look, lung.state, app.mood),
        null => null,
      },
    });
  }

  Map<String, String?> _page(HomeWidgetPage page) => {
    'title': page.title,
    'text': page.text,
    'oneRow': page.oneRow,
    'note': page.note,
    'picture': page.picture,
  };

  Future<Uint8List> _draw(
    CharacterLook look,
    LungState state,
    Mood mood,
  ) async {
    final asked = (look, state.health.round(), mood);
    if (_image case final image? when _drawn == asked) return image;
    final image = await lungPicture(
      look: look,
      health: asked.$2.toDouble(),
      mood: mood,
    );
    _drawn = asked;
    return _image = image;
  }
}
