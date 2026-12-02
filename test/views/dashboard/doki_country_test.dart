import 'package:fl_clash/views/dashboard/doki_country.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('detectDokiCountry', () {
    test('reads a country flag from a proxy label', () {
      expect(detectDokiCountry('🇮🇷 IR-01')?.code, 'IR');
    });

    test('reads a full country or city name', () {
      expect(detectDokiCountry('VLESS Frankfurt 03')?.code, 'DE');
      expect(detectDokiCountry('سرور آلمان ۲')?.code, 'DE');
    });

    test('reads a delimited ISO country code', () {
      expect(detectDokiCountry('node-US-04')?.code, 'US');
    });

    test('does not treat letters inside an unrelated word as a country', () {
      expect(detectDokiCountry('custom-node-04'), isNull);
    });
  });

  test('countryFlagEmoji converts an ISO country code to a flag', () {
    expect(countryFlagEmoji('IR'), '🇮🇷');
    expect(countryFlagEmoji('invalid'), '🌐');
  });
}
