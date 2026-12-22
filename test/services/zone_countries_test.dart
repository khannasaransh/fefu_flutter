import 'package:airapp_flutter/services/zone_countries.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a time zone tells the country it belongs to', () {
    expect(countryOfZone('Asia/Kolkata'), 'IN');
    expect(countryOfZone('America/New_York'), 'US');
    expect(countryOfZone('America/Toronto'), 'CA');
    expect(countryOfZone('Europe/London'), 'GB');
    expect(countryOfZone('Australia/Perth'), 'AU');
    expect(countryOfZone('America/Argentina/Buenos_Aires'), 'AR');
  });

  test('older names still work, since Chrome and Windows report them', () {
    expect(countryOfZone('Asia/Calcutta'), 'IN');
    expect(countryOfZone('Europe/Kiev'), 'UA');
    expect(countryOfZone('US/Pacific'), 'US');
  });

  test('zones that now share a clock keep their own country', () {
    expect(countryOfZone('Europe/Oslo'), 'NO'); // same clock as Berlin
    expect(countryOfZone('Atlantic/Reykjavik'), 'IS'); // as Abidjan
    expect(countryOfZone('Iceland'), 'IS');
    expect(countryOfZone('America/Coral_Harbour'), 'CA'); // as Panama
  });

  test('zones that belong to no country give none', () {
    for (final zone in ['UTC', 'Etc/GMT+5', 'CET', 'EST', '', 'Moon/Base']) {
      expect(countryOfZone(zone), isNull, reason: zone);
    }
  });
}
