import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app_controller.dart';
import '../data/app_store.dart';
import '../data/currencies.dart';
import 'enter_key.dart';
import 'theme.dart';
import 'words.dart';

/// More than any pack has, but not a carton with a slip of the finger.
const _mostInPack = 200;

/// Asks what a pack of cigarettes costs, and saves the answer (ADR-0049).
Future<void> askPackPrice(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => const _PackPriceSheet(),
);

class _PackPriceSheet extends ConsumerStatefulWidget {
  const _PackPriceSheet();
  @override
  ConsumerState<_PackPriceSheet> createState() => _PackPriceSheetState();
}

class _PackPriceSheetState extends ConsumerState<_PackPriceSheet> {
  late final AppSnapshot _app = ref.read(appProvider).requireValue;
  late final PackPrice? _before = _app.money?.price;
  late final _price = TextEditingController(
    text: switch (_before) {
      null => '',
      final before => _asTyped(before.price, Currency.of(before.currency)),
    },
  );
  late final _cigarettes = TextEditingController(
    text: '${_before?.cigarettes ?? ''}',
  );
  late Currency? _currency = switch (_before) {
    null => Currency.ofCountry(_app.place?.country),
    final before => Currency.of(before.currency),
  };

  static String _asTyped(double price, Currency currency) =>
      price == price.roundToDouble()
      ? '${price.round()}'
      : price.toStringAsFixed(currency.decimals);

  /// What was typed, or null while it is not a price yet.
  PackPrice? get _typed {
    final currency = _currency;
    if (currency == null) return null;
    final price = parsePrice(_price.text, currency);
    final cigarettes = int.tryParse(_cigarettes.text) ?? 0;
    return price == null || cigarettes < 1 || cigarettes > _mostInPack
        ? null
        : PackPrice(
            price: price,
            cigarettes: cigarettes,
            currency: currency.code,
          );
  }

  Future<void> _use(PackPrice? price) async {
    final app = ref.read(appProvider.notifier);
    Navigator.pop(context);
    await app.run((s) => s.setPackPrice(price));
  }

  /// Enter can come before the last key is drawn, so this looks again.
  void _save() {
    if (_typed case final typed?) _use(typed);
  }

  Future<void> _pickCurrency() async {
    final picked = await showModalBottomSheet<Currency>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _CurrencyPicker(),
    );
    if (picked == null) return;
    setState(() {
      // "1.250" would be a thousand in most other currencies.
      if (parsePrice(_price.text, _currency ?? picked) case final price?) {
        _price.text = _asTyped(price, picked);
      }
      _currency = picked;
    });
  }

  @override
  void dispose() {
    _price.dispose();
    _cigarettes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currency = _currency, typed = _typed;
    final badPrice =
        _price.text.isNotEmpty &&
        parsePrice(_price.text, currency ?? Currency.of('')) == null;
    final cigarettes = int.tryParse(_cigarettes.text);
    final badPack =
        cigarettes != null && (cigarettes < 1 || cigarettes > _mostInPack);
    return SheetBody(
      title: 'Price of a pack',
      children: [
        TextField(
          controller: _price,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: TextInputAction.next,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp('[0-9.,]')),
            LengthLimitingTextInputFormatter(12),
          ],
          decoration: InputDecoration(
            labelText: 'Price',
            errorText: badPrice ? 'Enter a price, such as 9.50' : null,
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _cigarettes,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.done,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(3),
          ],
          decoration: InputDecoration(
            labelText: 'Cigarettes in a pack',
            // Not filled in: packs of 10 are common in India.
            helperText: 'Often 10 or 20. For single ones, enter 1',
            helperMaxLines: 3,
            errorText: badPack ? 'From 1 to $_mostInPack' : null,
          ),
          onChanged: (_) => setState(() {}),
          onEditingComplete: stayUntil(typed != null),
          onSubmitted: (_) => _save(),
        ),
        const SizedBox(height: 12),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Currency'),
          subtitle: Text(
            currency == null
                ? 'Pick a currency'
                : '${currency.name} (${currency.symbol})',
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: _pickCurrency,
        ),
        const SizedBox(height: 12),
        Text(
          [
            // Shows at once when a point was taken for a comma.
            if (typed != null)
              'That is ${moneyText(typed.perCigarette, typed.currency)} a '
                  'cigarette.',
            _before == null
                ? 'It also counts for the days before today.'
                : 'A new price counts from today on. To correct the days '
                      'before, too, remove the old one first.',
          ].join(' '),
        ),
        const SizedBox(height: 16),
        Wrap(
          alignment: WrapAlignment.end,
          spacing: 8,
          children: [
            if (_before != null)
              TextButton(
                onPressed: () => _use(null),
                child: const Text('Remove'),
              ),
            FilledButton(
              onPressed: typed == null ? null : _save,
              child: const Text('Save'),
            ),
          ],
        ),
      ],
    );
  }
}

/// Every currency there is, found by its name or code.
class _CurrencyPicker extends StatefulWidget {
  const _CurrencyPicker();
  @override
  State<_CurrencyPicker> createState() => _CurrencyPickerState();
}

class _CurrencyPickerState extends State<_CurrencyPicker> {
  static final _byName = [...Currency.all]
    ..sort((a, b) => a.name.compareTo(b.name));
  var _query = '';

  @override
  Widget build(BuildContext context) {
    final query = _query.trim().toLowerCase();
    final found = [
      for (final c in _byName)
        if ('${c.name} ${c.code} ${c.symbol}'.toLowerCase().contains(query)) c,
    ];
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: FractionallySizedBox(
        heightFactor: 0.8,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: TextField(
                onChanged: (text) => setState(() => _query = text),
                decoration: const InputDecoration(
                  labelText: 'Search for a currency',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
            ),
            if (found.isEmpty)
              const Padding(
                padding: EdgeInsets.all(20),
                child: Text('No currency found. Try its code, such as EUR.'),
              ),
            Expanded(
              child: ListView.builder(
                itemCount: found.length,
                itemBuilder: (context, i) => ListTile(
                  title: Text(found[i].name),
                  trailing: Text(
                    found[i].symbol == found[i].code
                        ? found[i].code
                        : '${found[i].symbol} · ${found[i].code}',
                  ),
                  onTap: () => Navigator.pop(context, found[i]),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
