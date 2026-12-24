import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/call_repository.dart';
import '../services/call_peer.dart';

enum LinkState { connecting, connected, reconnecting }

/// The connection to one other person in a call.
///
/// One side offers, the other says "ready" until an offer arrives and then
/// answers. Each offer has a number, so late or repeated signals do no harm.
/// After an interruption the offering side makes a new offer.
class CallConnection {
  CallConnection({
    required this.tag,
    required this.isOfferer,
    required Future<CallPeer> peer,
    required this._send,
    required this.onChanged,
    required this.onConnected,
  }) {
    _work = _open(peer);
  }

  static const Duration _retry = Duration(seconds: 1);

  /// While the channel is still opening.
  static const Duration _soon = Duration(milliseconds: 150);
  static const Duration _restartPause = Duration(seconds: 8);

  /// Differs each time one of the two joins, so signals meant for an earlier
  /// connection are recognised.
  final String tag;
  final bool isOfferer;
  final bool Function(CallSignal signal) _send;
  final VoidCallback onChanged;
  final VoidCallback onConnected;

  LinkState state = LinkState.connecting;
  bool isMicOn = true;
  bool isCameraOn = false;
  bool isSharing = false;

  /// Null until the device is ready.
  CallPeer? peer;

  late Future<void> _work;
  final List<StreamSubscription<Object?>> _streams = [];
  Timer? _asking;
  Timer? _flush;
  bool _isClosed = false;

  /// The current offer: its number, this device's side of it, and the ways to
  /// reach this device that were found for it.
  int _number = 0;
  String? _description;
  bool _isAnswered = false;
  DateTime? _offeredAt;
  final List<Map<String, dynamic>> _local = [];
  final List<Map<String, dynamic>> _unsent = [];
  final List<(int, Map<String, dynamic>)> _waiting = [];

  Future<void> _open(Future<CallPeer> opening) async {
    try {
      final opened = await opening;
      if (_isClosed) return await opened.close();
      peer = opened;
      _streams
        ..add(opened.connection.listen(_connection))
        ..add(opened.candidates.listen(_found));
      // The other side may be waiting already. If not, it asks.
      isOfferer ? _enqueue(_offer) : _askForOffer(Duration.zero);
    } on Object catch (error) {
      debugPrint('No connection prepared: ${error.runtimeType}');
    }
  }

  /// One after the other: each step waits for the one before.
  void _enqueue(Future<void> Function() step) {
    _work = _work.then((_) async {
      if (_isClosed || peer == null) return;
      try {
        await step();
      } on Object catch (error) {
        // A broken signal must not end a call. The next offer repairs it.
        debugPrint('Call signal ignored: ${error.runtimeType}');
      }
    });
  }

  void receive(CallSignal signal) => _enqueue(() => _receive(signal));

  Future<void> _receive(CallSignal signal) async {
    final number = (signal['n'] as num? ?? 0).toInt();
    switch (signal['kind']) {
      case 'ready' when isOfferer:
        await _offer();
      case 'offer' when !isOfferer:
        _asking?.cancel();
        if (number < _number) return;
        if (number > _number) {
          _local.clear();
          final answer = await peer!.answerOffer(signal['sdp'] as String);
          _number = number;
          _description = answer;
          await _applyWaiting();
        }
        await _addAll(number, signal['ice']);
        _sendDescription('answer');
        onConnected();
      case 'answer' when isOfferer:
        if (number != _number) return;
        if (!_isAnswered) {
          await peer!.acceptAnswer(signal['sdp'] as String);
          _isAnswered = true;
          await _applyWaiting();
        }
        await _addAll(number, signal['ice']);
        onConnected();
      case 'ice':
        await _addAll(number, signal['ice']);
      case 'media':
        isMicOn = signal['mic'] != false;
        isCameraOn = signal['camera'] == true;
        isSharing = signal['screen'] == true;
        _changed();
    }
  }

