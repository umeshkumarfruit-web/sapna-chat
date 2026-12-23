import 'package:flutter/foundation.dart';

@immutable
class UserModel {
  const UserModel({
    required this.id,
    required this.name,
    required this.username,
    required this.phone,
    required this.avatar,
    this.about = '',
    this.isOnline = false,
    this.lastSeen,
    this.avatarBytes,
  });

  final String id;
  final String name;
  final String username;
  final String phone;

  /// A bundled asset path or an https URL.
  final String avatar;
  final String about;
  final bool isOnline;
  final DateTime? lastSeen;

  /// A photo picked on this device that has not been uploaded anywhere.
  final Uint8List? avatarBytes;

  String get firstName => name.split(' ').first;

  bool matches(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    final digits = q.replaceAll(RegExp('[^0-9]'), '');
    return name.toLowerCase().contains(q) ||
        username.contains(q.replaceFirst('@', '')) ||
        (digits.length >= 2 &&
            phone.replaceAll(RegExp('[^0-9]'), '').contains(digits));
  }

  UserModel copyWith({
    String? name,
    String? username,
    String? phone,
    String? about,
    Uint8List? avatarBytes,
  }) => UserModel(
    id: id,
    name: name ?? this.name,
    username: username ?? this.username,
    phone: phone ?? this.phone,
    avatar: avatar,
    about: about ?? this.about,
    isOnline: isOnline,
    lastSeen: lastSeen,
    avatarBytes: avatarBytes ?? this.avatarBytes,
  );
}
