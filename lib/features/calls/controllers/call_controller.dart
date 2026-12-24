import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../core/errors/app_exceptions.dart';
import '../../../models/call_model.dart';
import '../../../models/user_model.dart';
import '../../authentication/providers/auth_provider.dart';
import '../../settings/providers/user_settings_provider.dart';
import '../data/call_repository.dart';
import '../services/call_peer.dart';
import '../services/call_ringer.dart';

enum CallPhase { incoming, calling, connecting, connected, reconnecting, over }

@immutable
class ActiveCall {
  const ActiveCall({
    required this.id,
    required this.peer,
    required this.type,
    required this.isCaller,
    required this.phase,
    this.isMicOn = true,
    this.isCameraOn = false,
    this.isFrontCamera = true,
    this.isSpeakerOn = false,
    this.isPeerMicOn = true,
    this.isPeerCameraOn = false,
    this.connectedAt,
    this.notice,
  });

  final String id;
  final UserModel peer;
  final CallType type;
  final bool isCaller;
  final CallPhase phase;
  final bool isMicOn;
  final bool isCameraOn;
  final bool isFrontCamera;
  final bool isSpeakerOn;
  final bool isPeerMicOn;
  final bool isPeerCameraOn;
  final DateTime? connectedAt;

  /// Why the call ended, or what went wrong.
  final String? notice;

  bool get isVideo => type == CallType.video;
  String get name => peer.name.isEmpty ? 'Unavailable account' : peer.name;

  ActiveCall copyWith({
    CallPhase? phase,
    bool? isMicOn,
    bool? isCameraOn,
    bool? isFrontCamera,
    bool? isSpeakerOn,
    bool? isPeerMicOn,
    bool? isPeerCameraOn,
    DateTime? connectedAt,
    String? notice,
  }) => ActiveCall(
    id: id,
    peer: peer,
    type: type,
    isCaller: isCaller,
    phase: phase ?? this.phase,
    isMicOn: isMicOn ?? this.isMicOn,
    isCameraOn: isCameraOn ?? this.isCameraOn,
    isFrontCamera: isFrontCamera ?? this.isFrontCamera,
    isSpeakerOn: isSpeakerOn ?? this.isSpeakerOn,
    isPeerMicOn: isPeerMicOn ?? this.isPeerMicOn,
    isPeerCameraOn: isPeerCameraOn ?? this.isPeerCameraOn,
    connectedAt: connectedAt ?? this.connectedAt,
    notice: notice ?? this.notice,
  );
}

/// Which call changed, or null when any may have. The only subscription to the
/// channel: the running call and the history both listen to this.
final callEventsProvider = Provider<Stream<String?>>((ref) {
  final userId = ref.watch(userIdProvider);
  if (userId == null) return const Stream.empty();
  final events = StreamController<String?>.broadcast();
  final channel = ref
      .watch(callRepositoryProvider)
      .changes(userId)
      .listen(events.add);
  ref.onDispose(() {
    unawaited(channel.cancel());
    unawaited(events.close());
  });
  return events.stream;
});

/// The one call of this device, from the first ring to the end. Runs for the
/// whole session, so a call survives moving around in the app.
final callProvider = NotifierProvider<CallController, ActiveCall?>(
  CallController.new,
);

/// How two devices connect. The callee says "ready" until an offer arrives, the
/// caller answers with an offer, the callee with an answer. Each offer has a
/// number, so late or repeated signals do no harm. After an interruption the
/// caller makes a new offer.
class CallController extends Notifier<ActiveCall?> {
  static const Duration ringTime = Duration(seconds: 45);
  static const Duration connectTime = Duration(seconds: 35);
  static const Duration _sign = Duration(seconds: 20);
  static const Duration _retry = Duration(seconds: 2);
  static const Duration _restartPause = Duration(seconds: 8);

  _Session? _session;
  Timer? _goodbye;

  @override
  ActiveCall? build() {
    final ringer = ref.watch(callRingerProvider);
    ref.onDispose(() {
      _goodbye?.cancel();
      ringer.stop();
      final session = _session;
      _session = null;
      if (session != null) unawaited(session.close());
    });
    if (ref.watch(userIdProvider) == null) return null;
    final events = ref.watch(callEventsProvider).listen(_changed);
    ref.onDispose(events.cancel);
    return null;
  }