  void _changed() {
    if (!_isClosed) onChanged();
  }

  /// The first offer, the same one again while it is unanswered, or a new one
  /// after the connection broke.
  Future<void> _offer() async {
    if (_number > 0 && !_isAnswered) {
      _sendDescription('offer');
      return;
    }
    final last = _offeredAt;
    if (last != null &&
        (state == LinkState.connected ||
            DateTime.now().difference(last) < _restartPause)) {
      return;
    }
    _offeredAt = DateTime.now();
    _isAnswered = false;
    _local.clear();
    _number += 1;
    _description = await peer!.createOffer(restart: last != null);
    if (!_isClosed) _sendDescription('offer');
  }

  void _connection(PeerConnection event) {
    if (_isClosed) return;
    if (event == PeerConnection.connected) {
      _asking?.cancel();
      state = LinkState.connected;
      onConnected();
      _changed();
      return;
    }
    if (state == LinkState.connected) {
      state = LinkState.reconnecting;
      _changed();
    } else if (state == LinkState.connecting &&
        event != PeerConnection.failed) {
      return;
    }
    // A short gap often heals by itself. After that, look for a new way.
    final wait = event == PeerConnection.failed
        ? Duration.zero
        : const Duration(seconds: 3);
    if (isOfferer) {
      _repeat(wait, () {
        if (state != LinkState.connected) _enqueue(_offer);
        return true;
      });
    } else {
      _askForOffer(wait);
    }
  }

  void _askForOffer(Duration first) =>
      _repeat(first, () => _send({'kind': 'ready'}));

  /// Until something else stops it. [attempt] says whether it was sent.
  void _repeat(Duration first, bool Function() attempt) {
    _asking?.cancel();
    _asking = Timer(first, () => _repeat(attempt() ? _retry : _soon, attempt));
  }

  /// Collects for a moment, because many arrive at once.
  void _found(Map<String, dynamic> candidate) {
    _local.add(candidate);
    _unsent.add(candidate);
    _flush ??= Timer(const Duration(milliseconds: 60), () {
      _flush = null;
      _send({
        'kind': 'ice',
        'n': _number,
        'ice': [..._unsent],
      });
      _unsent.clear();
    });
  }

  void _sendDescription(String kind) => _send({
    'kind': kind,
    'n': _number,
    'sdp': _description,
    'ice': [..._local],
  });

  /// A shared screen also counts as a camera, for apps before 5.4.
  void sendMedia({
    required bool mic,
    required bool camera,
    required bool screen,
  }) => _send({
    'kind': 'media',
    'mic': mic,
    'camera': camera || screen,
    'screen': screen,
  });

  bool get _canApply =>
      _description != null && (_isAnswered || _offeredAt == null);

  Future<void> _addAll(int forNumber, Object? candidates) async {
    if (candidates is! List || forNumber < _number) return;
    for (final item in candidates.whereType<Map<dynamic, dynamic>>()) {
      final candidate = Map<String, dynamic>.from(item);
      if (forNumber > _number || !_canApply) {
        _waiting.add((forNumber, candidate));
      } else {
        await _add(candidate);
      }
    }
  }

  Future<void> _applyWaiting() async {
    final ready = [
      for (final (n, candidate) in _waiting)
        if (n == _number) candidate,
    ];
    _waiting.removeWhere((item) => item.$1 <= _number);
    for (final candidate in ready) {
      await _add(candidate);
    }
  }

  /// One unusable way is no reason to give up the others.
  Future<void> _add(Map<String, dynamic> candidate) async {
    try {
      await peer?.addCandidate(candidate);
    } on Object catch (error) {
      debugPrint('Candidate ignored: ${error.runtimeType}');
    }
  }

  Future<void> close() async {
    if (_isClosed) return;
    _isClosed = true;
    _asking?.cancel();
    _flush?.cancel();
    for (final stream in _streams) {
      unawaited(stream.cancel());
    }
    await peer?.close();
  }
}
