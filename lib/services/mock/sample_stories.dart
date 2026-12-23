import '../../core/constants/app_assets.dart';
import '../../models/story_model.dart';
import 'sample_users.dart';

abstract final class SampleStories {
  static List<StoryGroup> build() {
    final now = DateTime.now();
    var n = 0;
    StoryModel photo(
      String scene,
      int minutes, {
      String caption = '',
      bool seen = false,
      List<String> viewers = const [],
    }) => StoryModel(
      id: 'story${n++}',
      imageAsset: AppAssets.scene(scene),
      text: caption,
      postedAt: now.subtract(Duration(minutes: minutes)),
      isSeen: seen,
      viewerIds: viewers,
    );
    StoryModel words(
      String text,
      int minutes, {
      int gradient = 0,
      bool seen = false,
    }) => StoryModel(
      id: 'story${n++}',
      text: text,
      gradient: gradient,
      postedAt: now.subtract(Duration(minutes: minutes)),
      isSeen: seen,
    );

    return [
      StoryGroup(
        userId: SampleUsers.meId,
        stories: [
          photo(
            'chai',
            130,
            caption: 'Third cup. No regrets.',
            seen: true,
            viewers: ['ananya', 'kabir', 'ishita', 'zoya'],
          ),
        ],
      ),
      StoryGroup(
        userId: 'ananya',
        stories: [
          photo('kites', 44, caption: 'Rooftop season is here'),
          words(
            'Kite count: 7 flown, 6 lost, 1 stuck in a neem tree',
            38,
            gradient: 3,
          ),
          photo('diyas', 12, caption: 'And then the lights came on'),
        ],
      ),
      StoryGroup(
        userId: 'zoya',
        stories: [
          words('Final cut is done. Now I sleep.', 95, gradient: 1, seen: true),
          photo('mountains', 70, caption: 'Next stop'),
        ],
      ),
      StoryGroup(
        userId: 'ishita',
        stories: [photo('chai', 210, caption: 'Table for one, tea for two')],
      ),
      StoryGroup(
        userId: 'sara',
        stories: [photo('beach', 400, caption: 'Office for today', seen: true)],
      ),
      StoryGroup(
        userId: 'meera',
        stories: [
          words('Riyaaz at 6 AM hits different', 600, gradient: 2, seen: true),
        ],
      ),
    ];
  }
}
