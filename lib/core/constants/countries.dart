/// Mirrors `src/lib/countries.ts` and `country_phone_rules` migration exactly.
class CountryPhoneRule {
  const CountryPhoneRule({
    required this.name,
    required this.code,
    required this.dial,
    required this.flag,
    required this.min,
    required this.max,
    this.leadingPattern,
  });

  final String name;
  final String code;
  final String dial;
  final String flag;
  final int min;
  final int max;
  final RegExp? leadingPattern;
}

final List<CountryPhoneRule> kCountries = [
  CountryPhoneRule(
    name: 'India',
    code: 'IN',
    dial: '+91',
    flag: '🇮🇳',
    min: 10,
    max: 10,
    leadingPattern: RegExp(r'^[6-9]'),
  ),
  CountryPhoneRule(
    name: 'United States',
    code: 'US',
    dial: '+1',
    flag: '🇺🇸',
    min: 10,
    max: 10,
    leadingPattern: RegExp(r'^[2-9]'),
  ),
  const CountryPhoneRule(
    name: 'United Kingdom',
    code: 'GB',
    dial: '+44',
    flag: '🇬🇧',
    min: 10,
    max: 10,
  ),
  CountryPhoneRule(
    name: 'United Arab Emirates',
    code: 'AE',
    dial: '+971',
    flag: '🇦🇪',
    min: 9,
    max: 9,
    leadingPattern: RegExp(r'^[2-9]'),
  ),
  const CountryPhoneRule(
    name: 'Australia',
    code: 'AU',
    dial: '+61',
    flag: '🇦🇺',
    min: 9,
    max: 9,
  ),
  CountryPhoneRule(
    name: 'Bangladesh',
    code: 'BD',
    dial: '+880',
    flag: '🇧🇩',
    min: 10,
    max: 10,
    leadingPattern: RegExp(r'^1'),
  ),
  const CountryPhoneRule(
    name: 'Brazil',
    code: 'BR',
    dial: '+55',
    flag: '🇧🇷',
    min: 10,
    max: 11,
  ),
  CountryPhoneRule(
    name: 'Canada',
    code: 'CA',
    dial: '+1',
    flag: '🇨🇦',
    min: 10,
    max: 10,
    leadingPattern: RegExp(r'^[2-9]'),
  ),
  CountryPhoneRule(
    name: 'China',
    code: 'CN',
    dial: '+86',
    flag: '🇨🇳',
    min: 11,
    max: 11,
    leadingPattern: RegExp(r'^1'),
  ),
  CountryPhoneRule(
    name: 'Egypt',
    code: 'EG',
    dial: '+20',
    flag: '🇪🇬',
    min: 10,
    max: 10,
    leadingPattern: RegExp(r'^1'),
  ),
  const CountryPhoneRule(
    name: 'France',
    code: 'FR',
    dial: '+33',
    flag: '🇫🇷',
    min: 9,
    max: 9,
  ),
  const CountryPhoneRule(
    name: 'Germany',
    code: 'DE',
    dial: '+49',
    flag: '🇩🇪',
    min: 10,
    max: 11,
  ),
  const CountryPhoneRule(
    name: 'Hong Kong',
    code: 'HK',
    dial: '+852',
    flag: '🇭🇰',
    min: 8,
    max: 8,
  ),
  CountryPhoneRule(
    name: 'Indonesia',
    code: 'ID',
    dial: '+62',
    flag: '🇮🇩',
    min: 9,
    max: 12,
    leadingPattern: RegExp(r'^8'),
  ),
  const CountryPhoneRule(
    name: 'Ireland',
    code: 'IE',
    dial: '+353',
    flag: '🇮🇪',
    min: 9,
    max: 9,
  ),
  const CountryPhoneRule(
    name: 'Italy',
    code: 'IT',
    dial: '+39',
    flag: '🇮🇹',
    min: 9,
    max: 10,
  ),
  const CountryPhoneRule(
    name: 'Japan',
    code: 'JP',
    dial: '+81',
    flag: '🇯🇵',
    min: 10,
    max: 10,
  ),
  CountryPhoneRule(
    name: 'Kenya',
    code: 'KE',
    dial: '+254',
    flag: '🇰🇪',
    min: 9,
    max: 9,
    leadingPattern: RegExp(r'^[17]'),
  ),
  CountryPhoneRule(
    name: 'Malaysia',
    code: 'MY',
    dial: '+60',
    flag: '🇲🇾',
    min: 9,
    max: 10,
    leadingPattern: RegExp(r'^1'),
  ),
  const CountryPhoneRule(
    name: 'Mexico',
    code: 'MX',
    dial: '+52',
    flag: '🇲🇽',
    min: 10,
    max: 10,
  ),
  CountryPhoneRule(
    name: 'Nepal',
    code: 'NP',
    dial: '+977',
    flag: '🇳🇵',
    min: 10,
    max: 10,
    leadingPattern: RegExp(r'^9'),
  ),
  const CountryPhoneRule(
    name: 'Netherlands',
    code: 'NL',
    dial: '+31',
    flag: '🇳🇱',
    min: 9,
    max: 9,
  ),
  const CountryPhoneRule(
    name: 'New Zealand',
    code: 'NZ',
    dial: '+64',
    flag: '🇳🇿',
    min: 8,
    max: 10,
  ),
  CountryPhoneRule(
    name: 'Nigeria',
    code: 'NG',
    dial: '+234',
    flag: '🇳🇬',
    min: 10,
    max: 10,
    leadingPattern: RegExp(r'^[789]'),
  ),
  CountryPhoneRule(
    name: 'Pakistan',
    code: 'PK',
    dial: '+92',
    flag: '🇵🇰',
    min: 10,
    max: 10,
    leadingPattern: RegExp(r'^3'),
  ),
  CountryPhoneRule(
    name: 'Philippines',
    code: 'PH',
    dial: '+63',
    flag: '🇵🇭',
    min: 10,
    max: 10,
    leadingPattern: RegExp(r'^9'),
  ),
  const CountryPhoneRule(
    name: 'Poland',
    code: 'PL',
    dial: '+48',
    flag: '🇵🇱',
    min: 9,
    max: 9,
  ),
  CountryPhoneRule(
    name: 'Qatar',
    code: 'QA',
    dial: '+974',
    flag: '🇶🇦',
    min: 8,
    max: 8,
    leadingPattern: RegExp(r'^[3567]'),
  ),
  CountryPhoneRule(
    name: 'Russia',
    code: 'RU',
    dial: '+7',
    flag: '🇷🇺',
    min: 10,
    max: 10,
    leadingPattern: RegExp(r'^9'),
  ),
  CountryPhoneRule(
    name: 'Saudi Arabia',
    code: 'SA',
    dial: '+966',
    flag: '🇸🇦',
    min: 9,
    max: 9,
    leadingPattern: RegExp(r'^5'),
  ),
  CountryPhoneRule(
    name: 'Singapore',
    code: 'SG',
    dial: '+65',
    flag: '🇸🇬',
    min: 8,
    max: 8,
    leadingPattern: RegExp(r'^[689]'),
  ),
  CountryPhoneRule(
    name: 'South Africa',
    code: 'ZA',
    dial: '+27',
    flag: '🇿🇦',
    min: 9,
    max: 9,
    leadingPattern: RegExp(r'^[6-8]'),
  ),
  CountryPhoneRule(
    name: 'South Korea',
    code: 'KR',
    dial: '+82',
    flag: '🇰🇷',
    min: 9,
    max: 10,
    leadingPattern: RegExp(r'^1'),
  ),
  CountryPhoneRule(
    name: 'Spain',
    code: 'ES',
    dial: '+34',
    flag: '🇪🇸',
    min: 9,
    max: 9,
    leadingPattern: RegExp(r'^[67]'),
  ),
  CountryPhoneRule(
    name: 'Sri Lanka',
    code: 'LK',
    dial: '+94',
    flag: '🇱🇰',
    min: 9,
    max: 9,
    leadingPattern: RegExp(r'^7'),
  ),
  const CountryPhoneRule(
    name: 'Sweden',
    code: 'SE',
    dial: '+46',
    flag: '🇸🇪',
    min: 9,
    max: 9,
  ),
  CountryPhoneRule(
    name: 'Switzerland',
    code: 'CH',
    dial: '+41',
    flag: '🇨🇭',
    min: 9,
    max: 9,
    leadingPattern: RegExp(r'^7'),
  ),
  CountryPhoneRule(
    name: 'Thailand',
    code: 'TH',
    dial: '+66',
    flag: '🇹🇭',
    min: 9,
    max: 9,
    leadingPattern: RegExp(r'^[689]'),
  ),
  CountryPhoneRule(
    name: 'Turkey',
    code: 'TR',
    dial: '+90',
    flag: '🇹🇷',
    min: 10,
    max: 10,
    leadingPattern: RegExp(r'^5'),
  ),
  const CountryPhoneRule(
    name: 'Ukraine',
    code: 'UA',
    dial: '+380',
    flag: '🇺🇦',
    min: 9,
    max: 9,
  ),
  CountryPhoneRule(
    name: 'Vietnam',
    code: 'VN',
    dial: '+84',
    flag: '🇻🇳',
    min: 9,
    max: 10,
    leadingPattern: RegExp(r'^[35789]'),
  ),
];

CountryPhoneRule? findCountryByCode(String code) {
  for (final c in kCountries) {
    if (c.code.toUpperCase() == code.toUpperCase()) return c;
  }
  return null;
}

String? validateMobileForCountry(String countryCode, String mobile) {
  final c = findCountryByCode(countryCode);
  if (c == null) return 'Select your country';
  final digits = mobile.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return 'Enter your mobile number';
  if (digits.length < c.min || digits.length > c.max) {
    return c.min == c.max
        ? 'Mobile number for ${c.name} must be ${c.min} digits after ${c.dial}'
        : 'Mobile number for ${c.name} must be ${c.min}-${c.max} digits after ${c.dial}';
  }
  if (c.leadingPattern != null && !c.leadingPattern!.hasMatch(digits)) {
    return 'Enter a valid ${c.name} mobile number';
  }
  return null;
}
