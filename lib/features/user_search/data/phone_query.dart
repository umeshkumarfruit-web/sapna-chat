import '../../authentication/data/countries.dart';

final RegExp _phoneCharacters = RegExp(r'^\+?[0-9 ().-]+$');

/// Reads [query] as a whole mobile number in international form, or returns
/// null. A number without a country code is taken to be from the same country
/// as [ownPhone].
String? phoneFromQuery(String query, {required String ownPhone}) {
  final text = query.trim();
  if (!_phoneCharacters.hasMatch(text)) return null;
  final digits = text.replaceAll(RegExp('[^0-9]'), '');
  if (digits.length < 7 || digits.length > 15) return null;
  if (text.startsWith('+')) return '+$digits';
  if (digits.startsWith('00')) return '+${digits.substring(2)}';

  final country = [
    for (final c in countries)
      if (ownPhone.startsWith('+${c.dialCode}')) c,
  ].firstOrNull;
  if (country == null) return null;
  bool fits(int length) => length >= country.min && length <= country.max;
  if (fits(country.national(digits).length)) {
    return country.international(digits);
  }
  return digits.startsWith(country.dialCode) &&
          fits(digits.length - country.dialCode.length)
      ? '+$digits'
      : null;
}
