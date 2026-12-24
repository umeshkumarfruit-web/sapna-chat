import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:sapna_chat/core/errors/app_exceptions.dart';
import 'package:sapna_chat/features/calls/data/call_repository.dart';
import 'package:sapna_chat/features/calls/services/call_peer.dart';
import 'package:sapna_chat/features/calls/services/call_ringer.dart';
import 'package:sapna_chat/models/call_model.dart';

import 'fake_people.dart';

class _Row {
  _Row(this.id, this.caller, this.callee, this.type, this.status, this.at);

  final String id;
  final String caller;
  final String callee;
  final CallType type;
  CallStatus status;
  final DateTime at;
  Duration length = Duration.zero;
  final Set<String> hiddenFor = {};

  bool get isLive =>
      status == CallStatus.ringing || status == CallStatus.active;
  bool has(String user) => caller == user || callee == user;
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
  final Map<String, List<FakeCallPeer>> peers = {};

  /// Signals are lost while this is true.
  bool isLossy = false;

  /// Makes the next requests fail.
  AppErrorType? failure;

  /// How long the server takes to hand out relays.
  Duration relayDelay = const Duration(milliseconds: 20);

  /// Lets nobody use a microphone.
  bool isMicrophoneBlocked = false;

  List<CallStatus> get statuses => [for (final row in _rows) row.status];

  CallRepository of(String me) => _Repository(this, me);

  CallPeer Function() devices(String me) => () {
    final peer = FakeCallPeer(this);
    peers.putIfAbsent(me, () => []).add(peer);
    return peer;
  };

  CallModel _view(_Row row, String me) {
    final peer = row.caller == me ? row.callee : row.caller;
    return CallModel(
      id: row.id,
      peer: people.users[peer]!,
      type: row.type,
      isCaller: row.caller == me,
      status: row.status,
      startedAt: row.at,
      duration: row.length,
      canCall: _areFriends(me, peer),
    );
  }

  bool _areFriends(String a, String b) =>
      people.friendships.any((f) => {f.$1, f.$2}.containsAll([a, b]));

  void _tell(_Row row) {
    _channels[row.caller]?.add(row.id);
    _channels[row.callee]?.add(row.id);
  }

  _Row _find(String id, String me) => _rows.firstWhere(
    (row) => row.id == id && row.has(me),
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
    await Future<void>.delayed(const Duration(milliseconds: 20));
    final failure = server.failure;
    if (failure != null) throw AppException(failure);
    return body();
  }

  @override
  Future<List<CallModel>> fetchAll({DateTime? before}) => _reply(
    () => [
      for (final row in server._rows)
        if (row.has(me) &&
            !row.isLive &&
            !row.hiddenFor.contains(me) &&
            (before == null || row.at.isBefore(before)))
          server._view(row, me),
    ]..sort((a, b) => b.startedAt.compareTo(a.startedAt)),
  );

  @override
  Future<CallModel?> fetch(String callId) => _reply(() {
    final row = server._rows
        .where((row) => row.id == callId && row.has(me))
        .firstOrNull;
    return row == null ? null : server._view(row, me);
  });

  @override
  Future<CallModel?> ringing() => _reply(() {
    final row = server._rows
        .where((r) => r.callee == me && r.status == CallStatus.ringing)
        .firstOrNull;
    return row == null ? null : server._view(row, me);
  });

  @override
  Future<CallModel> start(String callId, String userId, CallType type) =>
      _reply(() {
        if (!server._areFriends(me, userId)) {
          throw const AppException(AppErrorType.callingUnavailable);
        }
        if (server._rows.any((row) => row.isLive && row.has(me))) {
          throw const AppException(AppErrorType.alreadyCalling);
        }
        final isBusy = server._rows.any((row) => row.isLive && row.has(userId));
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
    if (row.callee != me || row.status != CallStatus.ringing) {
      throw const AppException(AppErrorType.callUnavailable);
    }
    row.status = CallStatus.active;
    server._tell(row);
    return server._view(row, me);
  });

  @override
  Future<CallModel> end(String callId) => _reply(() {
    final row = server._find(callId, me);
    if (row.isLive) {
      row.status = row.status == CallStatus.active
          ? CallStatus.ended
          : row.callee == me
          ? CallStatus.declined
          : CallStatus.missed;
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
      (row) => row.id == callId && row.has(me) && row.isLive,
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
  FakeCallLink(this.server, this.callId, this.me);

  final FakeCalls server;
  final String callId;
  final String me;
  final _signals = StreamController<CallSignal>();

  @override
  Stream<CallSignal> get signals => _signals.stream;

  @override
  bool send(CallSignal signal) {
    if (server.isLossy) return true;
    for (final MapEntry(:key, :value) in server._links.entries) {
      if (key.startsWith('$callId/') && value.me != me) {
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

/// A device that is connected as soon as both descriptions and one way to reach
/// the other side are known, like a real one.
class FakeCallPeer implements CallPeer {
  FakeCallPeer(this.server);

  final FakeCalls server;
  final _connection = StreamController<PeerConnection>.broadcast();
  final _candidates = StreamController<Map<String, dynamic>>.broadcast();
  List<Map<String, dynamic>> relays = const [];
  int offers = 0;
  int restarts = 0;
  bool isMicOn = true;
  bool isSpeakerOn = false;
  bool isClosed = false;
  bool _hasLocal = false;
  bool _hasRemote = false;
  bool _hasVideo = false;

  void report(PeerConnection event) => _connection.add(event);

  @override
  Stream<PeerConnection> get connection => _connection.stream;
  @override
  Stream<Map<String, dynamic>> get candidates => _candidates.stream;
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
  Future<void> connect({List<Map<String, dynamic>> relays = const []}) async =>
      this.relays = relays;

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
  void setMicrophone({required bool on}) => isMicOn = on;
  @override
  void setCamera({required bool on}) {}
  @override
  Future<void> flipCamera({required bool front}) async {}
  @override
  Future<void> setSpeaker({required bool on}) async => isSpeakerOn = on;

  @override
  Widget view({required bool local, bool mirror = false}) =>
      Text(local ? 'my picture' : 'their picture');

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
