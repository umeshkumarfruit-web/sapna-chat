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

/// The phone of Naina, the friend on the other end.
class _Phone {
  _Phone(FakeCalls server)
    : container = ProviderContainer(
        overrides: [
          userIdProvider.overrideWithValue('p-naina'),
          settingsRepositoryProvider.overrideWithValue(FakeSettings()),
          callRepositoryProvider.overrideWithValue(server.of('p-naina')),
          callPeerProvider.overrideWithValue(server.devices('p-naina')),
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
  FakeCallPeer device(String user) => backend.calls.peers[user]!.last;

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
