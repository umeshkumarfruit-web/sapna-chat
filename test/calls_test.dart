import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sapna_chat/core/errors/app_exceptions.dart';
import 'package:sapna_chat/core/router/app_routes.dart';
import 'package:sapna_chat/features/authentication/providers/auth_provider.dart';
import 'package:sapna_chat/features/calls/controllers/call_controller.dart';
import 'package:sapna_chat/features/calls/data/call_repository.dart';
import 'package:sapna_chat/features/calls/services/call_peer.dart';
import 'package:sapna_chat/features/calls/services/call_ringer.dart';
import 'package:sapna_chat/features/settings/data/settings_repository.dart';
import 'package:sapna_chat/models/call_model.dart';

import 'helpers/fake_calls.dart';
import 'helpers/fakes.dart';
import 'helpers/test_app.dart';

/// The phone of a friend on the other end.
class _Phone {
  _Phone(FakeCalls server, [String user = 'p-naina'])
    : container = ProviderContainer(
        overrides: [
          userIdProvider.overrideWithValue(user),
          settingsRepositoryProvider.overrideWithValue(FakeSettings()),
          callRepositoryProvider.overrideWithValue(server.of(user)),
          callDeviceProvider.overrideWithValue(server.devices(user)),
          callRingerProvider.overrideWithValue(FakeRinger()),
        ],
      ) {
    container.listen(callProvider, (_, _) {});
  }

  final ProviderContainer container;
  ActiveCall? get call => container.read(callProvider);
  CallController get calls => container.read(callProvider.notifier);
}