  CallRepository get _calls => ref.read(callRepositoryProvider);
  CallRinger get _ringer => ref.read(callRingerProvider);
  bool get _isFree => state == null || state!.phase == CallPhase.over;

  // Starting and ending --------------------------------------------------------

  /// Calls a friend. Problems are shown on the call screen.
  Future<void> start(UserModel peer, CallType type) async {
    if (!_isFree) throw const AppException(AppErrorType.alreadyCalling);
    final session = _open(
      ActiveCall(
        id: const Uuid().v4(),
        peer: peer,
        type: type,
        isCaller: true,
        phase: CallPhase.calling,
      ),
    );
    try {
      await _openMedia(session);
      if (!_isCurrent(session)) return;
      session.isPlaced = true;
      final call = await _calls.start(session.id, peer.id, type);
      if (!_isCurrent(session)) {
        // Hung up while the request was on its way.
        await _tellServer(session.id);
        return;
      }
      if (call.status == CallStatus.busy) {
        session.isPlaced = false;
        _finish(session, '${peer.firstName} is in another call');
        return;
      }
      _ringer.outgoing();
      session.deadline = Timer(ringTime, () => _giveUp(session, 'No answer'));
      // The server gives relays only to a call that it knows.
      await _connect(session, _calls.relays(session.id));
      if (!_isCurrent(session)) return;
      _listen(session);
    } on Object catch (error) {
      _fail(session, AppException.from(error));
    }
  }

  Future<void> accept() async {
    final call = state;
    final session = _session;
    if (call == null || session == null || call.phase != CallPhase.incoming) {
      return;
    }
    _ringer.stop();
    session.deadline?.cancel();
    state = call.copyWith(phase: CallPhase.connecting);
    try {
      final relays = _calls.relays(session.id);
      await _openMedia(session);
      if (!_isCurrent(session)) return;
      await _calls.accept(session.id);
      if (!_isCurrent(session)) return;
      _accepted(session);
      await _connect(session, relays);
      if (!_isCurrent(session)) return;
      _listen(session);
      session.askForOffer(_retry, Duration.zero);
    } on Object catch (error) {
      _fail(session, AppException.from(error));
    }
  }

  /// Declines, gives up or hangs up.
  void hangUp() {
    final session = _session;
    if (session == null) {
      state = null;
      return;
    }
    _giveUp(session, null);
  }

  _Session _open(ActiveCall call) {
    _goodbye?.cancel();
    final session = _Session(call.id, ref.read(callPeerProvider)());
    _session = session;
    state = call;
    return session;
  }

  bool _isCurrent(_Session session) => identical(_session, session);

  Future<void> _openMedia(_Session session) async {
    final call = state!;
    await session.peer.openMedia(video: call.isVideo);
    if (!_isCurrent(session)) return;
    state = state!.copyWith(
      isCameraOn: session.peer.hasCamera,
      isSpeakerOn: call.isVideo,
    );
  }

  Future<void> _connect(
    _Session session,
    Future<List<Map<String, dynamic>>> relays,
  ) async {
    final servers = await relays;
    if (!_isCurrent(session)) return;
    await session.peer.connect(relays: servers);
    if (!_isCurrent(session)) return;
    session
      ..watch(session.peer.connection, (event) => _connection(session, event))
      ..watch(session.peer.candidates, session.found);
  }

  void _accepted(_Session session) {
    _ringer.stop();
    state = state!.copyWith(phase: CallPhase.connecting);
    session.deadline?.cancel();
    session.deadline = Timer(connectTime, () => _giveUp(session, _noPath));
    session.signs ??= Timer.periodic(_sign, (_) => _keepAlive(session));
  }

  static const String _noPath =
      'These two networks could not be connected. Try Wi-Fi.';

  void _giveUp(_Session session, String? notice) {
    if (!_isCurrent(session)) return;
    if (session.isPlaced || !state!.isCaller) {
      unawaited(_tellServer(session.id));
    }
    _finish(session, notice);
  }

