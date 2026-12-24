import 'package:airapp_flutter/services/land_file.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final messages =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;

  void answer(ByteData? file) =>
      messages.setMockMessageHandler('flutter/assets', (_) async => file);
  tearDown(() => messages.setMockMessageHandler('flutter/assets', null));

  test('the map comes with the app', () async {
    expect((await loadLand())!.at(19.07, 72.88).coast, isTrue); // Mumbai
  });

  test('a map that is missing or not whole is no map', () async {
    answer(null);
    expect(await loadLand(), isNull);
    // As from a web server that answers with a page of its own.
    answer(ByteData.sublistView(Uint8List.fromList('<!DOCTYPE'.codeUnits)));
    expect(await loadLand(), isNull);
  });
}
