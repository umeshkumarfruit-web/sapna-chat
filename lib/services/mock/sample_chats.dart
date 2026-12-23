import '../../core/constants/app_assets.dart';
import '../../models/chat_model.dart';
import '../../models/message_model.dart';
import '../repositories/repositories.dart';
import 'sample_users.dart';

/// Sample conversations, timed relative to now.
abstract final class SampleChats {
  static ChatSnapshot build() {
    final now = DateTime.now();
    const me = SampleUsers.meId;
    const read = MessageStatus.read;
    DateTime ago(int minutes) => now.subtract(Duration(minutes: minutes));
    var n = 0;
    MessageModel text(
      String from,
      int minutes,
      String body, {
      MessageStatus status = read,
      String? id,
      String? replyTo,
      Map<String, String> reactions = const {},
      bool edited = false,
      bool forwarded = false,
    }) => MessageModel(
      id: id ?? 's${n++}',
      senderId: from,
      sentAt: ago(minutes),
      text: body,
      status: status,
      replyToId: replyTo,
      reactions: reactions,
      isEdited: edited,
      isForwarded: forwarded,
    );
    MessageModel photo(
      String from,
      int minutes,
      String scene,
      String caption,
    ) => MessageModel(
      id: 's${n++}',
      senderId: from,
      sentAt: ago(minutes),
      type: MessageType.image,
      text: caption,
      imageAsset: AppAssets.scene(scene),
      status: read,
    );
    MessageModel voice(String from, int minutes, int seconds) => MessageModel(
      id: 's${n++}',
      senderId: from,
      sentAt: ago(minutes),
      type: MessageType.voice,
      voiceLength: Duration(seconds: seconds),
      status: read,
    );
    MessageModel file(String from, int minutes, String name, String info) =>
        MessageModel(
          id: 's${n++}',
          senderId: from,
          sentAt: ago(minutes),
          type: MessageType.document,
          fileName: name,
          fileInfo: info,
          status: read,
        );
    ChatModel direct(
      String id,
      String title, {
      bool pinned = false,
      bool muted = false,
      bool archived = false,
      int unread = 0,
    }) => ChatModel(
      id: id,
      title: title,
      avatar: AppAssets.avatar(id),
      memberIds: [id],
      isPinned: pinned,
      isMuted: muted,
      isArchived: archived,
      unreadCount: unread,
    );
    ChatModel group(
      String id,
      String title,
      List<String> members, {
      bool pinned = false,
      bool muted = false,
      int unread = 0,
    }) => ChatModel(
      id: id,
      title: title,
      avatar: AppAssets.avatar('group_$id'),
      memberIds: members,
      isGroup: true,
      isPinned: pinned,
      isMuted: muted,
      unreadCount: unread,
    );

    return ChatSnapshot(
      chats: [
        direct('ananya', 'Ananya Iyer', pinned: true, unread: 2),
        group('family', 'Sharma Parivaar', [
          'meera',
          'vikram',
          'tara',
        ], pinned: true),
        direct('kabir', 'Kabir Malhotra', unread: 1),
        group('trek', 'Triund Trek 2026', ['zoya', 'dev', 'ishita'], unread: 5),
        direct('meera', 'Meera Nair'),
        direct('arjun', 'Arjun Reddy'),
        direct('zoya', 'Zoya Khan'),
        group('college', 'Hostel Block C', [
          'kabir',
          'nikhil',
          'farhan',
        ], muted: true),
        direct('ishita', 'Ishita Sen'),
        direct('sara', "Sara D'Souza"),
        direct('dev', 'Dev Patel', archived: true),
      ],
      messages: {
        'ananya': [
          text(me, 1510, 'Are we still on for the kite festival this weekend?'),
          text(
            'ananya',
            1502,
            'Obviously! I already bought the manjha.',
            reactions: {me: '😂'},
          ),
          photo('ananya', 1498, 'kites', 'Last year from our terrace'),
          text(
            me,
            1490,
            'That sunset is unreal. Sending this to my mother.',
            reactions: {'ananya': '❤️'},
          ),
          text('ananya', 96, 'Quick question about Saturday', id: 'an_q'),
          text(
            'ananya',
            95,
            'Can you bring the big speaker? Mine stopped working after the monsoon.',
            id: 'an_speaker',
          ),
          text(me, 88, 'Yes, charging it tonight.', replyTo: 'an_speaker'),
          voice('ananya', 61, 23),
          file(me, 42, 'Terrace guest list.pdf', 'PDF · 184 KB'),
          text(
            me,
            41,
            'Added everyone who said yes. Tell me if I missed someone.',
            edited: true,
          ),
          text('ananya', 6, 'Perfect, you only missed Zoya.'),
          text('ananya', 5, 'Come by 4, we fly till dark 🪁'),
        ],
        'family': [
          text('meera', 300, 'Who is making dinner on Sunday?'),
          text('vikram', 288, 'I can do rajma. Someone else handles dessert.'),
          text(
            me,
            280,
            'Gulab jamun is on me.',
            reactions: {'meera': '😍', 'tara': '👏', 'vikram': '❤️'},
          ),
          photo('tara', 34, 'diyas', 'Putting the diyas out early this year'),
          text(me, 28, 'They look beautiful'),
        ],
        'kabir': [
          text(me, 200, 'What time is the match?'),
          text('kabir', 180, 'Toss at 6:30. Ground opens at 5.'),
          text(me, 176, 'I will pick you up at 5:15.'),
          text('kabir', 18, 'Bring the extra pads, Nikhil forgot his again'),
        ],
        'trek': [
          text('zoya', 1600, 'Permits are done for all of us.'),
          photo('dev', 1580, 'mountains', 'This is where we camp on night one'),
          text('ishita', 1560, 'Packing list, please?'),
          file('zoya', 52, 'Trek packing list.xlsx', 'Spreadsheet · 46 KB'),
          text('dev', 50, 'Two pairs of socks. Trust me.'),
          text('ishita', 49, 'Three pairs. Trust me more.'),
          text('zoya', 40, 'Bus leaves at 9:40 PM sharp on Friday.'),
          text('dev', 39, 'So we leave at 10:15, got it'),
        ],
        'meera': [
          text('meera', 420, 'The recital moved to the 14th.'),
          text(me, 415, 'Blocking the evening. Front row?'),
          text('meera', 410, 'Front row, and no phones 🙂'),
          text(me, 402, 'Deal.', status: MessageStatus.delivered),
        ],
        'arjun': [
          text(
            'arjun',
            900,
            'Pushed the new build. Can you try the login screen?',
          ),
          text(
            me,
            870,
            'Looks clean. The keyboard covers the button on my old phone though.',
          ),
          text(
            'arjun',
            860,
            'Good catch, fixing it now.',
            reactions: {me: '👍'},
          ),
        ],
        'zoya': [
          voice('zoya', 1700, 48),
          text(me, 1690, 'Listening on the metro, give me ten minutes.'),
          text('zoya', 1650, 'No rush. The second half is the important part.'),
        ],
        'college': [
          text('farhan', 2900, 'Reunion poll closes tonight', forwarded: true),
          text('nikhil', 2890, 'Voting for anywhere with parking'),
          text(me, 2880, 'Voting for anywhere with chai'),
        ],
        'ishita': [
          photo('ishita', 4400, 'chai', 'Found the place. You were right.'),
          text(me, 4390, 'I am always right about chai.'),
        ],
        'sara': [
          text(me, 7300, 'How is Goa?'),
          photo('sara', 7200, 'beach', 'See for yourself'),
        ],
        'dev': [
          text('dev', 14000, 'Sending the train tickets tomorrow.'),
          text(me, 13990, 'Thank you!'),
        ],
      },
    );
  }
}
