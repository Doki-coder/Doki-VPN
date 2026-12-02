/// Country metadata used by Doki's offline server map.
///
/// Country locations are display anchors, not claims about a server's exact
/// physical data-centre location. The country is inferred from the node label
/// until a more authoritative location source is available.
class DokiCountry {
  const DokiCountry({
    required this.code,
    required this.englishName,
    required this.persianName,
    required this.latitude,
    required this.longitude,
    this.aliases = const [],
  });

  final String code;
  final String englishName;
  final String persianName;
  final double latitude;
  final double longitude;
  final List<String> aliases;

  String get flagEmoji => countryFlagEmoji(code);

  String displayName({required bool persian}) =>
      persian ? persianName : englishName;
}

const dokiCountryCatalog = <DokiCountry>[
  DokiCountry(
    code: 'AE', englishName: 'United Arab Emirates', persianName: 'امارات',
    latitude: 24.4, longitude: 54.4,
    aliases: ['AE', 'UAE', 'Dubai', 'Abu Dhabi', 'امارات', 'دبی'],
  ),
  DokiCountry(
    code: 'AM', englishName: 'Armenia', persianName: 'ارمنستان',
    latitude: 40.2, longitude: 44.5,
    aliases: ['AM', 'Armenia', 'ارمنستان'],
  ),
  DokiCountry(
    code: 'AR', englishName: 'Argentina', persianName: 'آرژانتین',
    latitude: -34.6, longitude: -58.4,
    aliases: ['AR', 'Argentina', 'آرژانتین'],
  ),
  DokiCountry(
    code: 'AT', englishName: 'Austria', persianName: 'اتریش',
    latitude: 47.5, longitude: 14.5,
    aliases: ['AT', 'Austria', 'اتریش'],
  ),
  DokiCountry(
    code: 'AU', englishName: 'Australia', persianName: 'استرالیا',
    latitude: -25.3, longitude: 133.8,
    aliases: ['AU', 'Australia', 'Sydney', 'استرالیا'],
  ),
  DokiCountry(
    code: 'AZ', englishName: 'Azerbaijan', persianName: 'آذربایجان',
    latitude: 40.4, longitude: 49.9,
    aliases: ['AZ', 'Azerbaijan', 'آذربایجان'],
  ),
  DokiCountry(
    code: 'BR', englishName: 'Brazil', persianName: 'برزیل',
    latitude: -10.8, longitude: -52.9,
    aliases: ['BR', 'Brazil', 'برزیل'],
  ),
  DokiCountry(
    code: 'CA', englishName: 'Canada', persianName: 'کانادا',
    latitude: 56.1, longitude: -106.3,
    aliases: ['CA', 'Canada', 'کانادا'],
  ),
  DokiCountry(
    code: 'CH', englishName: 'Switzerland', persianName: 'سوئیس',
    latitude: 46.8, longitude: 8.2,
    aliases: ['CH', 'Switzerland', 'Swiss', 'سوئیس'],
  ),
  DokiCountry(
    code: 'CZ', englishName: 'Czechia', persianName: 'چک',
    latitude: 49.8, longitude: 15.5,
    aliases: ['CZ', 'Czechia', 'Czech Republic', 'چک'],
  ),
  DokiCountry(
    code: 'DE', englishName: 'Germany', persianName: 'آلمان',
    latitude: 51.2, longitude: 10.4,
    aliases: ['DE', 'Germany', 'Deutschland', 'Frankfurt', 'Berlin', 'آلمان'],
  ),
  DokiCountry(
    code: 'DK', englishName: 'Denmark', persianName: 'دانمارک',
    latitude: 56.0, longitude: 9.5,
    aliases: ['DK', 'Denmark', 'دانمارک'],
  ),
  DokiCountry(
    code: 'ES', englishName: 'Spain', persianName: 'اسپانیا',
    latitude: 40.4, longitude: -3.7,
    aliases: ['ES', 'Spain', 'اسپانیا'],
  ),
  DokiCountry(
    code: 'FI', englishName: 'Finland', persianName: 'فنلاند',
    latitude: 61.9, longitude: 25.7,
    aliases: ['FI', 'Finland', 'فنلاند'],
  ),
  DokiCountry(
    code: 'FR', englishName: 'France', persianName: 'فرانسه',
    latitude: 46.2, longitude: 2.2,
    aliases: ['FR', 'France', 'فرانسه'],
  ),
  DokiCountry(
    code: 'GB', englishName: 'United Kingdom', persianName: 'بریتانیا',
    latitude: 54.7, longitude: -3.4,
    aliases: ['GB', 'UK', 'United Kingdom', 'Britain', 'England', 'London', 'بریتانیا', 'انگلستان'],
  ),
  DokiCountry(
    code: 'GE', englishName: 'Georgia', persianName: 'گرجستان',
    latitude: 42.0, longitude: 43.5,
    aliases: ['GE', 'Georgia', 'گرجستان'],
  ),
  DokiCountry(
    code: 'HK', englishName: 'Hong Kong', persianName: 'هنگ‌کنگ',
    latitude: 22.3, longitude: 114.2,
    aliases: ['HK', 'Hong Kong', 'HongKong', 'هنگ کنگ', 'هنگ‌کنگ'],
  ),
  DokiCountry(
    code: 'ID', englishName: 'Indonesia', persianName: 'اندونزی',
    latitude: -2.0, longitude: 118.0,
    aliases: ['ID', 'Indonesia', 'اندونزی'],
  ),
  DokiCountry(
    code: 'IN', englishName: 'India', persianName: 'هند',
    latitude: 22.6, longitude: 78.9,
    aliases: ['IN', 'India', 'هند'],
  ),
  DokiCountry(
    code: 'IR', englishName: 'Iran', persianName: 'ایران',
    latitude: 32.4, longitude: 53.7,
    aliases: ['IR', 'Iran', 'Tehran', 'ایران', 'تهران'],
  ),
  DokiCountry(
    code: 'IT', englishName: 'Italy', persianName: 'ایتالیا',
    latitude: 41.9, longitude: 12.6,
    aliases: ['IT', 'Italy', 'ایتالیا'],
  ),
  DokiCountry(
    code: 'JP', englishName: 'Japan', persianName: 'ژاپن',
    latitude: 36.2, longitude: 138.3,
    aliases: ['JP', 'Japan', 'Tokyo', 'Osaka', 'ژاپن'],
  ),
  DokiCountry(
    code: 'KR', englishName: 'South Korea', persianName: 'کره جنوبی',
    latitude: 36.5, longitude: 127.9,
    aliases: ['KR', 'South Korea', 'Seoul', 'کره جنوبی'],
  ),
  DokiCountry(
    code: 'KZ', englishName: 'Kazakhstan', persianName: 'قزاقستان',
    latitude: 48.0, longitude: 67.0,
    aliases: ['KZ', 'Kazakhstan', 'قزاقستان'],
  ),
  DokiCountry(
    code: 'MX', englishName: 'Mexico', persianName: 'مکزیک',
    latitude: 23.6, longitude: -102.5,
    aliases: ['MX', 'Mexico', 'مکزیک'],
  ),
  DokiCountry(
    code: 'MY', englishName: 'Malaysia', persianName: 'مالزی',
    latitude: 4.2, longitude: 102.0,
    aliases: ['MY', 'Malaysia', 'مالزی'],
  ),
  DokiCountry(
    code: 'NL', englishName: 'Netherlands', persianName: 'هلند',
    latitude: 52.1, longitude: 5.3,
    aliases: ['NL', 'Netherlands', 'Holland', 'Amsterdam', 'هلند'],
  ),
  DokiCountry(
    code: 'NO', englishName: 'Norway', persianName: 'نروژ',
    latitude: 60.5, longitude: 8.5,
    aliases: ['NO', 'Norway', 'نروژ'],
  ),
  DokiCountry(
    code: 'PL', englishName: 'Poland', persianName: 'لهستان',
    latitude: 52.0, longitude: 19.1,
    aliases: ['PL', 'Poland', 'لهستان'],
  ),
  DokiCountry(
    code: 'RO', englishName: 'Romania', persianName: 'رومانی',
    latitude: 45.9, longitude: 24.9,
    aliases: ['RO', 'Romania', 'رومانی'],
  ),
  DokiCountry(
    code: 'RU', englishName: 'Russia', persianName: 'روسیه',
    latitude: 60.0, longitude: 100.0,
    aliases: ['RU', 'Russia', 'Moscow', 'روسیه'],
  ),
  DokiCountry(
    code: 'SE', englishName: 'Sweden', persianName: 'سوئد',
    latitude: 60.1, longitude: 18.6,
    aliases: ['SE', 'Sweden', 'سوئد'],
  ),
  DokiCountry(
    code: 'SG', englishName: 'Singapore', persianName: 'سنگاپور',
    latitude: 1.35, longitude: 103.8,
    aliases: ['SG', 'Singapore', 'سنگاپور'],
  ),
  DokiCountry(
    code: 'TH', englishName: 'Thailand', persianName: 'تایلند',
    latitude: 15.9, longitude: 100.9,
    aliases: ['TH', 'Thailand', 'تایلند'],
  ),
  DokiCountry(
    code: 'TR', englishName: 'Turkey', persianName: 'ترکیه',
    latitude: 39.0, longitude: 35.2,
    aliases: ['TR', 'Turkey', 'Türkiye', 'Istanbul', 'ترکیه'],
  ),
  DokiCountry(
    code: 'TW', englishName: 'Taiwan', persianName: 'تایوان',
    latitude: 23.7, longitude: 121.0,
    aliases: ['TW', 'Taiwan', 'تایوان'],
  ),
  DokiCountry(
    code: 'UA', englishName: 'Ukraine', persianName: 'اوکراین',
    latitude: 48.4, longitude: 31.2,
    aliases: ['UA', 'Ukraine', 'اوکراین'],
  ),
  DokiCountry(
    code: 'US', englishName: 'United States', persianName: 'آمریکا',
    latitude: 38.0, longitude: -97.0,
    aliases: ['US', 'USA', 'United States', 'America', 'New York', 'Los Angeles', 'آمریکا', 'ایالات متحده'],
  ),
  DokiCountry(
    code: 'VN', englishName: 'Vietnam', persianName: 'ویتنام',
    latitude: 16.0, longitude: 107.8,
    aliases: ['VN', 'Vietnam', 'ویتنام'],
  ),
  DokiCountry(
    code: 'ZA', englishName: 'South Africa', persianName: 'آفریقای جنوبی',
    latitude: -29.0, longitude: 24.0,
    aliases: ['ZA', 'South Africa', 'آفریقای جنوبی'],
  ),
];