  void _fail(_Session session, AppException error) {
    if (_isCurrent(session)) _giveUp(session, error.message);
  }

  /// Leaves the call on this device. A [notice] stays readable for a moment.
  void _finish(_Session session, String? notice) {
    if (!_isCurrent(session)) return;
    _session = null;
    _ringer.stop();
    unawaited(session.close());
    if (notice == null) {
      state = null;
      return;
    }
    state = state!.copyWith(
      phase: CallPhase.over,
      notice: notice,
      isCameraOn: false,
      isPeerCameraOn: false,
    );
    _goodbye = Timer(const Duration(seconds: 4), () => state = null);
  }

  /// If this never arrives, the server ends the call after a minute.
  Future<void> _tellServer(String callId) async {
    final calls = _calls;
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        await calls.end(callId);
        return;
      } on AppException catch (error) {
        if (!error.isTemporary) return;
        await Future<void>.delayed(Duration(seconds: 1 << attempt));
      }
    }
  }

  // News from the server -------------------------------------------------------

  Future<void> _changed(String? callId) async {
    try {
      final session = _session;
      if (session != null && (callId == null || callId == session.id)) {
        final call = await _calls.fetch(session.id);
        if (call != null) _apply(session, call);
      }
      if (!_isFree || !ref.mounted) return;
      final call = callId == null
          ? await _calls.ringing()
          : await _calls.fetch(callId);
      if (call == null || call.isCaller || !_isFree || !ref.mounted) return;
      if (call.status == CallStatus.ringing) _ring(call);
    } on AppException catch (error) {
      debugPrint('Call news not loaded: ${error.type.name}');
    }
  }

  void _ring(CallModel call) {
    final session = _open(
      ActiveCall(
        id: call.id,
        peer: call.peer,
        type: call.type,
        isCaller: false,
        phase: CallPhase.incoming,
      ),
    );
    // The caller gives up first. This is for when that news gets lost.
    session.deadline = Timer(
      ringTime + const Duration(seconds: 15),
      () => _finish(session, null),
    );
    if (ref.read(userSettingsProvider).value?.notificationsEnabled ?? true) {
      _ringer.incoming();
    }
  }

  void _apply(_Session session, CallModel call) {
    if (!_isCurrent(session)) return;
    final phase = state!.phase;
    if (call.isOver) {
      _finish(
        session,
        phase == CallPhase.incoming
            ? null
            : switch (call.status) {
                CallStatus.declined => 'Call declined',
                CallStatus.missed => 'No answer',
                _ => 'Call ended',
              },
      );
    } else if (call.status == CallStatus.active) {
      if (phase == CallPhase.calling) _accepted(session);
      // Another device of this person answered.
      if (phase == CallPhase.incoming) _finish(session, null);
    }
  }

  Future<void> _keepAlive(_Session session) async {
    try {
      _apply(session, await _calls.keepAlive(session.id));
    } on AppException catch (error) {
      debugPrint('Sign of life not sent: ${error.type.name}');
    }
  }

  // The connection between the devices -----------------------------------------

  void _listen(_Session session) {
    final link = session.link = _calls.link(session.id);
    session.watch(link.signals, (signal) {
      // One after the other: each step waits for the one before.
      session.work = session.work.then((_) async {
        if (!_isCurrent(session)) return;
        try {
          await _signal(session, signal);
        } on Object catch (error) {
          // A broken signal must not end a call. The next offer repairs it.
          debugPrint('Call signal ignored: ${error.runtimeType}');
        }
      });
    });
  }

  Future<void> _signal(_Session session, CallSignal signal) async {
    final isCaller = state!.isCaller;
    final number = (signal['n'] as num? ?? 0).toInt();
    switch (signal['kind']) {
      case 'ready' when isCaller:
        if (state!.phase == CallPhase.calling) _accepted(session);
        await _offer(session);
      case 'offer' when !isCaller:
        session.asking?.cancel();
        if (number < session.number) return;
        if (number > session.number) {
          session.local.clear();
          final answer = await session.peer.answerOffer(
            signal['sdp'] as String,
          );
          session
            ..number = number
            ..description = answer;
          await session.applyWaiting();
        }
        await session.addAll(number, signal['ice']);
        session.sendDescription('answer');
        _sendMedia(session);
      case 'answer' when isCaller:
        if (number != session.number) return;
        if (!session.isAnswered) {
          await session.peer.acceptAnswer(signal['sdp'] as String);
          session.isAnswered = true;
          await session.applyWaiting();
        }
        await session.addAll(number, signal['ice']);
        _sendMedia(session);
      case 'ice':
        await session.addAll(number, signal['ice']);
      case 'media':
        if (!_isCurrent(session)) return;
        state = state!.copyWith(
          isPeerMicOn: signal['mic'] != false,
          isPeerCameraOn: signal['camera'] == true,
        );
    }
  }

  /// The first offer, the same one again while it is unanswered, or a new one
  /// after the connection broke.
  Future<void> _offer(_Session session) async {
    if (session.number > 0 && !session.isAnswered) {
      session.sendDescription('offer');
      return;
    }
    final last = session.offeredAt;
    if (last != null &&
        (state!.phase == CallPhase.connected ||
            DateTime.now().difference(last) < _restartPause)) {
      return;
    }
    session
      ..offeredAt = DateTime.now()
      ..isAnswered = false
      ..local.clear()
      ..number += 1;
    session.description = await session.peer.createOffer(restart: last != null);
    if (_isCurrent(session)) session.sendDescription('offer');
  }

  void _connection(_Session session, PeerConnection event) {
    if (!_isCurrent(session)) return;
    final call = state!;
    if (event == PeerConnection.connected) {
      session
        ..deadline?.cancel()
        ..asking?.cancel();
      state = call.copyWith(
        phase: CallPhase.connected,
        connectedAt: call.connectedAt ?? DateTime.now(),
      );
      unawaited(_applySpeaker(session, on: call.isSpeakerOn));
      _sendMedia(session);
      return;
    }
    if (call.phase == CallPhase.connected) {
      state = call.copyWith(phase: CallPhase.reconnecting);
      session.deadline = Timer(
        connectTime,
        () => _giveUp(session, 'The connection was lost'),
      );
    } else if (call.phase != CallPhase.reconnecting &&
        event != PeerConnection.failed) {
      return;
    }
    // A short gap often heals by itself. After that, look for a new way.
    final wait = event == PeerConnection.failed
        ? Duration.zero
        : const Duration(seconds: 3);
    session.asking?.cancel();
    if (call.isCaller) {
      session.asking = Timer(wait, () => _repair(session));
    } else {
      session.askForOffer(_retry, wait);
    }
  }

  void _repair(_Session session) {
    void attempt() {
      session.work = session.work.then((_) async {
        if (!_isCurrent(session) || state!.phase == CallPhase.connected) return;
        try {
          await _offer(session);
        } on Object catch (error) {
          debugPrint('No new offer: ${error.runtimeType}');
        }
      });
    }

    attempt();
    session.asking = Timer.periodic(_retry, (_) => attempt());
  }

  // Controls -------------------------------------------------------------------

  bool get hasCamera => _session?.peer.hasCamera ?? false;

  /// The own picture, or that of the other person.
  Widget view({required bool local, bool mirror = false}) =>
      _session?.peer.view(local: local, mirror: mirror) ??
      const SizedBox.shrink();

  void toggleMicrophone() {
    final call = state;
    final session = _session;
    if (call == null || session == null) return;
    state = call.copyWith(isMicOn: !call.isMicOn);
    session.peer.setMicrophone(on: !call.isMicOn);
    _sendMedia(session);
  }

  void toggleCamera() {
    final call = state;
    final session = _session;
    if (call == null || session == null || !session.peer.hasCamera) return;
    state = call.copyWith(isCameraOn: !call.isCameraOn);
    session.peer.setCamera(on: !call.isCameraOn);
    _sendMedia(session);
  }

  Future<void> flipCamera() async {
    final call = state;
    final session = _session;
    if (call == null || session == null || session.isFlipping) return;
    session.isFlipping = true;
    try {
      await session.peer.flipCamera(front: !call.isFrontCamera);
      if (!_isCurrent(session)) return;
      state = state!.copyWith(isFrontCamera: !call.isFrontCamera);
      session.peer.setCamera(on: state!.isCameraOn);
    } on Object catch (error) {
      debugPrint('Camera not switched: ${error.runtimeType}');
    } finally {
      session.isFlipping = false;
    }
  }

  void toggleSpeaker() {
    final call = state;
    final session = _session;
    if (call == null || session == null) return;
    state = call.copyWith(isSpeakerOn: !call.isSpeakerOn);
    unawaited(_applySpeaker(session, on: !call.isSpeakerOn));
  }

  Future<void> _applySpeaker(_Session session, {required bool on}) async {
    try {
      await session.peer.setSpeaker(on: on);
    } on Object catch (error) {
      debugPrint('Speaker not switched: ${error.runtimeType}');
    }
  }

  void _sendMedia(_Session session) {
    final call = state;
    if (call == null || !_isCurrent(session)) return;
    session.link?.send({
      'kind': 'media',
      'mic': call.isMicOn,
      'camera': call.isCameraOn,
    });
  }
}

