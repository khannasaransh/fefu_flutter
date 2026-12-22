import 'dart:io';

/// Writes lib/services/zone_countries.dart from the public-domain IANA time
/// zone data. Pass a folder with `zone.tab` and `tzdata.zi`; Git for Windows
/// has one in mingw64/share/zoneinfo:
///
///   dart run tool/build_zone_countries.dart "C:/Program Files/Git/mingw64/share/zoneinfo"
void main(List<String> args) {
  final data = File('${args.single}/tzdata.zi').readAsLinesSync();
  final countries = <String, String>{
    for (final line in File('${args.single}/zone.tab').readAsLinesSync())
      if (!line.startsWith('#'))
        if (line.split('\t') case [final country, _, final zone, ...])
          zone: country,
  };

  // Older names point to a current one, usually in the same country.
  final aliases = <String, String>{};
  for (final line in data) {
    if (line.split(' ') case ['L', final current, final old]) {
      if (countries[current] case final country?
          when !countries.containsKey(old) && !_noCountry.contains(old)) {
        aliases[old] = country;
      }
    }
  }
  countries
    ..addAll(aliases)
    ..addAll(_elsewhere);

  final zones = <String, List<String>>{};
  for (final MapEntry(key: zone, value: country) in countries.entries) {
    zones.putIfAbsent(country, () => []).add(zone);
  }
  final version = data.first.split(' ').last;
  final out = StringBuffer('''
// Written by tool/build_zone_countries.dart from the IANA time zone data,
// version $version. Do not edit by hand.

/// The two-letter code of the country a time zone such as "Asia/Kolkata" is
/// used in, or null for zones without a country, such as "UTC".
String? countryOfZone(String zone) => _countries[zone];

final _countries = {
  for (final MapEntry(key: country, value: zones) in _zones.entries)
    for (final zone in zones.split(' ')) zone: country,
};

const _zones = {
''');
  for (final country in zones.keys.toList()..sort()) {
    out.writeln("  '$country': '${(zones[country]!..sort()).join(' ')}',");
  }
  out.writeln('};');
  File('lib/services/zone_countries.dart').writeAsStringSync('$out');
  stdout.writeln('${countries.length} zones, ${zones.length} countries');
}

/// Clocks shared by a whole region.
const _noCountry = {
  'CET', 'CST6CDT', 'EET', 'EST', 'EST5EDT', 'HST', 'MET', 'MST', 'MST7MDT', //
  'PST8PDT', 'WET',
};

/// Older names that point to a zone in another country with the same clock.
const _elsewhere = {
  'Africa/Asmera': 'ER',
  'Africa/Timbuktu': 'ML',
  'America/Coral_Harbour': 'CA',
  'America/Virgin': 'VI',
  'Antarctica/South_Pole': 'AQ',
  'Atlantic/Jan_Mayen': 'SJ',
  'Iceland': 'IS',
  'Pacific/Johnston': 'UM',
  'Pacific/Ponape': 'FM',
  'Pacific/Truk': 'FM',
  'Pacific/Yap': 'FM',
};
