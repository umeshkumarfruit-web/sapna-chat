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

  Future<TestApp> open(WidgetTester tester, String at) async {
    naina = _Phone(backend.calls);
    addTearDown(naina.container.dispose);
    return startApp(tester, at: at, backend: backend);
  }

  ActiveCall? mine(TestApp app) => app.container.read(callProvider);
  FakeCallDevice device(String user) => backend.calls.peers[user]!.last;

  Future<TestApp> talking(
    WidgetTester tester, {
    String button = 'Audio call',
  }) async {
    final app = await open(tester, AppRoutes.chat('c-naina'));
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