/// Everything that belongs to one call and is released with it.
class _Session {
  _Session(this.id, this.peer);

  final String id;
  final CallPeer peer;
  final List<StreamSubscription<Object?>> _streams = [];
  CallLink? link;
  Timer? deadline;
  Timer? signs;
  Timer? asking;
  Timer? _flush;
  Future<void> work = Future.value();

  /// Whether the server may know about it.
  bool isPlaced = false;
  bool isFlipping = false;

  /// The current offer: its number, this device's side of it, and the ways to
  /// reach this device that were found for it.
  int number = 0;
  String? description;
  bool isAnswered = false;
  DateTime? offeredAt;
  final List<Map<String, dynamic>> local = [];
  final List<Map<String, dynamic>> _unsent = [];
  final List<(int, Map<String, dynamic>)> _waiting = [];

  void watch<T>(Stream<T> stream, void Function(T) onEvent) =>
      _streams.add(stream.listen(onEvent));

  void askForOffer(Duration every, Duration first) {
    void ask() => link?.send({'kind': 'ready'});
    asking?.cancel();
    asking = Timer(first, () {
      ask();
      asking = Timer.periodic(every, (_) => ask());
    });
  }

  /// Collects for a moment, because many arrive at once.
  void found(Map<String, dynamic> candidate) {
    local.add(candidate);
    _unsent.add(candidate);
    _flush ??= Timer(const Duration(milliseconds: 150), () {
      _flush = null;
      link?.send({
        'kind': 'ice',
        'n': number,
        'ice': [..._unsent],
      });
      _unsent.clear();
    });
  }

