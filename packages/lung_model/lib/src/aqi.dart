class Aqi {
  const Aqi(this.value, this.label);
  final int value;
  final String label;
}

typedef _Band = ({
  double pmLow,
  double pmHigh,
  int low,
  int high,
  String label,
});

const _us = <_Band>[
  (pmLow: 0, pmHigh: 9, low: 0, high: 50, label: 'Good'),
  (pmLow: 9.1, pmHigh: 35.4, low: 51, high: 100, label: 'Moderate'),
  (pmLow: 35.5, pmHigh: 55.4, low: 101, high: 150, label: 'Unhealthy for some'),
  (pmLow: 55.5, pmHigh: 125.4, low: 151, high: 200, label: 'Unhealthy'),
  (pmLow: 125.5, pmHigh: 225.4, low: 201, high: 300, label: 'Very unhealthy'),
  (pmLow: 225.5, pmHigh: 325.4, low: 301, high: 500, label: 'Hazardous'),
];

const _india = <_Band>[
  (pmLow: 0, pmHigh: 30, low: 0, high: 50, label: 'Good'),
  (pmLow: 31, pmHigh: 60, low: 51, high: 100, label: 'Satisfactory'),
  (pmLow: 61, pmHigh: 90, low: 101, high: 200, label: 'Moderately polluted'),
  (pmLow: 91, pmHigh: 120, low: 201, high: 300, label: 'Poor'),
  (pmLow: 121, pmHigh: 250, low: 301, high: 400, label: 'Very poor'),
  // The official band is open-ended; 380 is where the index reaches its cap.
  (pmLow: 251, pmHigh: 380, low: 401, high: 500, label: 'Severe'),
];

const _europe = <_Band>[
  (pmLow: 0, pmHigh: 5, low: 0, high: 20, label: 'Good'),
  (pmLow: 5, pmHigh: 15, low: 20, high: 40, label: 'Fair'),
  (pmLow: 15, pmHigh: 50, low: 40, high: 60, label: 'Moderate'),
  (pmLow: 50, pmHigh: 90, low: 60, high: 80, label: 'Poor'),
  (pmLow: 90, pmHigh: 140, low: 80, high: 100, label: 'Very poor'),
  (pmLow: 140, pmHigh: 500, low: 100, high: 244, label: 'Extremely poor'),
];

const _europeanCountries = {
  'AT', 'BE', 'BG', 'CH', 'CY', 'CZ', 'DE', 'DK', 'EE', 'ES', 'FI', 'FR', //
  'GB', 'GR', 'HR', 'HU', 'IE', 'IS', 'IT', 'LI', 'LT', 'LU', 'LV', 'MT',
  'NL', 'NO', 'PL', 'PT', 'RO', 'SE', 'SI', 'SK',
};

enum AqiScale {
  us(_us, 10),
  europe(_europe, 10),
  india(_india, 1);

  const AqiScale(this._bands, this._precision);
  final List<_Band> _bands;

  /// Steps per µg/m³ that the official table rounds to.
  final int _precision;

  static AqiScale forCountry(String? code) {
    final c = code?.toUpperCase();
    if (c == 'IN') return india;
    return _europeanCountries.contains(c) ? europe : us;
  }
}

/// Converts a mean PM2.5 (µg/m³) to a display index. Never used by the model.
Aqi aqi(AqiScale scale, double pm25) {
  final pm = (pm25 * scale._precision).round() / scale._precision;
  for (final b in scale._bands) {
    if (pm <= b.pmHigh) {
      final share = (pm - b.pmLow) / (b.pmHigh - b.pmLow);
      return Aqi((b.low + share * (b.high - b.low)).round(), b.label);
    }
  }
  return Aqi(scale._bands.last.high, scale._bands.last.label);
}
