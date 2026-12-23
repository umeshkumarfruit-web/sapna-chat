import 'package:material_ui/material_ui.dart';

import '../../../../core/extensions/context_extensions.dart';

/// A small built-in emoji set, so no extra package is needed.
class EmojiPanel extends StatelessWidget {
  const EmojiPanel({required this.onSelected, super.key});

  final ValueChanged<String> onSelected;

  static const List<(IconData, String)> _groups = [
    (
      Icons.emoji_emotions_outlined,
      '😀 😃 😄 😁 😆 😅 😂 🙂 😉 😊 😇 🥰 😍 😘 😋 😜 🤗 🤔 😐 🙄 😏 😴 😌 😔 '
          '😢 😭 😤 😠 😱 😳 🥳 😎 🤓 😬 🤯 🥺',
    ),
    (
      Icons.waving_hand_outlined,
      '👋 🤚 ✋ 👌 🤞 🤟 🤘 🤙 👈 👉 👆 👇 👍 👎 ✊ 👊 👏 🙌 🤝 🙏 💪 ✍️',
    ),
    (
      Icons.favorite_border_rounded,
      '❤️ 🧡 💛 💚 🤍 🤎 💔 💕 💖 ✨ ⭐ 🌟 💫 🔥 💯 🎉 🎊 🎁 🎂 🪔 🪁 🏏',
    ),
    (
      Icons.local_cafe_outlined,
      '☕ 🍵 🍛 🍕 🍔 🍟 🌮 🥟 🍜 🍚 🍦 🍰 🍫 🥭 🍎 🍌 🍇 🍉 🥥 🌶️ 🌽 🥗',
    ),
  ];

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 264,
    child: DefaultTabController(
      length: _groups.length,
      child: Column(
        children: [
          TabBar(
            tabs: [
              for (final (icon, _) in _groups)
                Tab(icon: Icon(icon), height: 42),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                for (final (_, group) in _groups)
                  GridView.extent(
                    maxCrossAxisExtent: 48,
                    padding: const EdgeInsets.all(8),
                    children: [
                      for (final emoji in group.split(' '))
                        InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => onSelected(emoji),
                          child: Center(
                            child: Text(
                              emoji,
                              style: context.text.titleLarge?.copyWith(
                                fontSize: 25,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
