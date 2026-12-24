import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:sapna_chat/core/errors/app_exceptions.dart';
import 'package:sapna_chat/features/calls/data/call_repository.dart';
import 'package:sapna_chat/features/calls/services/call_peer.dart';
import 'package:sapna_chat/features/calls/services/call_ringer.dart';
import 'package:sapna_chat/models/call_model.dart';

import 'fake_people.dart';

class _Seat {
  _Seat(this.user, this.position, this.invitedBy, this.status, {this.joinedAt});

  final String user;
  final int position;
  String? invitedBy;
  CallStatus status;
  String? joinedAt;

  bool get isLive =>
      status == CallStatus.ringing || status == CallStatus.active;
}

class _Row {
  _Row(this.id, String caller, String callee, this.type, this.status, this.at) {
    seats
      ..add(_Seat(caller, 0, null, CallStatus.active, joinedAt: 'start'))
      ..add(_Seat(callee, 1, caller, CallStatus.ringing));
    if (!isLive) {
      seats[0].status = CallStatus.ended;
      seats[1].status = status == CallStatus.ended ? status : CallStatus.missed;
    }
  }

  final String id;
  final CallType type;
  CallStatus status;
  final DateTime at;
  Duration length = Duration.zero;
  final List<_Seat> seats = [];
  final Set<String> hiddenFor = {};

  bool get isLive =>
      status == CallStatus.ringing || status == CallStatus.active;
  _Seat? seat(String user) => seats.where((s) => s.user == user).firstOrNull;
  bool isLiveFor(String user) => seat(user)?.isLive ?? false;

  /// Over when nobody is left to talk to.
  void settle() {
    final talking = seats.where((s) => s.status == CallStatus.active).length;
    if (talking > 1 ||
        talking == 1 && seats.where((s) => s.isLive).length > 1) {
      return;
    }
    status = status == CallStatus.active
        ? CallStatus.ended
        : seats.any((s) => s.status == CallStatus.declined)
        ? CallStatus.declined
        : CallStatus.missed;
    for (final seat in seats.where((s) => s.isLive)) {
      seat.status = seat.status == CallStatus.active
          ? CallStatus.ended
          : CallStatus.missed;
    }
  }
}

/// The call part of the small server in memory, with the rules of the database
/// functions. `supabase/tests` checks the real ones.
class FakeCalls {
  FakeCalls(this.people);

  factory FakeCalls.sample(FakePeople people) {
    final now = DateTime.now();
    final calls = FakeCalls(people);
    calls._rows.addAll([
      _Row(
        'k1',
        'p-naina',
        'u1',
        CallType.audio,
        CallStatus.missed,
        now.subtract(const Duration(hours: 1)),
      ),
      _Row(
        'k2',
        'u1',
        'p-naina',
        CallType.video,
        CallStatus.ended,
        now.subtract(const Duration(hours: 3)),
      )..length = const Duration(minutes: 5),
    ]);
    return calls;
  }

  final FakePeople people;
  final List<_Row> _rows = [];
  final Map<String, StreamController<String?>> _channels = {};
  final Map<String, FakeCallLink> _links = {};

  /// The devices of each person, newest last.
  final Map<String, List<FakeCallDevice>> peers = {};
  int _joins = 0;

  /// Signals are lost while this is true.
  bool isLossy = false;

  /// Makes the next requests fail.
  AppErrorType? failure;

  /// How long the server takes to hand out relays.
  Duration relayDelay = const Duration(milliseconds: 20);

  /// How long a channel takes to open. Signals sent earlier are lost.
  Duration linkDelay = Duration.zero;

  /// How long every request takes.
  Duration delay = const Duration(milliseconds: 20);

  /// Lets nobody use a microphone.
  bool isMicrophoneBlocked = false;

  String get lastId => _rows.last.id;
  List<CallStatus> get statuses => [for (final row in _rows) row.status];

  CallRepository of(String me) => _Repository(this, me);

  CallDevice Function() devices(String me) => () {
    final peer = FakeCallDevice(this);
    peers.putIfAbsent(me, () => []).add(peer);
    return peer;
  };

  CallModel _view(_Row row, String me) {
    final mine = row.seat(me)!;
    final peer = mine.invitedBy ?? row.seats[1].user;
    return CallModel(
      id: row.id,
      peer: people.users[peer]!,
      type: row.type,
      isCaller: mine.position == 0,
      status: mine.isLive
          ? mine.status == CallStatus.ringing
                ? mine.status
                : row.status
          : mine.position == 0 && !row.isLive || row.status == CallStatus.busy
          ? row.status
          : mine.status,
      startedAt: row.at,
      duration: row.length,
      canCall: _areFriends(me, peer),
      position: mine.position,
      joinedAt: mine.joinedAt,
      members: [
        for (final seat in row.seats)
          if (seat.user != me)
            CallMember(
              user: people.users[seat.user]!,
              status: seat.status,
              position: seat.position,
              joinedAt: seat.joinedAt,
            ),
      ],
    );
  }

