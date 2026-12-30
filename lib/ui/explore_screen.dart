import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app_controller.dart';
import '../data/lung_facts.dart';
import '../lung3d/lung_3d.dart';
import 'air_words.dart';
import 'part_words.dart';

const _groups = [
  (
    title: 'Airways',
    parts: [
      LungPart.larynx,
      LungPart.trachea,
      LungPart.cartilageRings,
      LungPart.mainBronchi,
      LungPart.lobarBronchi,
      LungPart.segmentalBronchi,
      LungPart.bronchioles,
      LungPart.alveoli,
    ],
  ),
  (
    title: 'Lobes',
    parts: [
      LungPart.rightUpperLobe,
      LungPart.rightMiddleLobe,
      LungPart.rightLowerLobe,
      LungPart.leftUpperLobe,
      LungPart.lingula,
      LungPart.leftLowerLobe,
    ],
  ),
  (
    title: 'Blood',
    parts: [
      LungPart.pulmonaryArteries,
      LungPart.capillaries,
      LungPart.pulmonaryVeins,
      LungPart.heart,
    ],
  ),
  (
    title: 'Around the lungs',
    parts: [LungPart.pleura, LungPart.diaphragm, LungPart.lymphNodes],
  ),
];

/// The lung on its own, to turn, zoom and take apart (ADR-0025, ADR-0057).
class ExploreScreen extends ConsumerStatefulWidget {
  const ExploreScreen({super.key});
  @override
  ConsumerState<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends ConsumerState<ExploreScreen> {
  final _camera = LungCamera();

  /// Moves the lung along when the phone is turned, and does not start it anew.
  final _view = GlobalKey();
  var _layer = LungLayer.solid;
  var _example = AirExample.own;
  var _coughs = 0;
  LungPart? _part;

  @override
  void dispose() {
    _camera.dispose();
    super.dispose();
  }

  /// Chosen from the list, so the lung may have to open up to show it.
  void _find(LungPart part) => setState(() {
    _part = part;
    if (!part.isOutside && _layer == LungLayer.solid) {
      _layer = LungLayer.seeThrough;
    }
  });

  void _breathe(AirExample example) => setState(() {
    _example = example;
    if (example.air case LungAir.dirty || LungAir.smoke) _coughs++;
  });

  void _reset() {
    setState(() => _part = null);
    _camera.reset();
  }

  Future<void> _showParts() async {
    final part = await showModalBottomSheet<LungPart>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.7,
        ),
        child: _PartList(onPick: (p) => Navigator.pop(context, p)),
      ),
    );
    if (part != null) _find(part);
  }

  @override
  Widget build(BuildContext context) {
    final app = ref.watch(appProvider).value, lung = app?.lung;
    if (app == null || lung == null) return const Scaffold();
    final window = MediaQuery.sizeOf(context);
    // A phone on its side: height is scarce, so everything else goes beside.
    // Half a screen can be low and narrow, with no room there.
    final short = window.height < 500 && window.width >= 600;
    final wide = !short && window.width >= 840;

    final view = Stack(
      key: _view,
      children: [
        Positioned.fill(
          child: Semantics(
            image: true,
            label: 'Your lung in 3D. Choose parts from the list.',
            child: Lung3D(
              look: app.look,
              health: _example.health ?? lung.state.health,
              mood: _example.mood ?? app.mood,
              coughs: _coughs,
              air: _example.air,
              layer: _layer,
              selected: _part,
              camera: _camera,
              onPick: (part) => setState(() => _part = part),
            ),
          ),
        ),
        // Beside the windpipe, where they cover nothing.
        for (final (side, buttons) in [
          (
            Alignment.topLeft,
            [
              (Icons.rotate_right, 'Turn', () => _camera.turn(0.5)),
              (Icons.restart_alt, 'Start over', _reset),
            ],
          ),
          (
            Alignment.topRight,
            [
              (Icons.add, 'Zoom in', () => _camera.zoomBy(1.4)),
              (Icons.remove, 'Zoom out', () => _camera.zoomBy(1 / 1.4)),
            ],
          ),
        ])
          Align(
            alignment: side,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 4,
                children: [
                  for (final (icon, label, action) in buttons)
                    IconButton.filledTonal(
                      onPressed: action,
                      icon: Icon(icon),
                      tooltip: label,
                    ),
                ],
              ),
            ),
          ),
      ],
    );

    final layers = SegmentedButton<LungLayer>(
      showSelectedIcon: false,
      segments: const [
        ButtonSegment(value: LungLayer.solid, label: Text('Outside')),
        ButtonSegment(value: LungLayer.seeThrough, label: Text('See-through')),
        ButtonSegment(value: LungLayer.inside, label: Text('Inside')),
      ],
      selected: {_layer},
      onSelectionChanged: (to) => setState(() {
        _layer = to.single;
        if (_layer == LungLayer.solid && !(_part?.isOutside ?? true)) {
          _part = null;
        }
      }),
    );

    final about = _About(
      part: _part,
      example: _example,
      onBreathe: _breathe,
      maxHeight: short ? double.infinity : window.height * 0.4,
      onClose: _reset,
      onShowParts: wide ? null : _showParts,
    );

    return Scaffold(
      appBar: AppBar(
        leading: BackButton(
          onPressed: () => context.canPop() ? context.pop() : context.go('/'),
        ),
        title: Text('Inside ${lung.name}'),
        backgroundColor: Theme.of(context).colorScheme.surface,
        scrolledUnderElevation: 0,
      ),
      body: SafeArea(
        child: short
            ? Row(
                children: [
                  Expanded(child: view),
                  SizedBox(
                    width: 340,
                    child: Column(
                      children: [
                        layers,
                        Expanded(child: about),
                      ],
                    ),
                  ),
                ],
              )
            : wide
            ? Row(
                children: [
                  SizedBox(
                    width: 260,
                    child: _PartList(onPick: _find, selected: _part),
                  ),
                  const VerticalDivider(width: 1),
                  Expanded(
                    child: Column(
                      children: [
                        const SizedBox(height: 8),
                        layers,
                        Expanded(child: view),
                        about,
                      ],
                    ),
                  ),
                ],
              )
            : Column(
                children: [
                  layers,
                  Expanded(child: view),
                  about,
                ],
              ),
      ),
    );
  }
}

