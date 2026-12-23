import '../../models/call_model.dart';
import '../../models/chat_model.dart';
import '../../models/contact_model.dart';
import '../../models/message_model.dart';
import '../../models/story_model.dart';
import '../../models/user_model.dart';

/// Data contracts used by the providers.
///
/// Phase 1 binds these to the mock classes in `services/mock`. A later phase
/// adds Supabase implementations and overrides the providers in
/// `providers/app_providers.dart`; no screen has to change.
abstract interface class UserRepository {
  Future<UserModel> fetchCurrentUser();
  Future<List<UserModel>> fetchUsers();
}

abstract interface class ChatRepository {
  Future<ChatSnapshot> fetchChats();
}

abstract interface class StoryRepository {
  Future<List<StoryGroup>> fetchStories();
}

abstract interface class CallRepository {
  Future<List<CallModel>> fetchCalls();
}

abstract interface class ContactRepository {
  Future<List<ContactModel>> fetchContacts();
}

/// Chats together with their messages, oldest message first.
class ChatSnapshot {
  const ChatSnapshot({required this.chats, required this.messages});

  final List<ChatModel> chats;
  final Map<String, List<MessageModel>> messages;
}
