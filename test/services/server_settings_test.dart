import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Everything in `server.json` ends up inside the app, where anyone can read
/// it. The secret key opens every user's records, so it must never be there.
void main() {
  final settings =
      jsonDecode(File('server.json').readAsStringSync())
          as Map<String, dynamic>;
  final url = settings['SUPABASE_URL'] as String;
  final key = settings['SUPABASE_KEY'] as String;

  test('server.json holds only the address and the key', () {
    expect(settings.keys, unorderedEquals(['SUPABASE_URL', 'SUPABASE_KEY']));
  });

  test('the key is the publishable one, or not filled in yet', () {
    expect(
      key.isEmpty || key.startsWith('sb_publishable_'),
      isTrue,
      reason:
          'Use the key that starts with sb_publishable_. If this was a secret '
          'key, replace it in the Supabase dashboard now.',
    );
  });

  test('the address is a project’s, or not filled in yet', () {
    expect(url, matches(r'^(https://[a-z0-9]+\.supabase\.co)?$'));
    expect(url.isEmpty, key.isEmpty, reason: 'Fill in both or neither.');
  });
}