class _About extends StatelessWidget {
  const _About({
    required this.part,
    required this.example,
    required this.onBreathe,
    required this.maxHeight,
    required this.onClose,
    required this.onShowParts,
  });
  final LungPart? part;
  final AirExample example;
  final ValueChanged<AirExample> onBreathe;
  final double maxHeight;
  final VoidCallback onClose;
  final VoidCallback? onShowParts;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final words = part?.words;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: 640, maxHeight: maxHeight),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (words == null) ...[
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  spacing: 8,
                  children: [
                    for (final e in AirExample.values)
                      ChoiceChip(
                        label: Text(e.title),
                        selected: e == example,
                        showCheckmark: false,
                        onSelected: (_) => onBreathe(e),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              if (example == AirExample.own)
                Text(
                  'Drag to turn, pinch or scroll to zoom, and tap a part to '
                  'see what it does.',
                  style: theme.textTheme.bodySmall,
                )
              else ...[
                Text(example.words),
                const SizedBox(height: 4),
                Text(
                  'An example, not a forecast for your own lung.',
                  style: theme.textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: 12),
              _Facts(key: ValueKey(example), facts: factsOn(example.topics)),
            ] else ...[
              Row(
                children: [
                  Expanded(
                    child: Text(words.name, style: theme.textTheme.titleLarge),
                  ),
                  IconButton(
                    onPressed: onClose,
                    icon: const Icon(Icons.close),
                    tooltip: 'Close',
                  ),
                ],
              ),
              Text(words.about),
              const SizedBox(height: 12),
              Text('Smoke and dirty air', style: theme.textTheme.titleSmall),
              Text(words.harm),
              const SizedBox(height: 12),
              _Facts(key: ValueKey(part), facts: factsAbout(part!)),
            ],
            if (onShowParts != null) ...[
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: onShowParts,
                child: const Text('All parts'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// One fact at a time, and a button for the next one.
class _Facts extends StatefulWidget {
  const _Facts({super.key, required this.facts});
  final List<LungFact> facts;

  @override
  State<_Facts> createState() => _FactsState();
}

class _FactsState extends State<_Facts> {
  late final _facts = widget.facts;
  var _at = 0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), colors = theme.colorScheme;
    final fact = _facts[_at];
    return Material(
      color: colors.secondaryContainer,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 8, 6),
        child: DefaultTextStyle.merge(
          style: TextStyle(color: colors.onSecondaryContainer),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                spacing: 6,
                children: [
                  Icon(
                    Icons.lightbulb_outline,
                    size: 18,
                    color: colors.onSecondaryContainer,
                  ),
                  Expanded(
                    child: Text(
                      'Did you know?',
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: colors.onSecondaryContainer,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Text(fact.text),
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Source: ${fact.source}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSecondaryContainer,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () =>
                        setState(() => _at = (_at + 1) % _facts.length),
                    child: const Text('Next fact'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PartList extends StatelessWidget {
  const _PartList({required this.onPick, this.selected});
  final ValueChanged<LungPart> onPick;
  final LungPart? selected;

  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    child: ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        for (final group in _groups) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Text(
              group.title,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          for (final part in group.parts)
            ListTile(
              dense: true,
              title: Text(
                part.words.name,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              selected: part == selected,
              onTap: () => onPick(part),
            ),
        ],
      ],
    ),
  );
}
