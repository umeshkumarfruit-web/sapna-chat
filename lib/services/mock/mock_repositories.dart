import '../../config/app_config.dart';
import '../../models/call_model.dart';
import '../../models/contact_model.dart';
import '../../models/story_model.dart';
import '../../models/user_model.dart';
import '../repositories/repositories.dart';
import 'sample_calls.dart';
import 'sample_chats.dart';
import 'sample_stories.dart';
import 'sample_users.dart';

/// Answers after a short delay so loading states can be seen.
Future<T> _reply<T>(T Function() build) =>
    Future<T>.delayed(AppConfig.mockLatency, build);

class MockUserRepository implements UserRepository {
  const MockUserRepository();

  @override
  Future<UserModel> fetchCurrentUser() => _reply(() => SampleUsers.me);

  @override
  Future<List<UserModel>> fetchUsers() => _reply(SampleUsers.others);
}

class MockChatRepository implements ChatRepository {
  const MockChatRepository();

  @override
  Future<ChatSnapshot> fetchChats() => _reply(SampleChats.build);
}

class MockStoryRepository implements StoryRepository {
  const MockStoryRepository();

  @override
  Future<List<StoryGroup>> fetchStories() => _reply(SampleStories.build);
}

class MockCallRepository implements CallRepository {
  const MockCallRepository();

  @override
  Future<List<CallModel>> fetchCalls() => _reply(SampleCalls.build);
}

class MockContactRepository implements ContactRepository {
  const MockContactRepository();

  @override
  Future<List<ContactModel>> fetchContacts() => _reply(SampleUsers.contacts);
}