  void sendDescription(String kind) => link?.send({
    'kind': kind,
    'n': number,
    'sdp': description,
    'ice': [...local],
  });

  bool get _canApply => link != null && description != null && _hasRemote;
  bool get _hasRemote => isAnswered || offeredAt == null;

  Future<void> addAll(int forNumber, Object? candidates) async {
    if (candidates is! List || forNumber < number) return;
    for (final item in candidates.whereType<Map<dynamic, dynamic>>()) {
      final candidate = Map<String, dynamic>.from(item);
      if (forNumber > number || !_canApply) {
        _waiting.add((forNumber, candidate));
      } else {
        await _add(candidate);
      }
    }
  }

  Future<void> applyWaiting() async {
    final ready = [
      for (final (n, candidate) in _waiting)
        if (n == number) candidate,
    ];
    _waiting.removeWhere((item) => item.$1 <= number);
    for (final candidate in ready) {
      await _add(candidate);
    }
  }

  /// One unusable way is no reason to give up the others.
  Future<void> _add(Map<String, dynamic> candidate) async {
    try {
      await peer.addCandidate(candidate);
    } on Object catch (error) {
      debugPrint('Candidate ignored: ${error.runtimeType}');
    }
  }

  Future<void> close() async {
    for (final timer in [deadline, signs, asking, _flush]) {
      timer?.cancel();
    }
    for (final stream in _streams) {
      unawaited(stream.cancel());
    }
    await Future.wait([peer.close(), ?link?.close()]);
  }
}
