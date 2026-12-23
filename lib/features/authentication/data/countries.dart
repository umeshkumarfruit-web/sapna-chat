class Country {
  const Country(this.name, this.iso, this.dialCode, this.min, [int? max])
    : max = max ?? min;

  final String name;
  final String iso;
  final String dialCode;

  /// Accepted number of digits after the country code.
  final int min;
  final int max;

  /// Regional-indicator letters, which platforms draw as a flag.
  String get flag =>
      String.fromCharCodes(iso.codeUnits.map((c) => c - 0x41 + 0x1F1E6));

  /// Digits without the leading zero that people dial at home.
  String national(String input) {
    final digits = input.replaceAll(RegExp('[^0-9]'), '');
    // Italian numbers keep their zero.
    return iso == 'IT' ? digits : digits.replaceFirst(RegExp('^0+'), '');
  }

  /// The number in the international form that Supabase needs.
  String international(String input) => '+$dialCode${national(input)}';

  bool matches(String query) {
    final q = query.trim().toLowerCase();
    return name.toLowerCase().contains(q) ||
        dialCode.contains(q.replaceFirst('+', '')) ||
        iso.toLowerCase() == q;
  }
}

const List<Country> countries = [
  Country('India', 'IN', '91', 10),
  Country('Australia', 'AU', '61', 9),
  Country('Bangladesh', 'BD', '880', 10),
  Country('Bhutan', 'BT', '975', 8),
  Country('Brazil', 'BR', '55', 10, 11),
  Country('Canada', 'CA', '1', 10),
  Country('China', 'CN', '86', 11),
  Country('France', 'FR', '33', 9),
  Country('Germany', 'DE', '49', 10, 11),
  Country('Indonesia', 'ID', '62', 9, 12),
  Country('Ireland', 'IE', '353', 9),
  Country('Italy', 'IT', '39', 9, 10),
  Country('Japan', 'JP', '81', 10),
  Country('Kenya', 'KE', '254', 9),
  Country('Kuwait', 'KW', '965', 8),
  Country('Malaysia', 'MY', '60', 9, 10),
  Country('Maldives', 'MV', '960', 7),
  Country('Mauritius', 'MU', '230', 8),
  Country('Mexico', 'MX', '52', 10),
  Country('Nepal', 'NP', '977', 10),
  Country('Netherlands', 'NL', '31', 9),
  Country('New Zealand', 'NZ', '64', 8, 10),
  Country('Nigeria', 'NG', '234', 10),
  Country('Oman', 'OM', '968', 8),
  Country('Pakistan', 'PK', '92', 10),
  Country('Philippines', 'PH', '63', 10),
  Country('Qatar', 'QA', '974', 8),
  Country('Saudi Arabia', 'SA', '966', 9),
  Country('Singapore', 'SG', '65', 8),
  Country('South Africa', 'ZA', '27', 9),
  Country('South Korea', 'KR', '82', 9, 10),
  Country('Spain', 'ES', '34', 9),
  Country('Sri Lanka', 'LK', '94', 9),
  Country('Thailand', 'TH', '66', 9),
  Country('Turkey', 'TR', '90', 10),
  Country('United Arab Emirates', 'AE', '971', 9),
  Country('United Kingdom', 'GB', '44', 10),
  Country('United States', 'US', '1', 10),
];
