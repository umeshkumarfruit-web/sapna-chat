import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../core/extensions/context_extensions.dart';
import '../../models/user_model.dart';
import 'app_image.dart';

class AppAvatar extends StatelessWidget {
  const AppAvatar({
    required this.image,
    this.bytes,
    this.size = 52,
    this.isOnline = false,
    super.key,
  });

  AppAvatar.user(
    UserModel user, {
    double size = 52,
    bool showStatus = true,
    Key? key,
  }) : this(
         image: user.avatar,
         bytes: user.avatarBytes,
         size: size,
         isOnline: showStatus && user.isOnline,
         key: key,
       );

  final String image;
  final Uint8List? bytes;
  final double size;
  final bool isOnline;

  @override
  Widget build(BuildContext context) {
    final dot = (size * 0.27).clamp(10.0, 24.0);
    // Centres the dot on the circle's edge at 45 degrees.
    final inset = size * 0.146 - dot / 2;
    return SizedBox.square(
      dimension: size,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipOval(
            child: image.isEmpty && bytes == null
                ? _NoPicture(size: size)
                : AppImage(source: image, bytes: bytes),
          ),
          if (isOnline)
            Positioned(
              right: inset,
              bottom: inset,
              child: Semantics(
                label: 'Online',
                child: Container(
                  width: dot,
                  height: dot,
                  decoration: BoxDecoration(
                    color: context.palette.success,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: context.theme.scaffoldBackgroundColor,
                      width: 2.4,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _NoPicture extends StatelessWidget {
  const _NoPicture({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: context.palette.tint,
    child: Icon(
      Icons.person_rounded,
      size: size * 0.6,
      color: context.colors.secondary,
    ),
  );
}
