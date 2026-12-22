import 'package:lung_model/lung_model.dart';
import 'package:test/test.dart';

/// Band edges come from the published tables linked in docs/lung-model.md,
/// section 8.
void main() {
  test('US AQI uses the 2024 EPA bands', () {
    expect(aqi(AqiScale.us, 9).value, 50);
    expect(aqi(AqiScale.us, 35.4).value, 100);
    expect(aqi(AqiScale.us, 125.4).value, 200);
    expect(aqi(AqiScale.us, 125.4).label, 'Unhealthy');
    expect(aqi(AqiScale.us, 125.5).label, 'Very unhealthy');
    expect(aqi(AqiScale.us, 900).value, 500);
  });

  test('India NAQI matches the worked examples of the official method', () {
    expect(aqi(AqiScale.india, 30).value, 50);
    expect(aqi(AqiScale.india, 31).value, 51);
    expect(aqi(AqiScale.india, 60).value, 100);
    expect(aqi(AqiScale.india, 150).value, closeTo(323, 1));
    expect(aqi(AqiScale.india, 150).label, 'Very poor');
    expect(aqi(AqiScale.india, 900).value, 500);
  });

  test('European index uses its own bands', () {
    expect(aqi(AqiScale.europe, 5).value, 20);
    expect(aqi(AqiScale.europe, 50).value, 60);
    expect(aqi(AqiScale.europe, 50).label, 'Moderate');
    expect(aqi(AqiScale.europe, 200).label, 'Extremely poor');
  });

  test('the scale follows the country, with US as the default', () {
    expect(AqiScale.forCountry('IN'), AqiScale.india);
    expect(AqiScale.forCountry('de'), AqiScale.europe);
    expect(AqiScale.forCountry('US'), AqiScale.us);
    expect(AqiScale.forCountry(null), AqiScale.us);
  });
}
