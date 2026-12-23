/// Pure form validators. Each returns null when the value is acceptable.
abstract final class Validators {
  static final RegExp _username = RegExp(r'^[A-Za-z0-9_]{3,30}$');

  static String? name(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Enter your name';
    if (v.length < 2) return 'Use at least 2 characters';
    if (v.length > 40) return 'Use 40 characters or fewer';
    return null;
  }

  static String? phone(String? value, {int minLength = 6, int maxLength = 14}) {
    final digits = (value ?? '').replaceAll(RegExp('[^0-9]'), '');
    if (digits.isEmpty) return 'Enter your mobile number';
    if (digits.length < minLength || digits.length > maxLength) {
      return minLength == maxLength
          ? 'Enter a $minLength-digit mobile number'
          : 'Enter $minLength to $maxLength digits';
    }
    return null;
  }

  static String? username(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Choose a username';
    if (v.length < 3) return 'Use at least 3 characters';
    if (v.length > 30) return 'Use 30 characters or fewer';
    if (!_username.hasMatch(v)) {
      return 'Use only letters, numbers and underscores';
    }
    return null;
  }

  static String? requiredAbout(String? value) =>
      (value ?? '').trim().isEmpty ? 'Write a few words' : about(value);

  static String? about(String? value) =>
      (value ?? '').length > 120 ? 'Use 120 characters or fewer' : null;
}
