import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app_controller.dart';
import '../data/app_store.dart';
import '../data/comparison.dart';
import '../data/week_summary.dart';
import '../services/picture_sharer.dart';
import 'city_picker.dart';
import 'motion.dart';
import 'share_card.dart';
import 'theme.dart';
import 'words.dart';

/// Opens the card for this [milestone], this [week] or the [sharedComparison],
/// or else for the user's progress.
void openShare(
  BuildContext context, {
  Milestone? milestone,
  WeekSummary? week,
  bool comparison = false,
}) {
  final of = {
    'milestone': ?milestone?.id,
    if (week != null) 'week': '${week.number}',
    if (comparison) 'comparison': 'last',
  };
  context.push(
    Uri(path: '/share', queryParameters: of.isEmpty ? null : of).toString(),
    extra: openFrom(context),
  );
}

/// The comparison to share. It is only a question, so it is nowhere else
/// (ADR-0032).
final sharedComparison = NotifierProvider<SharedComparison, Comparison?>(
  SharedComparison.new,
);

class SharedComparison extends Notifier<Comparison?> {
  @override
  Comparison? build() {
    // It goes with its lung, also when everything is deleted.
    ref.watch(appProvider.select((app) => app.value?.lung?.id));
    return null;
  }

  void choose(Comparison comparison) => state = comparison;
}

/// Shows the picture exactly as others will get it, and what may be on it. It
/// is made here and goes only where the user sends it (ADR-0047).
class ShareScreen extends ConsumerStatefulWidget {
  const ShareScreen({
    super.key,
    this.milestoneId,
    this.week,
    this.comparison = false,
  });

  /// At most one of these three is given. None is for the user's progress.
  final String? milestoneId;

  /// The number of a week.
  final String? week;
  final bool comparison;

  @override
  ConsumerState<ShareScreen> createState() => _ShareScreenState();
}

class _ShareScreenState extends ConsumerState<ShareScreen> {
  final _picture = GlobalKey();
  var _shape = CardShape.tall;
  var _cigarettes = false, _name = false;

  /// The one that is on the picture. Null at first.
  String? _city;
  var _busy = false;

  /// The chosen time, among those that there are.
  int? _days;

  /// A web page can be opened here directly, with nothing to go back to.
  void _close() => context.canPop() ? context.pop() : context.go('/trends');

  Future<void> _showCity(String? known) async {
    final city =
        known ??
        (await askCity(context, title: 'Which city goes on it?'))?.shortLabel;
    if (mounted) setState(() => _city = city);
  }

  Future<Uint8List> _png() async {
    final card = _picture.currentContext!.findRenderObject()!;
    final image = await (card as RenderRepaintBoundary).toImage(
      pixelRatio: CardShape.pixels,
    );
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return png!.buffer.asUint8List();
  }