void main() {
  late TestBackend backend;
  late _Phone naina;
  setUp(() => backend = TestBackend());

  Future<TestApp> open(
    WidgetTester tester,
    String at, {
    Size size = const Size(390, 844),
  }) async {
    naina = _Phone(backend.calls);
    addTearDown(naina.container.dispose);
    return startApp(tester, at: at, backend: backend, size: size);
  }

  ActiveCall? mine(TestApp app) => app.container.read(callProvider);
  FakeCallDevice device(String user) => backend.calls.peers[user]!.last;

  Future<TestApp> talking(
    WidgetTester tester, {
    String button = 'Audio call',
    Size size = const Size(390, 844),
  }) async {
    final app = await open(tester, AppRoutes.chat('c-naina'), size: size);
    await tester.tap(find.byTooltip(button));
    await app.settle(600);
    naina.calls.accept().ignore();
    await app.settle(3000);
    return app;
  }

  appTest('a call rings, connects, and ends on both sides', (tester) async {
    final app = await open(tester, AppRoutes.chat('c-naina'));
    await tester.tap(find.byTooltip('Audio call'));
    await app.settle(600);
    expect(find.text('Calling…'), findsOneWidget);
    expect(backend.ringer.sound, 'outgoing');
    expect(naina.call?.phase, CallPhase.incoming);
    expect(naina.call?.peer.name, 'Aarav Sharma');

    naina.calls.accept().ignore();
    await app.settle(3000);
    expect(mine(app)?.phase, CallPhase.connected);
    expect(naina.call?.phase, CallPhase.connected);
    expect(backend.ringer.sound, isNull);
    expect(find.textContaining(RegExp(r'^00:0\d$')), findsOneWidget);
    expect(device('u1').offers, 1);

    await tester.tap(find.byIcon(Icons.call_end_rounded));
    await app.settle();
    expect(app.location, AppRoutes.chat('c-naina'));
    expect(naina.call?.notice, 'Call ended');
    await app.settle(4500);
    expect(naina.call, isNull);
    expect(device('u1').isClosed && device('p-naina').isClosed, isTrue);
    expect(backend.calls.statuses.last, CallStatus.ended);
    await app.close();
  });

  appTest('an incoming call opens anywhere and can be answered', (
    tester,
  ) async {
    final app = await open(tester, AppRoutes.settings);
    naina.calls.start(backend.people.users['u1']!, CallType.video).ignore();
    await app.settle(800);
    expect(find.text('Incoming video call'), findsOneWidget);
    expect(find.text('Naina Rao'), findsOneWidget);
    expect(backend.ringer.sound, 'incoming');
    await tester.tap(find.text('Accept'));
    await app.settle(3000);
    expect(mine(app)?.phase, CallPhase.connected);
    expect(find.text('their picture'), findsOneWidget);
    expect(find.text('my picture'), findsOneWidget);
    expect(device('u1').isSpeakerOn, isTrue);
    naina.calls.toggleCamera();
    await app.settle(300);
    expect(find.text('their picture'), findsNothing);
    naina.calls.hangUp();
    await app.settle(600);
    expect(find.text('Call ended'), findsOneWidget);
    await app.settle(5000);
    expect(app.location, AppRoutes.settings);
    await app.close();
  });

  group('With the app closed or in the background,', () {
    void show(WidgetTester tester, {required bool isShown}) {
      for (final step
          in isShown
              ? const [
                  AppLifecycleState.hidden,
                  AppLifecycleState.inactive,
                  AppLifecycleState.resumed,
                ]
              : const [
                  AppLifecycleState.inactive,
                  AppLifecycleState.hidden,
                  AppLifecycleState.paused,
                ]) {
        tester.binding.handleAppLifecycleStateChanged(step);
      }
    }

    for (final label in ['Answer', 'a touch']) {
      appTest('$label starts the app with the call', (tester) async {
        final isAnswer = label == 'Answer';
        backend.calls.ring('p-naina', 'u1', CallType.audio).ignore();
        await tester.pump(const Duration(milliseconds: 100));
        final id = backend.calls.lastId;
        backend.push.launchCall = (callId: id, isAnswer: isAnswer);
        final app = await open(tester, AppRoutes.splash);
        await app.settle(5000);
        expect(app.location, AppRoutes.call);
        expect(
          mine(app)?.phase,
          isAnswer ? CallPhase.connecting : CallPhase.incoming,
        );
        expect(backend.ringer.sound, isAnswer ? isNull : 'incoming');
        expect(app.container.read(openingCallProvider), isFalse);
        expect(backend.push.log, contains('quiet $id'));
        app.container.read(callProvider.notifier).hangUp();
        await app.settle();
        expect(app.location, AppRoutes.chats);
        await app.close();
      });
    }

    appTest('a call that is over opens nothing', (tester) async {
      final app = await open(tester, AppRoutes.settings);
      backend.push.openedCallsOut.add((callId: 'k1', isAnswer: true));
      await tester.pump();
      await tester.pump();
      expect(app.container.read(openingCallProvider), isTrue);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await app.settle(500);
      expect(app.container.read(openingCallProvider), isFalse);
      expect(mine(app), isNull);
      expect(app.location, AppRoutes.settings);
      await app.close();
    });

    appTest('a locked phone shows the call and nothing else', (tester) async {
      backend.isPhoneLocked = true;
      final app = await open(tester, AppRoutes.settings);
      show(tester, isShown: false);
      naina.calls.start(backend.people.users['u1']!, CallType.audio).ignore();
      await app.settle(800);
      backend.push.openedCallsOut.add((callId: mine(app)!.id, isAnswer: false));
      show(tester, isShown: true);
      await app.settle();
      expect(find.text('Accept'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await tester.tap(find.text('Decline'));
      await app.settle();
      expect(app.location, AppRoutes.settings);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      show(tester, isShown: false);
      show(tester, isShown: true);
      await app.settle(200);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await app.close();
    });

    appTest('only the notification rings, until the app is opened', (
      tester,
    ) async {
      final app = await open(tester, AppRoutes.settings);
      show(tester, isShown: false);
      naina.calls.start(backend.people.users['u1']!, CallType.audio).ignore();
      await app.settle(800);
      expect(mine(app)?.phase, CallPhase.incoming);
      expect(backend.ringer.sound, isNull);
      show(tester, isShown: true);
      await app.settle(200);
      expect(backend.ringer.sound, 'incoming');
      expect(backend.push.log, contains('quiet ${mine(app)!.id}'));
      naina.calls.hangUp();
      await app.settle();
      expect(backend.ringer.sound, isNull);
      await app.close();
    });

    appTest('without notifications the app rings itself', (tester) async {
      backend.push.ringsCalls = false;
      final app = await open(tester, AppRoutes.settings);
      show(tester, isShown: false);
      naina.calls.start(backend.people.users['u1']!, CallType.audio).ignore();
      await app.settle(800);
      expect(backend.ringer.sound, 'incoming');
      show(tester, isShown: true);
      naina.calls.hangUp();
      await app.settle();
      await app.close();
    });
  });

  appTest('buds take over the sound, and give it back', (tester) async {
    final app = await talking(tester, button: 'Video call');
    expect(device('u1').isSpeakerOn, isTrue);
    device('u1').onHeadset!(isConnected: true);
    await app.settle(200);
    expect(device('u1').isSpeakerOn, isFalse);
    device('u1').onHeadset!(isConnected: false);
    await app.settle(200);
    expect(device('u1').isSpeakerOn, isTrue);
    naina.calls.hangUp();
    await app.settle(6000);
    await app.close();
  });

  appTest('with buds, the speaker is one touch away', (tester) async {
    final app = await talking(tester);
    device('u1').onHeadset!(isConnected: true);
    await app.settle(200);
    await tester.tap(find.text('Headset'));
    await app.settle(200);
    expect(device('u1').isSpeakerOn, isTrue);
    await tester.tap(find.text('Speaker'));
    await app.settle(200);
    expect(device('u1').isSpeakerOn, isFalse);
    naina.calls.hangUp();
    await app.settle(6000);
    await app.close();
  });

  appTest('declining tells the caller', (tester) async {
    final app = await open(tester, AppRoutes.contacts);
    naina.calls.start(backend.people.users['u1']!, CallType.audio).ignore();
    await app.settle(800);
    await tester.tap(find.text('Decline'));
    await app.settle(600);
    expect(naina.call?.notice, 'Call declined');
    expect(app.location, AppRoutes.contacts);
    expect(backend.ringer.sound, isNull);
    await app.close();
  });

  appTest('nobody answers, or the caller gives up', (tester) async {
    final app = await open(tester, AppRoutes.chat('c-naina'));
    await tester.tap(find.byTooltip('Audio call'));
    await app.settle(600);
    await tester.pump(CallController.ringTime);
    await app.settle(300);
    expect(find.text('No answer'), findsOneWidget);
    expect(naina.call, isNull);
    await app.settle(5000);

    await tester.tap(find.byTooltip('Audio call'));
    await app.settle(600);
    await tester.tap(find.byIcon(Icons.call_end_rounded));
    await app.settle(600);
    expect(naina.call, isNull);
    expect(backend.calls.statuses.last, CallStatus.missed);
    await app.close();
  });

  appTest('mute and speaker work, and the other side sees the mute', (
    tester,
  ) async {
    final app = await talking(tester);
    await tester.tap(find.text('Mute'));
    await tester.tap(find.text('Speaker'));
    await app.settle(300);
    expect(device('u1').isMicOn, isFalse);
    expect(device('u1').isSpeakerOn, isTrue);
    expect(naina.call?.isPeerMicOn, isFalse);
    naina.calls.toggleMicrophone();
    await app.settle(300);
    expect(find.text('Microphone off'), findsOneWidget);
    await app.close();
  });

  appTest('the call goes on while the app is used', (tester) async {
    final app = await talking(tester);
    await tester.tap(find.byTooltip('Back to the app'));
    await app.settle();
    expect(find.text('Return to call with Naina Rao'), findsOneWidget);
    expect(mine(app)?.phase, CallPhase.connected);
    await app.go(AppRoutes.settings);
    await tester.tap(find.text('Return to call with Naina Rao'));
    await app.settle();
    expect(find.text('Mute'), findsOneWidget);
    expect(find.text('Return to call with Naina Rao'), findsNothing);
    await app.close();
  });

  appTest('both devices get a relay for the call', (tester) async {
    final app = await talking(tester);
    expect(device('u1').relays.single['username'], 'u1');
    expect(device('p-naina').relays.single['username'], 'p-naina');
    await app.close();
  });

  appTest('an answered call is there at once', (tester) async {
    final app = await open(tester, AppRoutes.settings);
    backend.calls
      ..relayDelay = const Duration(seconds: 2)
      ..linkDelay = const Duration(milliseconds: 700)
      ..delay = const Duration(milliseconds: 300);
    naina.calls.start(backend.people.users['u1']!, CallType.audio).ignore();
    // All of that happens while it rings.
    await app.settle(4000);
    await tester.tap(find.text('Accept'));
    var waited = 0;
    while (naina.call?.phase != CallPhase.connected ||
        mine(app)?.phase != CallPhase.connected) {
      await app.settle(50);
      expect(waited += 50, lessThan(1200));
    }
    debugPrint('Connected after $waited ms');
    await app.close();
  });

  for (final button in ['Audio call', 'Video call']) {
    appTest('the screen can be shared: $button', (tester) async {
      final app = await talking(tester, button: button);
      await tester.tap(find.byTooltip('Share screen'));
      await app.settle(300);
      expect(naina.call?.isPeerSharing, isTrue);
      expect(find.textContaining('Sharing screen'), findsOneWidget);
      await tester.tap(find.byTooltip('Stop sharing'));
      await app.settle(300);
      expect(naina.call?.isPeerSharing, isFalse);
      expect(device('u1').endSharing, isNull);

      // Stopped from the status bar.
      await tester.tap(find.byTooltip('Share screen'));
      await app.settle(300);
      device('u1').endSharing!();
      await app.settle(300);
      expect(mine(app)?.isSharing, isFalse);
      expect(naina.call?.isPeerSharing, isFalse);

      device('u1').refusesSharing = true;
      await tester.tap(find.byTooltip('Share screen'));
      await app.settle(300);
      expect(mine(app)?.isSharing, isFalse);

      naina.calls.toggleSharing().ignore();
      await app.settle(300);
      expect(find.text('their screen'), findsOneWidget);
      expect(tester.takeException(), isNull);
      naina.calls.toggleSharing().ignore();
      await app.settle(300);
      expect(find.text('their screen'), findsNothing);
      await app.close();
    });
  }

  for (final size in const [
    Size(280, 653),
    Size(320, 568),
    Size(568, 320),
    Size(844, 390),
    Size(834, 1112),
  ]) {
    appTest('a shared screen fits $size, for two and three people', (
      tester,
    ) async {
      final app = await talking(tester, size: size);
      naina.calls.toggleSharing().ignore();
      await app.settle(300);
      expect(find.text('their screen'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Share screen'));
      await app.settle(300);
      expect(tester.takeException(), isNull);
      final omar = _Phone(backend.calls, 'p-omar');
      addTearDown(omar.container.dispose);
      backend.people.friendships.add(('p-omar', 'u1'));
      app.container
          .read(callProvider.notifier)
          .invite(backend.people.users['p-omar']!)
          .ignore();
      await app.settle(500);
      omar.calls.accept().ignore();
      await app.settle(2000);
      expect(mine(app)?.isGroup, isTrue);
      expect(find.text('their screen'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await app.close();
    });
  }

  appTest('a slow relay server delays the call but does not break it', (
    tester,
  ) async {
    backend.calls.relayDelay = const Duration(seconds: 6);
    final app = await talking(tester);
    expect(mine(app)?.phase, CallPhase.connecting);
    await app.settle(8000);
    expect(mine(app)?.phase, CallPhase.connected);
    expect(naina.call?.phase, CallPhase.connected);
    await app.close();
  });

  appTest('hanging up while waiting for a relay ends the call', (tester) async {
    backend.calls.relayDelay = const Duration(seconds: 6);
    final app = await open(tester, AppRoutes.chat('c-naina'));
    await tester.tap(find.byTooltip('Audio call'));
    await app.settle(600);
    await tester.tap(find.byIcon(Icons.call_end_rounded));
    await app.settle(8000);
    expect(mine(app), isNull);
    expect(naina.call, isNull);
    expect(backend.calls.statuses.last, CallStatus.missed);
    expect(device('u1').isClosed, isTrue);
    await app.close();
  });

  appTest('lost signals are repeated', (tester) async {
    final app = await open(tester, AppRoutes.chat('c-naina'));
    await tester.tap(find.byTooltip('Audio call'));
    await app.settle(600);
    backend.calls.isLossy = true;
    naina.calls.accept().ignore();
    await app.settle(3000);
    expect(mine(app)?.phase, CallPhase.connecting);
    backend.calls.isLossy = false;
    await app.settle(5000);
    expect(mine(app)?.phase, CallPhase.connected);
    expect(naina.call?.phase, CallPhase.connected);
    await app.close();
  });

  appTest('a broken connection is repaired', (tester) async {
    final app = await talking(tester);
    // The pause between two new offers has to pass on the real clock.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 8100)),
    );
    device('u1').report(PeerConnection.interrupted);
    device('p-naina').report(PeerConnection.interrupted);
    await app.settle(500);
    expect(find.text('Reconnecting…'), findsOneWidget);
    await app.settle(6000);
    expect(mine(app)?.phase, CallPhase.connected);
    expect(naina.call?.phase, CallPhase.connected);
    expect(device('u1').restarts, 1);
    await app.close();
  });

  appTest('a connection that stays away ends the call', (tester) async {
    final app = await talking(tester);
    backend.calls.isLossy = true;
    device('u1').report(PeerConnection.failed);
    await app.settle(500);
    await tester.pump(CallController.connectTime);
    await app.settle(300);
    expect(find.text('The connection was lost'), findsOneWidget);
    await app.settle(500);
    expect(backend.calls.statuses.last, CallStatus.ended);
    await app.close();
  });

  appTest('without a microphone nobody is rung', (tester) async {
    backend.calls.isMicrophoneBlocked = true;
    final app = await open(tester, AppRoutes.chat('c-naina'));
    await tester.tap(find.byTooltip('Audio call'));
    await app.settle(600);
    expect(
      find.text(AppErrorType.microphoneUnavailable.message),
      findsOneWidget,
    );
    expect(naina.call, isNull);
    expect(backend.calls.statuses, hasLength(2));
    await app.close();
  });

  appTest('another device that answers stops the ringing here', (tester) async {
    final app = await open(tester, AppRoutes.contacts);
    backend.calls.ring('p-naina', 'u1', CallType.audio).ignore();
    await app.settle(600);
    expect(find.text('Accept'), findsOneWidget);
    backend.calls.of('u1').accept(mine(app)!.id).ignore();
    await app.settle(600);
    expect(find.text('Accept'), findsNothing);
    expect(backend.calls.statuses.last, CallStatus.active);
    await app.close();
  });

  /// The friends that Aarav can add, with their phones.
  List<_Phone> addFriends(List<String> users) {
    for (final user in users) {
      backend.people.friendships.add((user, 'u1'));
    }
    return [for (final user in users) _Phone(backend.calls, user)]
      ..forEach((phone) => addTearDown(phone.container.dispose));
  }

  Future<void> add(WidgetTester tester, TestApp app, String name) async {
    await tester.tap(find.byTooltip('Add people'));
    await app.settle(600);
    await tester.tap(find.widgetWithText(ListTile, name));
    await app.settle(800);
  }

  List<CallPhase> phases(ActiveCall? call) => [
    for (final person in call!.people) person.phase,
  ];

  for (final button in ['Audio call', 'Video call']) {
    appTest('people can be added: $button', (tester) async {
      final [omar, sana, leela] = addFriends(['p-omar', 'p-sana', 'p-leela']);
      final app = await talking(tester, button: button);
      await add(tester, app, 'Omar Farooq');
      expect(find.textContaining('Calling…'), findsOneWidget);
      expect(omar.call?.phase, CallPhase.incoming);
      expect(omar.call?.peer.name, 'Aarav Sharma');
      expect(omar.call?.isGroup, isTrue);

      omar.calls.accept().ignore();
      await app.settle(3000);
      const both = [CallPhase.connected, CallPhase.connected];
      expect(phases(mine(app)), both);
      expect(phases(naina.call), both);
      expect(phases(omar.call), both);
      expect(find.text('You'), findsOneWidget);
      expect(
        find.text('their picture'),
        button == 'Video call' ? findsNWidgets(2) : findsNothing,
      );
      // Nobody was disconnected for it.
      expect(device('u1').peers.map((peer) => peer.offers), [1, 1]);

      omar.calls.toggleMicrophone();
      await app.settle(300);
      expect(find.bySemanticsLabel('Microphone off'), findsOneWidget);

      await add(tester, app, 'Sana Qureshi');
      sana.calls.accept().ignore();
      await app.settle(3000);
      expect(phases(sana.call), [...both, CallPhase.connected]);
      expect(find.byTooltip('Add people'), findsNothing);
      expect(leela.call, isNull);

      // The person who began the call leaves, and the others go on.
      await tester.tap(find.byIcon(Icons.call_end_rounded));
      await app.settle(600);
      expect(mine(app), isNull);
      expect(phases(naina.call), both);
      expect(naina.call?.news, 'Aarav left the call');
      omar.calls.hangUp();
      await app.settle(600);
      expect(naina.call?.phase, CallPhase.connected);
      expect(naina.call?.peer.name, 'Sana Qureshi');
      sana.calls.hangUp();
      await app.settle(600);
      expect(naina.call?.notice, 'Call ended');
      await app.close();
    });
  }

  appTest('an added person can decline, and be added again', (tester) async {
    final [omar] = addFriends(['p-omar']);
    final app = await talking(tester);
    await add(tester, app, 'Omar Farooq');
    omar.calls.hangUp();
    await app.settle(600);
    expect(find.text('Omar declined'), findsOneWidget);
    expect(mine(app)?.phase, CallPhase.connected);
    expect(mine(app)?.isGroup, isFalse);

    for (var i = 0; i < 2; i++) {
      await app.settle(4000);
      await add(tester, app, 'Omar Farooq');
      omar.calls.accept().ignore();
      await app.settle(3000);
      expect(phases(mine(app)), [CallPhase.connected, CallPhase.connected]);
      omar.calls.hangUp();
      await app.settle(600);
      expect(find.text('Omar left the call'), findsWidgets);
    }
    expect(mine(app)?.phase, CallPhase.connected);
    await app.close();
  });

  appTest('someone in another call cannot be added', (tester) async {
    addFriends(['p-omar']);
    backend.people.friendships.add(('p-omar', 'p-sana'));
    final app = await talking(tester);
    backend.calls.ring('p-sana', 'p-omar', CallType.audio).ignore();
    await app.settle(300);
    await add(tester, app, 'Omar Farooq');
    expect(find.text(AppErrorType.personBusy.message), findsOneWidget);
    expect(mine(app)?.phase, CallPhase.connected);
    await app.close();
  });

  appTest('one lost connection does not end a group call', (tester) async {
    final [omar] = addFriends(['p-omar']);
    final app = await talking(tester);
    await add(tester, app, 'Omar Farooq');
    omar.calls.accept().ignore();
    await app.settle(3000);
    backend.calls.isLossy = true;
    device('u1').report(PeerConnection.failed);
    await app.settle(300);
    expect(find.textContaining('Reconnecting…'), findsOneWidget);
    await tester.pump(CallController.connectTime);
    await app.settle(300);
    expect(phases(mine(app)), [CallPhase.connected, CallPhase.reconnecting]);
    await app.close();
  });

  appTest('strangers cannot be called', (tester) async {
    final app = await open(tester, AppRoutes.chat('c-omar'));
    final button = tester.widget<IconButton>(
      find.ancestor(
        of: find.byIcon(Icons.call_outlined),
        matching: find.byType(IconButton),
      ),
    );
    expect(button.onPressed, isNull);
    await app.close();
  });

  appTest('the history shows real calls and can be cleared', (tester) async {
    final app = await open(tester, AppRoutes.calls);
    expect(find.textContaining('Missed ·'), findsOneWidget);
    expect(find.textContaining('Outgoing ·'), findsOneWidget);
    await tester.tap(find.byTooltip('More options'));
    await app.settle();
    await tester.tap(find.text('Clear call history'));
    await app.settle();
    await tester.tap(find.text('Clear'));
    await app.settle();
    expect(find.text('No calls yet'), findsOneWidget);
    await app.close();
  });
}
