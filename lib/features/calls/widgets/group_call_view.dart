import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../models/user_model.dart';
import '../../../shared/widgets/app_avatar.dart';
import '../../profile/providers/profile_provider.dart';
import '../controllers/call_controller.dart';
import 'call_backdrop.dart';
import 'call_controls.dart';
import 'call_status.dart';

/// Three or four people, each in a tile of the same size.
class GroupCallView extends ConsumerWidget {
  const GroupCallView({required this.call, super.key});

  final ActiveCall call;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final calls = ref.read(callProvider.notifier);
    final me = ref.watch(profileProvider).value;
    // Whoever shares their screen gets most of the room.
    final sharer = call.people
        .where((p) => p.isSharing && p.phase == CallPhase.connected)
        .firstOrNull
        ?.user
        .id;
    final tiles = [
      for (final person in call.people)
        _Tile(
          key: ValueKey(person.user.id),
          user: person.user,
          name: person.name,
          status: switch (person.phase) {
            CallPhase.calling => 'Calling…',
            CallPhase.connecting => 'Connecting…',
            CallPhase.reconnecting => 'Reconnecting…',
            _ => null,
          },
          isMicOn: person.isMicOn,
          picture: person.phase == CallPhase.connected && person.isCameraOn
              ? calls.viewOf(person.user)
              : null,
        ),
      _Tile(
        key: const ValueKey('me'),
        user: me,
        name: 'You',
        isMicOn: call.isMicOn,
        picture: call.isCameraOn
            ? calls.ownView(mirror: call.isFrontCamera)
            : null,
      ),
    ];
    return CallBackdrop(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: CallStatusText(
              call: call,
              style: context.text.titleMedium?.copyWith(color: Colors.white),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Column(
                spacing: 8,
                children: [
                  for (final (i, row) in _rows(tiles, sharer).indexed)
                    Expanded(
                      flex: sharer != null && i == 0 ? 3 : 1,
                      child: Row(
                        spacing: 8,
                        children: [
                          for (final tile in row) Expanded(child: tile),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 34),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: callControls(ref, call),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

List<List<_Tile>> _rows(List<_Tile> tiles, String? sharer) {
  bool isSharer(_Tile tile) => sharer != null && tile.user?.id == sharer;
  if (sharer != null) {
    return [
      tiles.where(isSharer).toList(),
      tiles.where((tile) => !isSharer(tile)).toList(),
    ];
  }
  return [
    for (var i = 0; i < tiles.length; i += 2) tiles.skip(i).take(2).toList(),
  ];
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.user,
    required this.name,
    required this.isMicOn,
    this.status,
    this.picture,
    super.key,
  });

  final UserModel? user;
  final String name;
  final bool isMicOn;
  final String? status;
  final Widget? picture;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(20),
    child: ColoredBox(
      color: const Color(0x66000000),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (picture != null)
            picture!
          else if (user != null)
            LayoutBuilder(
              builder: (_, box) => Center(
                child: AppAvatar.user(
                  user!,
                  size: (box.biggest.shortestSide * 0.5).clamp(32, 120),
                  showStatus: false,
                ),
              ),
            ),
          Positioned(
            left: 8,
            right: 8,
            bottom: 8,
            child: Align(
              alignment: Alignment.bottomLeft,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 6,
                    children: [
                      if (!isMicOn)
                        const Icon(
                          Icons.mic_off_rounded,
                          size: 16,
                          color: Colors.white,
                          semanticLabel: 'Microphone off',
                        ),
                      Flexible(
                        child: Text(
                          [name, ?status].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.labelMedium?.copyWith(
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
