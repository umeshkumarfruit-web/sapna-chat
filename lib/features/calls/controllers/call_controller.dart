import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../core/errors/app_exceptions.dart';
import '../../../models/call_model.dart';
import '../../../models/user_model.dart';
import '../../authentication/providers/auth_provider.dart';
import '../../notifications/call_notifications.dart';
import '../../notifications/push_service.dart';
import '../../settings/providers/user_settings_provider.dart';
import '../data/call_repository.dart';
import '../services/call_peer.dart';
import '../services/call_ringer.dart';
import 'call_connection.dart';

enum CallPhase { incoming, calling, connecting, connected, reconnecting, over }

/// Someone else in the running call.
@immutable
class CallPerson {
  const CallPerson({
    required this.user,
    required this.phase,
    this.isMicOn = true,
    this.isCameraOn = false,
    this.isSharing = false,
  });

  final UserModel user;

  /// `calling` while they have not answered yet.
  final CallPhase phase;
  final bool isMicOn;
  final bool isCameraOn;

  /// Shows their screen in place of the camera.
  final bool isSharing;

  String get name => user.name.isEmpty ? 'Unavailable account' : user.firstName;
}

@immutable
class ActiveCall {
  const ActiveCall({
    required this.id,
    required this.peer,
    required this.type,
    required this.isCaller,
    required this.phase,
    this.people = const [],
    this.isMicOn = true,
    this.isCameraOn = false,
    this.isFrontCamera = true,
    this.isSpeakerOn = false,
    this.hasHeadset = false,
    this.isSharing = false,
    this.connectedAt,
    this.notice,
    this.news,
  });

  /// Including oneself.
  static const int maxPeople = 4;

  final String id;

  /// The other person, or one of them.
  final UserModel peer;
  final CallType type;
  final bool isCaller;
  final CallPhase phase;

  /// Everyone else who is there or rings. Empty before the first answer.
  final List<CallPerson> people;
  final bool isMicOn;
  final bool isCameraOn;
  final bool isFrontCamera;
  final bool isSpeakerOn;

  /// Buds or a headset are connected. They are used unless the speaker is on.
  final bool hasHeadset;

  /// The others see this device's screen.
  final bool isSharing;
  final DateTime? connectedAt;

  /// Why the call ended, or what went wrong.
  final String? notice;

  /// Who left or did not join.
  final String? news;

  bool get isVideo => type == CallType.video;
  bool get isGroup => people.length > 1;
  bool get isPeerMicOn => people.firstOrNull?.isMicOn ?? true;
  bool get isPeerCameraOn => people.firstOrNull?.isCameraOn ?? false;
  bool get isPeerSharing => people.firstOrNull?.isSharing ?? false;
  bool get hasStarted => connectedAt != null && phase != CallPhase.over;
  bool get canInvite => hasStarted && people.length < maxPeople - 1;

  /// While it rings, who rings matters. Later, everyone does.
  String get name => isGroup && phase != CallPhase.incoming
      ? people.map((person) => person.name).join(', ')
      : peer.name.isEmpty
      ? 'Unavailable account'
      : peer.name;

