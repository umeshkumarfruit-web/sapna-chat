/// Pure form validators. Each returns null when the value is acceptable.
abstract final class Validators {
  static final RegExp _email = RegExp(r'^[\w.+-]+@[\w-]+(\.[\w-]+)+$');
  static final RegExp _username = RegExp(r'^[a-z][a-z0-9._]{2,19}$');

  static String? name(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Enter your name';
    if (v.length < 2) return 'Use at least 2 characters';
    if (v.length > 40) return 'Use 40 characters or fewer';
    return null;
  }

  static String? email(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Enter your email address';
    if (!_email.hasMatch(v)) return 'Enter an email like name@example.com';
    return null;
  }

  static String? password(String? value) {
    final v = value ?? '';
    if (v.isEmpty) return 'Enter a password';
    if (v.length < 8) return 'Use at least 8 characters';
    if (!v.contains(RegExp('[A-Za-z]')) || !v.contains(RegExp('[0-9]'))) {
      return 'Use both letters and numbers';
    }
    return null;
  }

  static String? confirmPassword(String? value, String password) {
    if (value == null || value.isEmpty) return 'Enter the password again';
    if (value != password) return 'The two passwords do not match';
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

  static String? username(String? value, {Set<String> taken = const {}}) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Choose a username';
    if (v.length < 3) return 'Use at least 3 characters';
    if (!_username.hasMatch(v)) {
      return 'Start with a letter. Use a-z, 0-9, dots and underscores';
    }
    if (taken.contains(v)) return '@$v is used in the sample data';
    return null;
  }

  static String? about(String? value) =>
      (value ?? '').length > 120 ? 'Use 120 characters or fewer' : null;
}
