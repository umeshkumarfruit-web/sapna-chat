import '../../core/constants/app_assets.dart';
import '../../models/contact_model.dart';
import '../../models/user_model.dart';

/// Invented people for frontend previews. The numbers use a prefix that is not
/// assigned to Indian mobiles, so they cannot reach a real person.
abstract final class SampleUsers {
  static const String meId = 'me';

  static final UserModel me = UserModel(
    id: meId,
    name: 'Aarav Sharma',
    username: 'aarav',
    phone: '+91 55501 00100',
    avatar: AppAssets.avatar('me'),
    about: 'Chai first, replies later.',
    isOnline: true,
  );

  static List<UserModel> others() {
    final now = DateTime.now();
    UserModel user(
      String id,
      String name,
      String username,
      int n,
      String about, {
      int? minutesAway,
    }) => UserModel(
      id: id,
      name: name,
      username: username,
      phone: '+91 55501 ${n.toString().padLeft(5, '0')}',
      avatar: AppAssets.avatar(id),
      about: about,
      isOnline: minutesAway == null,
      lastSeen: minutesAway == null
          ? null
          : now.subtract(Duration(minutes: minutesAway)),
    );

    return [
      user(
        'ananya',
        'Ananya Iyer',
        'ananya.iyer',
        112,
        'Sketching the city, one tiffin at a time.',
      ),
      user(
        'kabir',
        'Kabir Malhotra',
        'kabir_m',
        127,
        'Available for cricket. Always.',
      ),
      user(
        'meera',
        'Meera Nair',
        'meera.nair',
        133,
        'Classical by day, indie by night.',
      ),
      user(
        'arjun',
        'Arjun Reddy',
        'arjunreddy',
        148,
        'Building small useful things.',
        minutesAway: 24,
      ),
      user('zoya', 'Zoya Khan', 'zoya.k', 151, 'Filmmaker. Currently editing.'),
      user(
        'dev',
        'Dev Patel',
        'devpatel',
        164,
        'On a train somewhere.',
        minutesAway: 190,
      ),
      user(
        'ishita',
        'Ishita Sen',
        'ishitasen',
        179,
        'Books, bikes and biryani.',
      ),
      user(
        'nikhil',
        'Nikhil Rao',
        'nikhil.rao',
        182,
        'Weekend baker.',
        minutesAway: 1500,
      ),
      user(
        'sara',
        "Sara D'Souza",
        'sara_ds',
        195,
        'Sea over mountains.',
        minutesAway: 55,
      ),
      user(
        'vikram',
        'Vikram Singh',
        'vikram.s',
        203,
        'Slow mornings.',
        minutesAway: 3100,
      ),
      user(
        'tara',
        'Tara Joshi',
        'tara.joshi',
        217,
        'Teaching maths, learning patience.',
      ),
      user(
        'farhan',
        'Farhan Ali',
        'farhan_ali',
        226,
        'Guitar and good coffee.',
        minutesAway: 410,
      ),
    ];
  }

  static List<ContactModel> contacts() => [
    for (final user in others())
      ContactModel(
        user: user,
        status: switch (user.id) {
          'tara' || 'vikram' => ContactStatus.requestReceived,
          'farhan' => ContactStatus.requestSent,
          'nikhil' => ContactStatus.none,
          _ => ContactStatus.friend,
        },
      ),
  ];
}