  ActiveCall copyWith({
    UserModel? peer,
    CallPhase? phase,
    List<CallPerson>? people,
    bool? isMicOn,
    bool? isCameraOn,
    bool? isFrontCamera,
    bool? isSpeakerOn,
    bool? hasHeadset,
    bool? isSharing,
    DateTime? connectedAt,
    String? notice,
    String? Function()? news,
  }) => ActiveCall(
    id: id,
    peer: peer ?? this.peer,
    type: type,
    isCaller: isCaller,
    phase: phase ?? this.phase,
    people: people ?? this.people,
    isMicOn: isMicOn ?? this.isMicOn,
    isCameraOn: isCameraOn ?? this.isCameraOn,
    isFrontCamera: isFrontCamera ?? this.isFrontCamera,
    isSpeakerOn: isSpeakerOn ?? this.isSpeakerOn,
    hasHeadset: hasHeadset ?? this.hasHeadset,
    isSharing: isSharing ?? this.isSharing,
    connectedAt: connectedAt ?? this.connectedAt,
    notice: notice ?? this.notice,
    news: news == null ? this.news : news(),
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

/// True from a touch on the notification of a call until the call is on the
/// screen. The app may be above the lock screen then, so it shows nothing else.
final openingCallProvider = NotifierProvider<OpeningCall, bool>(
  OpeningCall.new,
);

class OpeningCall extends Notifier<bool> {
  static const Duration _limit = Duration(seconds: 15);
  Timer? _timer;

  @override
  bool build() {
    ref.onDispose(() => _timer?.cancel());
    return false;
  }

  void start() {
    _timer?.cancel();
    _timer = Timer(_limit, stop);
    state = true;
  }

  void stop() {
    _timer?.cancel();
    state = false;
  }
}

/// The one call of this device, from the first ring to the end. Runs for the
/// whole session, so a call survives moving around in the app.
final callProvider = NotifierProvider<CallController, ActiveCall?>(
  CallController.new,
);

/// The server says who is in the call. This device then keeps one
/// [CallConnection] to each of them.
class CallController extends Notifier<ActiveCall?> {
  static const Duration ringTime = Duration(seconds: 45);
  static const Duration connectTime = Duration(seconds: 35);
  static const Duration _sign = Duration(seconds: 20);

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
    final lifecycle = AppLifecycleListener(onResume: _ringHere);
    ref
      ..onDispose(events.cancel)
      ..onDispose(lifecycle.dispose);
    return null;
  }

  CallRepository get _calls => ref.read(callRepositoryProvider);
  CallRinger get _ringer => ref.read(callRingerProvider);
  PushService get _push => ref.read(pushServiceProvider);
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
      session.last = call;
      // The server gives relays only to a call that it knows.
      _prepare(session);
      await _connect(session);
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
    unawaited(_push.clearCall(session.id));
    session.deadline?.cancel();
    state = call.copyWith(phase: CallPhase.connecting);
    try {
      // At the same time, because the other person is waiting.
      final accepting = _calls.accept(session.id).then((accepted) {
        if (!_isCurrent(session)) return;
        session.last = accepted;
        _accepted(session);
      });
      await Future.wait([accepting, _openMedia(session)]);
      if (_isCurrent(session)) await _connect(session);
    } on Object catch (error) {
      _fail(session, AppException.from(error));
    }
  }

  /// Asks a friend to join.
  Future<void> invite(UserModel user) async {
    final session = _session;
    if (session == null) {
      throw const AppException(AppErrorType.callUnavailable);
    }
    await _update(session, () => _calls.invite(session.id, user.id));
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
    final session = _Session(call.id, ref.read(callDeviceProvider)());
    _session = session;
    session.device.onHeadset = ({required isConnected}) =>
        _headsetChanged(session, isConnected: isConnected);
    state = call;
    return session;
  }

  bool _isCurrent(_Session session) => identical(_session, session);

  Future<void> _openMedia(_Session session) async {
    final call = state!;
    await session.device.openMedia(video: call.isVideo);
    if (!_isCurrent(session)) return;
    state = state!.copyWith(
      isCameraOn: session.device.hasCamera,
      isSpeakerOn: call.isVideo && !state!.hasHeadset,
    );
  }

  /// What takes time but needs no answer yet happens while it rings.
  void _prepare(_Session session) {
    session.relays = _calls.relays(session.id);
    final link = session.link = _calls.link(session.id);
    session.signals = link.signals.listen((signal) => _signal(session, signal));
  }