  bool _areFriends(String a, String b) =>
      people.friendships.any((f) => {f.$1, f.$2}.containsAll([a, b]));

  void _tell(_Row row) {
    for (final seat in row.seats) {
      _channels[seat.user]?.add(row.id);
    }
  }

  _Row _find(String id, String me) => _rows.firstWhere(
    (row) => row.id == id && row.seat(me) != null,
    orElse: () => throw const AppException(AppErrorType.callUnavailable),
  );

  /// Pretends that [caller] rings [callee] from another phone.
  Future<void> ring(String caller, String callee, CallType type) =>
      of(caller).start('ring-${_rows.length}', callee, type);
}

class _Repository implements CallRepository {
  _Repository(this.server, this.me);

  final FakeCalls server;
  final String me;

  Future<T> _reply<T>(T Function() body) async {
    await Future<void>.delayed(server.delay);
    final failure = server.failure;
    if (failure != null) throw AppException(failure);
    return body();
  }

  @override
  Future<List<CallModel>> fetchAll({DateTime? before}) => _reply(
    () => [
      for (final row in server._rows)
        if (row.seat(me) != null &&
            !row.isLiveFor(me) &&
            !row.hiddenFor.contains(me) &&
            (before == null || row.at.isBefore(before)))
          server._view(row, me),
    ]..sort((a, b) => b.startedAt.compareTo(a.startedAt)),
  );

  @override
  Future<CallModel?> fetch(String callId) => _reply(() {
    final row = server._rows
        .where((row) => row.id == callId && row.seat(me) != null)
        .firstOrNull;
    return row == null ? null : server._view(row, me);
  });

  @override
  Future<CallModel?> ringing() => _reply(() {
    final row = server._rows
        .where((r) => r.seat(me)?.status == CallStatus.ringing)
        .firstOrNull;
    return row == null ? null : server._view(row, me);
  });

  @override
  Future<CallModel> start(String callId, String userId, CallType type) =>
      _reply(() {
        if (!server._areFriends(me, userId)) {
          throw const AppException(AppErrorType.callingUnavailable);
        }
        if (server._rows.any((row) => row.isLiveFor(me))) {
          throw const AppException(AppErrorType.alreadyCalling);
        }
        final isBusy = server._rows.any((row) => row.isLiveFor(userId));
        final row = _Row(
          callId,
          me,
          userId,
          type,
          isBusy ? CallStatus.busy : CallStatus.ringing,
          DateTime.now(),
        );
        server._rows.add(row);
        server._tell(row);
        return server._view(row, me);
      });

  @override
  Future<CallModel> accept(String callId) => _reply(() {
    final row = server._find(callId, me);
    final mine = row.seat(me)!;
    if (mine.status != CallStatus.ringing) {
      throw const AppException(AppErrorType.callUnavailable);
    }
    mine
      ..status = CallStatus.active
      ..joinedAt = 'join ${++server._joins}';
    row.status = CallStatus.active;
    server._tell(row);
    return server._view(row, me);
  });

  @override
  Future<CallModel> invite(String callId, String userId) => _reply(() {
    final row = server._find(callId, me);
    if (!server._areFriends(me, userId)) {
      throw const AppException(AppErrorType.callingUnavailable);
    }
    if (row.seats.where((seat) => seat.isLive).length >= 4) {
      throw const AppException(AppErrorType.callFull);
    }
    if (server._rows.any((row) => row.isLiveFor(userId))) {
      throw const AppException(AppErrorType.personBusy);
    }
    final seat = row.seat(userId);
    if (seat == null) {
      row.seats.add(_Seat(userId, row.seats.length, me, CallStatus.ringing));
    } else {
      seat
        ..status = CallStatus.ringing
        ..invitedBy = me;
    }
    server._tell(row);
    return server._view(row, me);
  });

  @override
  Future<CallModel> end(String callId) => _reply(() {
    final row = server._find(callId, me);
    final mine = row.seat(me)!;
    if (mine.isLive) {
      mine.status = mine.status == CallStatus.active
          ? CallStatus.ended
          : CallStatus.declined;
      row.settle();
      server._tell(row);
    }
    return server._view(row, me);
  });

  @override
  Future<CallModel> keepAlive(String callId) =>
      _reply(() => server._view(server._find(callId, me), me));

  @override
  Future<void> clear() => _reply(() {
    for (final row in server._rows) {
      if (!row.isLive) row.hiddenFor.add(me);
    }
  });

  @override
  Future<List<Map<String, dynamic>>> relays(String callId) async {
    // Like the real function: only for a call that is known and not over.
    final isLive = server._rows.any(
      (row) => row.id == callId && row.isLiveFor(me),
    );
    await Future<void>.delayed(server.relayDelay);
    return [
      if (isLive) {'urls': 'turn:relay.test', 'username': me},
    ];
  }

  @override
  Stream<String?> changes(String userId) {
    late final StreamController<String?> channel;
    channel = StreamController<String?>(
      onListen: () => channel.add(null),
      onCancel: () => server._channels.remove(userId),
    );
    server._channels[userId] = channel;
    return channel.stream;
  }