  Future<void> _share(BuildContext button) async {
    final messenger = ScaffoldMessenger.of(context);
    void say(String text) => messenger
      ..removeCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
    final Services(:pictures, :files) = ref.read(servicesProvider);
    final box = button.findRenderObject()! as RenderBox;
    final from = box.localToGlobal(Offset.zero) & box.size;
    try {
      setState(() => _busy = true);
      final png = await _png();
      // The menu says nothing on some devices when it is closed.
      if (mounted) setState(() => _busy = false);
      if (await pictures.share(png, from: from)) return;
      if (await files.save(pictureName, png, type: 'image/png')) {
        say('The share menu did not open, so the picture was saved.');
      }
    } catch (e) {
      debugPrint('Could not share: $e');
      if (mounted) setState(() => _busy = false);
      say('The picture could not be shared. Try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = ref.watch(appProvider).value;
    if (app == null || app.lung == null) return const Scaffold();
    final ShareScreen(:milestoneId, week: number, comparison: compared) =
        widget;
    final progress = milestoneId == null && number == null && !compared
        ? progressCards(app)
        : const <({int? days, CardWords words})>[];
    final chosen =
        progress.where((p) => p.days == _days).firstOrNull ??
        progress.firstOrNull;
    final milestone = app.milestones
        .where((m) => m.id == milestoneId)
        .firstOrNull;
    final week = weekSummaries(
      app.lung!,
    ).where((w) => '${w.number}' == number).firstOrNull;
    final comparison = compared ? ref.watch(sharedComparison) : null;
    final words = milestone != null
        ? milestoneCard(app, milestone)
        : week != null
        ? weekSummaryCard(app, week)
        : comparison != null
        ? comparisonCard(app, comparison)
        : chosen?.words;

    final bar = AppBar(
      // The phone's own icons above it take their colour from this one.
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      scrolledUnderElevation: 0,
      title: const Text('Share'),
      leading: IconButton(
        tooltip: 'Close',
        onPressed: _close,
        icon: const Icon(Icons.close),
      ),
    );
    if (words == null) {
      return Scaffold(
        appBar: bar,
        body: const PageBody(
          children: [Text('There is nothing to share here at the moment.')],
        ),
      );
    }

    final preview = Semantics(
      container: true,
      label: 'The picture',
      child: Center(
        child: AspectRatio(
          aspectRatio: _shape.size.aspectRatio,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: FittedBox(
              child: RepaintBoundary(
                key: _picture,
                child: ShareCard(
                  app: app,
                  words: words,
                  shape: _shape,
                  city: _city,
                  showCigarettes: _cigarettes,
                  showName: _name,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final choices = [
      if (progress.length > 1)
        _Choice(
          options: {
            for (final (:days, words: _) in progress)
              days: days == null ? 'Since the start' : '$days days',
          },
          chosen: chosen!.days,
          onChoose: (days) => setState(() => _days = days),
        ),
      _Choice(
        options: const {CardShape.tall: 'Tall', CardShape.square: 'Square'},
        chosen: _shape,
        onChoose: (shape) => setState(() => _shape = shape),
      ),
      const Padding(
        padding: EdgeInsets.fromLTRB(4, 8, 4, 0),
        child: Text('Only what you see is on the picture. You can add:'),
      ),
      Column(
        children: [
          SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            visualDensity: VisualDensity.compact,
            title: const Text('City'),
            subtitle: Text(
              _city ??
                  words.city ??
                  'Pick one. $appName only knows your rough area',
            ),
            value: _city != null,
            onChanged: (on) =>
                on ? _showCity(words.city) : setState(() => _city = null),
          ),
          for (final (title, text, on, turn) in [
            (
              'Cigarettes',
              words.cigarettes,
              _cigarettes,
              (bool on) => _cigarettes = on,
            ),
            ('Your lung’s name', words.name, _name, (bool on) => _name = on),
          ])
            if (text != null)
              SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                visualDensity: VisualDensity.compact,
                title: Text(title),
                subtitle: Text(text),
                value: on,
                onChanged: (on) => setState(() => turn(on)),
              ),
        ],
      ),
    ];
    final share = Builder(
      builder: (button) => FilledButton.icon(
        onPressed: _busy ? null : () => _share(button),
        icon: const Icon(Icons.share),
        label: const Text('Share'),
      ),
    );

    // Windows, and a phone on its side.
    final wide = MediaQuery.sizeOf(context).width >= 600;
    return Scaffold(
      appBar: bar,
      // Here, so that a message appears above it and not over it.
      bottomNavigationBar: wide
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: share,
              ),
            ),
      body: LayoutBuilder(
        builder: (context, box) {
          if (wide) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                child: Row(
                  spacing: 24,
                  children: [
                    Expanded(child: preview),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 420),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            spacing: 10,
                            children: [
                              Flexible(
                                child: SingleChildScrollView(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    spacing: 10,
                                    children: choices,
                                  ),
                                ),
                              ),
                              share,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }
          return SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: [
                // What a switch does can be seen above it.
                SizedBox(
                  height: (box.maxHeight * 0.5).clamp(220, 520),
                  child: preview,
                ),
                ...choices,
              ],
            ),
          );
        },
      ),
    );
  }
}

/// One of a few, side by side.
class _Choice<T> extends StatelessWidget {
  const _Choice({
    required this.options,
    required this.chosen,
    required this.onChoose,
  });
  final Map<T, String> options;
  final T chosen;
  final ValueChanged<T> onChoose;

  @override
  Widget build(BuildContext context) => SegmentedButton<T>(
    showSelectedIcon: false,
    segments: [
      for (final MapEntry(:key, :value) in options.entries)
        ButtonSegment(value: key, label: Text(value)),
    ],
    selected: {chosen},
    onSelectionChanged: (picked) => onChoose(picked.single),
  );
}

/// Opens the card for a milestone.
class ShareMilestone extends StatelessWidget {
  const ShareMilestone(this.milestone, {super.key});
  final Milestone milestone;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Share',
    onPressed: () => openShare(context, milestone: milestone),
    icon: const Icon(Icons.share_outlined),
  );
}