  Future<void> _connect(_Session session) async {
    session.servers = await session.relays;
    if (!_isCurrent(session)) return;
    session.isReady = true;
    final last = session.last;
    if (last?.status == CallStatus.active) _sync(session, last!);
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
    if (!state!.isCaller) unawaited(_push.clearCall(session.id));
    unawaited(session.close());
    if (notice == null) {
      state = null;
      return;
    }
    state = state!.copyWith(
      phase: CallPhase.over,
      notice: notice,
      isCameraOn: false,
      isSharing: false,
      people: const [],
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
        await _update(session, () => _calls.fetch(session.id));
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

  /// Firebase woke the app. Usually the channel already brought this news.
  void pushed(CallPush push) {
    if (push.isOver) unawaited(_push.clearCall(push.callId));
    unawaited(_changed(push.callId));
  }

  /// Shows a call that was opened from its notification.
  Future<void> open(String callId, {required bool answer}) async {
    final opening = ref.read(openingCallProvider.notifier)..start();
    for (var attempt = 0; _isFree && attempt < 4; attempt++) {
      try {
        final call = await _calls.fetch(callId);
        if (!ref.mounted) return;
        if (call != null && call.status == CallStatus.ringing && _isFree) {
          _ring(call, isAnswered: answer);
        }
        break;
      } on AppException catch (error) {
        // A phone that just woke up may need a moment to get online.
        if (!ref.mounted || !error.isTemporary) break;
        await Future<void>.delayed(const Duration(seconds: 1));
        if (!ref.mounted) return;
      }
    }
    if (!ref.mounted) return;
    unawaited(_push.clearCall(callId));
    // Too late, or it could not be loaded.
    if (_session?.id != callId) return opening.stop();
    if (answer) await accept();
  }

  /// Off the screen, the notification rings instead.
  bool get _isNotificationRinging =>
      _push.ringsCalls &&
      const {
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.detached,
      }.contains(WidgetsBinding.instance.lifecycleState);

  /// Takes over from the notification, if there is one.
  void _ringHere() {
    final call = state;
    if (call == null || call.phase != CallPhase.incoming) return;
    if (_isNotificationRinging) return;
    unawaited(_push.clearCall(call.id));
    if (ref.read(userSettingsProvider).value?.notificationsEnabled ?? true) {
      _ringer.incoming();
    }
  }

  void _ring(CallModel call, {bool isAnswered = false}) {
    final session = _open(
      ActiveCall(
        id: call.id,
        peer: call.peer,
        type: call.type,
        isCaller: false,
        phase: CallPhase.incoming,
        people: [
          for (final member in call.members)
            if (member.status == CallStatus.active)
              CallPerson(user: member.user, phase: CallPhase.connected),
        ],
      ),
    );
    _prepare(session);
    // The caller gives up first. This is for when that news gets lost.
    session.deadline = Timer(
      ringTime + const Duration(seconds: 15),
      () => _finish(session, null),
    );
    if (!isAnswered) _ringHere();
  }

  /// Answers can overtake each other: an older one is ignored.
  Future<void> _update(
    _Session session,
    Future<CallModel?> Function() ask,
  ) async {
    final question = ++session.asked;
    final call = await ask();
    if (call == null || question < session.answered) return;
    session.answered = question;
    _apply(session, call);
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
      if (phase == CallPhase.incoming) return _finish(session, null);
      session.last = call;
      if (session.isReady) _sync(session, call);
    }
  }

  Future<void> _keepAlive(_Session session) async {
    try {
      await _update(session, () => _calls.keepAlive(session.id));
    } on AppException catch (error) {
      debugPrint('Sign of life not sent: ${error.type.name}');
    }
  }

  // The people in the call ------------------------------------------------------

  /// Opens and closes connections until they match what the server says.
  void _sync(_Session session, CallModel call) {
    final before = {for (final p in state!.people) p.user.id: p};
    final news = [
      for (final member in call.members)
        if (!member.isLive && before.containsKey(member.user.id))
          switch (member.status) {
            CallStatus.declined => '${before[member.user.id]!.name} declined',
            CallStatus.missed =>
              '${before[member.user.id]!.name} did not answer',
            _ => '${before[member.user.id]!.name} left the call',
          },
    ];
    final active = {
      for (final member in call.members)
        if (member.status == CallStatus.active) member.user.id: member,
    };
    session.connections.removeWhere((id, connection) {
      final member = active[id];
      final isGone = member == null || connection.tag != _tag(call, member);
      if (isGone) unawaited(connection.close());
      return isGone;
    });
    for (final MapEntry(key: id, value: member) in active.entries) {
      session.connections[id] ??= _openConnection(session, call, member);
    }
    state = state!.copyWith(news: () => news.isEmpty ? null : news.join(', '));
    _show(session);
  }

  static String _tag(CallModel call, CallMember member) =>
      call.position < member.position
      ? '${call.joinedAt}|${member.joinedAt}'
      : '${member.joinedAt}|${call.joinedAt}';

  CallConnection _openConnection(
    _Session session,
    CallModel call,
    CallMember member,
  ) {
    final tag = _tag(call, member);
    final address = {
      'from': ref.read(userIdProvider),
      'to': member.user.id,
      'tag': tag,
    };
    final isGroup = call.position > 1 || member.position > 1;
    late final CallConnection connection;
    return connection = CallConnection(
      tag: tag,
      isOfferer: call.position < member.position,
      peer: session.device.connect(relays: session.servers),
      send: (signal) =>
          session.link?.send({...signal, ...address}, isGroup: isGroup) ??
          false,
      onChanged: () => _show(session),
      onConnected: () {
        if (_isCurrent(session)) _sendMediaTo(connection);
      },
    );
  }

  /// Finds the connection that a signal belongs to.
  void _signal(_Session session, CallSignal signal) {
    final call = session.last;
    if (!_isCurrent(session) || call == null) return;
    final to = signal['to'];
    if (to != null && to != ref.read(userIdProvider)) return;
    // Apps before 5.3 name nobody. They only know the first two people.
    final from =
        signal['from'] ??
        (call.position > 1
            ? null
            : call.members
                  .where((m) => m.position == 1 - call.position)
                  .firstOrNull
                  ?.user
                  .id);
    final tag = signal['tag'];
    final connection = session.connections[from];
    if (connection != null && (tag == null || tag == connection.tag)) {
      connection.receive(signal);
    } else if (signal['kind'] == 'ready' || signal['kind'] == 'offer') {
      // Someone joined, and that news has not arrived here.
      unawaited(_refresh(session));
    }
  }

  Future<void> _refresh(_Session session) async {
    if (session.isRefreshing) return;
    session.isRefreshing = true;
    try {
      await _update(session, () => _calls.fetch(session.id));
    } on AppException catch (error) {
      debugPrint('Call news not loaded: ${error.type.name}');
    } finally {
      session.isRefreshing = false;
    }
  }

  /// Brings the state in line with the connections.
  void _show(_Session session) {
    final last = session.last;
    if (!_isCurrent(session) || last == null) return;
    final people = [
      for (final member in last.members)
        if (member.isLive) _person(member, session.connections[member.user.id]),
    ];
    final before = state!;
    var phase = before.phase;
    if (people.any((person) => person.phase == CallPhase.connected)) {
      session.stopDeadline();
      phase = CallPhase.connected;
    } else if (session.connections.isEmpty) {
      // Only people who still ring. The server ends the call if nobody comes.
      session.stopDeadline();
      phase = CallPhase.connecting;
    } else {
      if (phase == CallPhase.connected) phase = CallPhase.reconnecting;
      session.deadline ??= Timer(
        connectTime,
        () => _giveUp(
          session,
          before.connectedAt == null ? _noPath : 'The connection was lost',
        ),
      );
    }
    final isPeerHere = people.any((p) => p.user.id == before.peer.id);
    state = before.copyWith(
      peer: isPeerHere ? null : people.firstOrNull?.user,
      phase: phase,
      people: people,
      connectedAt:
          before.connectedAt ??
          (phase == CallPhase.connected ? DateTime.now() : null),
    );
    if (phase == CallPhase.connected && before.phase != CallPhase.connected) {
      unawaited(_applySpeaker(session, on: before.isSpeakerOn));
    }
  }

  static CallPerson _person(CallMember member, CallConnection? connection) =>
      CallPerson(
        user: member.user,
        phase: member.status == CallStatus.ringing
            ? CallPhase.calling
            : switch (connection?.state) {
                LinkState.connected => CallPhase.connected,
                LinkState.reconnecting => CallPhase.reconnecting,
                _ => CallPhase.connecting,
              },
        isMicOn: connection?.isMicOn ?? true,
        isCameraOn: connection?.isCameraOn ?? false,
        isSharing: connection?.isSharing ?? false,
      );

  // Controls -------------------------------------------------------------------

  bool get hasCamera => _session?.device.hasCamera ?? false;

  Widget ownView({bool mirror = false}) =>
      _session?.device.view(mirror: mirror) ?? const SizedBox.shrink();

  /// A screen is shown whole, because its edges matter.
  Widget viewOf(UserModel user) {
    final connection = _session?.connections[user.id];
    return connection?.peer?.view(isWhole: connection.isSharing) ??
        const SizedBox.shrink();
  }

  void toggleMicrophone() {
    final call = state;
    final session = _session;
    if (call == null || session == null) return;
    state = call.copyWith(isMicOn: !call.isMicOn);
    session.device.setMicrophone(on: !call.isMicOn);
    _sendMedia(session);
  }

  void toggleCamera() {
    final call = state;
    final session = _session;
    if (call == null || session == null || !session.device.hasCamera) return;
    state = call.copyWith(isCameraOn: !call.isCameraOn);
    session.device.setCamera(on: !call.isCameraOn);
    _sendMedia(session);
  }

  Future<void> flipCamera() async {
    final call = state;
    final session = _session;
    if (call == null || session == null || session.isFlipping) return;
    session.isFlipping = true;
    try {
      await session.device.flipCamera(front: !call.isFrontCamera);
      if (!_isCurrent(session)) return;
      state = state!.copyWith(isFrontCamera: !call.isFrontCamera);
      session.device.setCamera(on: state!.isCameraOn);
    } on Object catch (error) {
      debugPrint('Camera not switched: ${error.runtimeType}');
    } finally {
      session.isFlipping = false;
    }
  }

  Future<void> toggleSharing() async {
    final call = state;
    final session = _session;
    if (call == null || session == null || session.isSwitchingScreen) return;
    session.isSwitchingScreen = true;
    try {
      final isSharing =
          !call.isSharing &&
          await session.device.shareScreen(
            onEnded: () => unawaited(_stopSharing(session)),
          );
      if (call.isSharing) {
        await _stopSharing(session);
      } else if (isSharing && _isCurrent(session)) {
        state = state!.copyWith(isSharing: true);
        _sendMedia(session);
      }
    } on Object catch (error) {
      debugPrint('Screen not shared: ${error.runtimeType}');
      await session.device.stopSharing();
      if (!_isCurrent(session)) return;
      state = state!.copyWith(news: () => null);
      state = state!.copyWith(news: () => 'Your screen could not be shared');
    } finally {
      session.isSwitchingScreen = false;
    }
  }

  Future<void> _stopSharing(_Session session) async {
    if (_isCurrent(session)) state = state!.copyWith(isSharing: false);
    _sendMedia(session);
    await session.device.stopSharing();
  }

  void toggleSpeaker() {
    final call = state;
    final session = _session;
    if (call == null || session == null) return;
    state = call.copyWith(isSpeakerOn: !call.isSpeakerOn);
    unawaited(_applySpeaker(session, on: !call.isSpeakerOn));
  }

  /// Buds that are put in take over the sound. Without them, a video call goes
  /// back to the speaker.
  void _headsetChanged(_Session session, {required bool isConnected}) {
    if (!_isCurrent(session)) return;
    final isSpeakerOn = state!.isVideo && !isConnected;
    state = state!.copyWith(hasHeadset: isConnected, isSpeakerOn: isSpeakerOn);
    unawaited(_applySpeaker(session, on: isSpeakerOn));
  }

  Future<void> _applySpeaker(_Session session, {required bool on}) async {
    try {
      await session.device.setSpeaker(on: on);
    } on Object catch (error) {
      debugPrint('Speaker not switched: ${error.runtimeType}');
    }
  }

  void _sendMedia(_Session session) {
    if (_isCurrent(session)) session.connections.values.forEach(_sendMediaTo);
  }

  void _sendMediaTo(CallConnection connection) => connection.sendMedia(
    mic: state!.isMicOn,
    camera: state!.isCameraOn,
    screen: state!.isSharing,
  );
}

/// Everything that belongs to one call and is released with it.
class _Session {
  _Session(this.id, this.device);

  final String id;
  final CallDevice device;
  late Future<List<Map<String, dynamic>>> relays;
  List<Map<String, dynamic>> servers = const [];
  CallLink? link;
  StreamSubscription<CallSignal>? signals;

  /// One for each other person who is in the call, by user id.
  final Map<String, CallConnection> connections = {};

  /// What the server said last.
  CallModel? last;
  int asked = 0;
  int answered = 0;
  bool isRefreshing = false;
  Timer? deadline;
  Timer? signs;

  /// Whether the server may know about it.
  bool isPlaced = false;

  /// Whether connections can be opened.
  bool isReady = false;
  bool isFlipping = false;
  bool isSwitchingScreen = false;

  void stopDeadline() {
    deadline?.cancel();
    deadline = null;
  }

  Future<void> close() async {
    deadline?.cancel();
    signs?.cancel();
    unawaited(signals?.cancel());
    await Future.wait([
      for (final connection in connections.values) connection.close(),
      device.close(),
      ?link?.close(),
    ]);
  }
}