DokiCountry? dokiCountryByCode(String code) {
  final normalized = code.toUpperCase();
  for (final country in dokiCountryCatalog) {
    if (country.code == normalized) return country;
  }
  return null;
}

DokiCountry? detectDokiCountry(String proxyName) {
  final flagCode = _flagCountryCode(proxyName);
  if (flagCode != null) {
    final flaggedCountry = dokiCountryByCode(flagCode);
    if (flaggedCountry != null) return flaggedCountry;
  }

  final normalized = _normalizeCountryLabel(proxyName);
  for (final country in dokiCountryCatalog) {
    for (final alias in country.aliases) {
      final candidate = _normalizeCountryLabel(alias);
      if (candidate.length > 3) {
        if (normalized.contains(candidate)) return country;
      } else {
        final pattern = RegExp(
          '(^|[^a-z0-9])${RegExp.escape(candidate)}([^a-z0-9]|\$)',
          caseSensitive: false,
        );
        if (pattern.hasMatch(normalized)) return country;
      }
    }
  }
  return null;
}

String countryFlagEmoji(String countryCode) {
  final code = countryCode.toUpperCase();
  if (code.length != 2 ||
      code.codeUnits.any((unit) => unit < 65 || unit > 90)) {
    return '🌐';
  }
  return String.fromCharCodes([
    for (final unit in code.codeUnits) 0x1F1E6 + unit - 65,
  ]);
}

String? _flagCountryCode(String value) {
  final runes = value.runes.toList(growable: false);
  for (var index = 0; index + 1 < runes.length; index++) {
    final first = runes[index];
    final second = runes[index + 1];
    if (first < 0x1F1E6 || first > 0x1F1FF ||
        second < 0x1F1E6 || second > 0x1F1FF) {
      continue;
    }
    return String.fromCharCodes([
      65 + first - 0x1F1E6,
      65 + second - 0x1F1E6,
    ]);
  }
  return null;
}

String _normalizeCountryLabel(String value) => value
    .toLowerCase()
    .replaceAll('_', ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();
