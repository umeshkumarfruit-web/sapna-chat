import '../../models/story_model.dart';

/// Data contracts used by the providers.
///
/// Contracts for features still on sample data. A later phase adds Supabase
/// versions and binds them in `providers/app_providers.dart`.
abstract interface class StoryRepository {
  Future<List<StoryGroup>> fetchStories();
}
