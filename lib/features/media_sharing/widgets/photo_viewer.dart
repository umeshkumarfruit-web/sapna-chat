import 'package:material_ui/material_ui.dart';

import '../../../models/message_model.dart';
import 'chat_photo.dart';
import 'video_view.dart';

/// Opens a photo with pinch zoom, or a video with its controls, full screen.
Future<void> showMediaViewer(BuildContext context, MessageModel message) =>
    Navigator.of(context, rootNavigator: true).push(
      PageRouteBuilder<void>(
        opaque: false,
        barrierColor: Colors.black,
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
        pageBuilder: (context, _, _) => Scaffold(
          backgroundColor: Colors.transparent,
          extendBodyBehindAppBar: true,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            foregroundColor: Colors.white,
            iconTheme: const IconThemeData(color: Colors.white),
          ),
          body: message.type == MessageType.video
              ? VideoView(media: message.media!)
              : InteractiveViewer(
                  maxScale: 4,
                  child: Center(
                    child: Hero(
                      tag: 'photo-${message.id}',
                      child: ChatPhoto(
                        media: message.media!,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
