import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sapna_chat/core/errors/app_exceptions.dart';
import 'package:sapna_chat/core/router/app_routes.dart';
import 'package:sapna_chat/features/stories/controllers/stories_controller.dart';
import 'package:sapna_chat/models/message_model.dart';
import 'package:sapna_chat/models/story_model.dart';

import 'helpers/test_app.dart';

void main() {
  appTest('a friend’s stories advance on tap, are viewed and liked', (
    tester,
  ) async {
    final backend = TestBackend();
    final app = await startApp(tester, at: AppRoutes.updates, backend: backend);
    expect(find.text('Naina Rao'), findsOneWidget);
    await app.go(AppRoutes.story('p-naina'));
    expect(find.text('Rooftop season is here'), findsOneWidget);
    await tester.tapAt(const Offset(330, 400));
    await app.settle(500);
    expect(find.text('Seven kites flown'), findsOneWidget);
    await tester.tap(find.byTooltip('Like'));
    await app.settle(300);
    expect(find.byTooltip('Unlike'), findsOneWidget);
    expect(backend.stories.log, [
      'seen s-kites',
      'seen s-count',
      'like s-count true',
    ]);
    await app.close();
  });

  appTest('a view that did not reach the server is sent again', (tester) async {
    final backend = TestBackend();
    final app = await startApp(tester, at: AppRoutes.updates, backend: backend);
    backend.stories.failure = AppErrorType.network;
    app.router.push(AppRoutes.story('p-naina')).ignore();
    await app.settle(600);
    expect(backend.stories.log, isNot(contains('seen s-kites')));
    backend.stories.failure = null;
    await app.settle(6000);
    expect(backend.stories.log.where((l) => l == 'seen s-kites'), hasLength(1));
    await app.close();
  });

  appTest('a like that fails is taken back', (tester) async {
    final backend = TestBackend();
    final app = await startApp(
      tester,
      at: AppRoutes.story('p-naina'),
      backend: backend,
    );
    backend.stories.failure = AppErrorType.network;
    await tester.tap(find.byTooltip('Like'));
    await app.settle(300);
    expect(find.byTooltip('Like'), findsOneWidget);
    expect(find.text(AppErrorType.network.message), findsOneWidget);
    await app.close();
  });

  appTest('I see who watched and liked my story', (tester) async {
    final app = await startApp(tester, at: AppRoutes.updates);
    expect(find.textContaining('seen by 1'), findsOneWidget);
    await tester.tap(find.text('My story'));
    await app.settle();
    await tester.tap(find.text('1 view · 1 like'));
    await app.settle(500);
    expect(find.text('Viewed by 1, liked by 1'), findsOneWidget);
    expect(find.text('Naina Rao'), findsOneWidget);
    await app.close();
  });

  appTest('a text story is shared, also after a failed try', (tester) async {
    final backend = TestBackend();
    final app = await startApp(
      tester,
      at: AppRoutes.storyText,
      backend: backend,
    );
    await tester.enterText(find.byType(TextField), 'Hello from the terrace');
    await tester.pump();
    backend.stories.failure = AppErrorType.network;
    await tester.tap(find.text('Share'));
    await app.settle(300);
    expect(app.location, AppRoutes.storyText);
    backend.stories.failure = null;
    await tester.tap(find.text('Share'));
    await app.settle();
    expect(app.location, AppRoutes.updates);
    expect(find.textContaining('2 stories'), findsOneWidget);
    await app.close();
  });

  appTest('a photo story is shared', (tester) async {
    final backend = TestBackend();
    final app = await startApp(
      tester,
      at: AppRoutes.storyCreate,
      backend: backend,
    );
    app.router.go(AppRoutes.storyPhoto, extra: tinyPng);
    await app.settle();
    await tester.tap(find.text('Share'));
    await app.settle();
    expect(backend.stories.stories.last.isPhoto, isTrue);
    await app.close();
  });

  appTest('a deleted story is gone', (tester) async {
    final backend = TestBackend();
    final app = await startApp(
      tester,
      at: AppRoutes.story('u1'),
      backend: backend,
    );
    await tester.tap(find.byTooltip('More options'));
    await app.settle(500);
    await tester.tap(find.text('Delete story'));
    await app.settle();
    expect(backend.stories.stories.map((s) => s.id), isNot(contains('s-mine')));
    expect(app.location, AppRoutes.updates);
    await app.close();
  });

  for (final isOnline in [true, false]) {
    appTest(
      'a story leaves after 24 hours, ${isOnline ? 'online' : 'offline'}',
      (tester) async {
        final backend = TestBackend();
        final stories = backend.stories.stories;
        final i = stories.indexWhere((s) => s.id == 's-kites');
        stories[i] = StoryModel(
          id: 's-kites',
          userId: 'p-naina',
          text: 'Old',
          postedAt: DateTime.now().subtract(
            const Duration(hours: 23, minutes: 59, seconds: 52),
          ),
        );
        final app = await startApp(
          tester,
          at: AppRoutes.updates,
          backend: backend,
        );
        List<String> ids() => [
          for (final g in app.container.read(storiesProvider).value!)
            for (final s in g.stories) s.id,
        ];
        expect(ids(), contains('s-kites'));
        if (isOnline) {
          stories.removeAt(i);
        } else {
          backend.stories.failure = AppErrorType.network;
        }
        // The test clock moves timers, but not the time of day.
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(seconds: 9)),
        );
        await app.settle(12000);
        expect(ids(), unorderedEquals(['s-mine', 's-count']));
        await app.close();
      },
    );
  }

  appTest('new stories appear by themselves', (tester) async {
    final backend = TestBackend();
    final app = await startApp(tester, at: AppRoutes.updates, backend: backend);
    backend.stories.stories.removeWhere((s) => s.userId == 'p-naina');
    backend.stories.changed.add(null);
    await app.settle(500);
    expect(app.container.read(storiesProvider).value, hasLength(1));
    expect(find.text('No stories from friends'), findsOneWidget);
    await app.close();
  });

  appTest('a reply to a story shows it in the chat and opens it', (
    tester,
  ) async {
    final backend = TestBackend();
    final app = await startApp(
      tester,
      at: AppRoutes.story('p-naina'),
      backend: backend,
    );
    await tester.enterText(find.byType(TextField), 'So high!');
    await tester.tap(find.byTooltip('Send reply'));
    await app.settle();
    final sent = backend.chats.stored('c-naina').last;
    expect((sent.text, sent.storyReply?.story?.id), ('So high!', 's-kites'));

    await app.go(AppRoutes.chat('c-naina'));
    expect(find.text("Naina Rao's story"), findsOneWidget);
    await tester.tap(find.text("Naina Rao's story"));
    await app.settle(500);
    expect(find.text('Rooftop season is here'), findsWidgets);
    expect(find.byTooltip('Like'), findsOneWidget);
    await app.close();
  });

  appTest('the owner sees which story an answer is about, also later', (
    tester,
  ) async {
    final backend = TestBackend();
    final old = StoryModel(
      id: 's-old',
      userId: 'u1',
      text: 'Diyas are up',
      postedAt: DateTime.now().subtract(const Duration(days: 2)),
      isSeen: true,
    );
    backend.stories.ended.add(old);
    void answer(String text, StoryModel? story) => backend.chats.write(
      'c-naina',
      'p-naina',
      text,
      from: MessageModel(
        id: '',
        conversationId: 'c-naina',
        senderId: 'p-naina',
        sentAt: DateTime.now(),
        storyReply: StoryQuote(story),
      ),
    );
    answer('Beautiful', old);
    answer('And this one', null);
    final app = await startApp(
      tester,
      at: AppRoutes.chat('c-naina'),
      backend: backend,
    );
    expect(find.text('Your story'), findsNWidgets(2));
    expect(find.text('This story has ended'), findsOneWidget);
    await tester.tap(find.text('Diyas are up'));
    await app.settle(500);
    expect(find.text('0 views'), findsOneWidget);
    await app.close();
  });

  test('a message reads its story from the server', () {
    Map<String, dynamic> json(Object? story) => {
      'id': 'm',
      'conversation_id': 'c',
      'sender_id': 'u',
      'created_at': '2026-01-01T00:00:00Z',
      'type': 'text',
      'content': 'Hi',
      'seq': 1,
      'version': 1,
      'story': ?story,
    };
    expect(MessageModel.fromJson(json(null)).storyReply, isNull);
    final gone = MessageModel.fromJson(json(<String, dynamic>{})).storyReply;
    expect(gone, isNotNull);
    expect(gone!.story, isNull);
    final open = MessageModel.fromJson(
      json(<String, dynamic>{
        'id': 's',
        'user_id': 'u',
        'created_at': '2026-01-01T00:00:00Z',
        'path': 'u/s.jpg',
      }),
    ).copyWith(text: 'x').storyReply!.story!;
    expect((open.isPhoto, open.summary), (true, 'Photo'));
  });

  appTest('the archive can be found, also when every chat is in it', (
    tester,
  ) async {
    final backend = TestBackend();
    unawaited(backend.chats.chats('u1').archiveAll(archived: true));
    final app = await startApp(tester, at: AppRoutes.chats, backend: backend);
    backend.chats.reconnect('u1');
    await app.settle(500);
    expect(find.text('Archived'), findsOneWidget);
    await tester.tap(find.text('Archived'));
    await app.settle();
    expect(find.text('Naina Rao'), findsOneWidget);
    await app.close();
  });
}