  @override
  CallLink link(String callId) =>
      server._links['$callId/$me'] = FakeCallLink(server, callId, me);
}

class FakeCallLink implements CallLink {
  FakeCallLink(this.server, this.callId, this.me) {
    if (server.linkDelay == Duration.zero) return;
    _isOpen = false;
    Timer(server.linkDelay, () => _isOpen = true);
  }

  bool _isOpen = true;

  final FakeCalls server;
  final String callId;
  final String me;
  final _signals = StreamController<CallSignal>();

  @override
  Stream<CallSignal> get signals => _signals.stream;

  @override
  bool send(CallSignal signal, {bool isGroup = false}) {
    if (!_isOpen) return false;
    if (server.isLossy) return true;
    for (final MapEntry(:key, :value) in server._links.entries) {
      if (key.startsWith('$callId/') && value.me != me && value._isOpen) {
        value._signals.add(signal);
      }
    }
    return true;
  }

  @override
  Future<void> close() async {
    server._links.remove('$callId/$me');
    unawaited(_signals.close());
  }
}

class FakeCallDevice implements CallDevice {
  FakeCallDevice(this.server);

  final FakeCalls server;
  final List<FakeCallPeer> peers = [];
  List<Map<String, dynamic>> relays = const [];
  bool isMicOn = true;
  bool isSpeakerOn = false;

  /// Null while the screen is private. Stops the sharing like Android does.
  VoidCallback? endSharing;
  bool refusesSharing = false;
  bool isClosed = false;
  bool _hasVideo = false;

  int get offers => peers.last.offers;
  int get restarts => peers.last.restarts;
  void report(PeerConnection event) => peers.last.report(event);

  @override
  bool get hasCamera => _hasVideo;

  @override
  Future<void> openMedia({required bool video}) async {
    if (server.isMicrophoneBlocked) {
      throw const AppException(AppErrorType.microphoneUnavailable);
    }
    _hasVideo = video;
  }

  @override
  Future<CallPeer> connect({
    List<Map<String, dynamic>> relays = const [],
  }) async {
    this.relays = relays;
    final peer = FakeCallPeer();
    peers.add(peer);
    return peer;
  }

  @override
  void setMicrophone({required bool on}) => isMicOn = on;
  @override
  void setCamera({required bool on}) {}
  @override
  Future<void> flipCamera({required bool front}) async {}
  @override
  Future<void> setSpeaker({required bool on}) async => isSpeakerOn = on;

  @override
  void Function({required bool isConnected})? onHeadset;
  @override
  Future<bool> shareScreen({required VoidCallback onEnded}) async {
    if (refusesSharing) return false;
    endSharing = onEnded;
    return true;
  }

  @override
  Future<void> stopSharing() async => endSharing = null;
  @override
  Widget view({bool mirror = false}) => const Text('my picture');
  @override
  Future<void> close() async => isClosed = true;
}

/// Connected as soon as both descriptions and one way to reach the other side
/// are known, like a real one.
class FakeCallPeer implements CallPeer {
  final _connection = StreamController<PeerConnection>.broadcast();
  final _candidates = StreamController<Map<String, dynamic>>.broadcast();
  int offers = 0;
  int restarts = 0;
  bool isClosed = false;
  bool _hasLocal = false;
  bool _hasRemote = false;

  void report(PeerConnection event) => _connection.add(event);

  @override
  Stream<PeerConnection> get connection => _connection.stream;
  @override
  Stream<Map<String, dynamic>> get candidates => _candidates.stream;

  void _described() {
    _hasLocal = true;
    _candidates.add({'candidate': 'way', 'sdpMid': '0', 'sdpMLineIndex': 0});
  }

  @override
  Future<String> createOffer({bool restart = false}) async {
    offers++;
    if (restart) restarts++;
    _hasRemote = false;
    _described();
    return 'offer $offers';
  }

  @override
  Future<String> answerOffer(String sdp) async {
    _hasRemote = true;
    _described();
    return 'answer to $sdp';
  }

  @override
  Future<void> acceptAnswer(String sdp) async {
    if (sdp != 'answer to offer $offers') throw StateError('Wrong answer');
    _hasRemote = true;
  }

  @override
  Future<void> addCandidate(Map<String, dynamic> candidate) async {
    if (!_hasLocal || !_hasRemote) throw StateError('Too early');
    if (!isClosed) report(PeerConnection.connected);
  }

  @override
  Widget view({bool isWhole = false}) =>
      Text(isWhole ? 'their screen' : 'their picture');

  @override
  Future<void> close() async {
    isClosed = true;
    unawaited(_connection.close());
    unawaited(_candidates.close());
  }
}

class FakeRinger implements CallRinger {
  String? sound;

  @override
  void incoming() => sound = 'incoming';
  @override
  void outgoing() => sound = 'outgoing';
  @override
  void stop() => sound = null;
}
