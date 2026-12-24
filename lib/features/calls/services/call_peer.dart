import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/app_exceptions.dart';

enum PeerConnection { connected, interrupted, failed }

/// Microphone, camera and speaker of this device during one call.
abstract interface class CallDevice {
  /// Asks for the microphone, and for the camera in a video call. A call
  /// without a usable camera goes on without one.
  Future<void> openMedia({required bool video});

  /// Prepares the connection to one other person. [relays] carry sound and
  /// picture when the two networks do not allow a direct way.
  Future<CallPeer> connect({List<Map<String, dynamic>> relays = const []});

  bool get hasCamera;
  void setMicrophone({required bool on});
  void setCamera({required bool on});
  Future<void> flipCamera({required bool front});
  Future<void> setSpeaker({required bool on});

  /// The own picture.
  Widget view({bool mirror = false});

  /// Close the peers first.
  Future<void> close();
}

/// The direct connection to the device of one other person.
abstract interface class CallPeer {
  Stream<PeerConnection> get connection;

  /// Ways to reach this device, for the other one.
  Stream<Map<String, dynamic>> get candidates;

  Future<String> createOffer({bool restart = false});

  /// Takes an offer and returns the answer.
  Future<String> answerOffer(String sdp);
  Future<void> acceptAnswer(String sdp);
  Future<void> addCandidate(Map<String, dynamic> candidate);

  /// The picture of the other person.
  Widget view();
  Future<void> close();
}

final callDeviceProvider = Provider<CallDevice Function()>(
  (ref) => WebRtcCallDevice.new,
);

/// Phones switch between earpiece and speaker. Browsers leave it to the system.
final canSwitchSpeakerProvider = Provider<bool>((ref) => !kIsWeb);

/// Each step on its own: the camera must stop even if another step fails.
Future<void> _attempt(Future<void> Function() step) async {
  try {
    await step();
  } on Object catch (error) {
    debugPrint('Closing a call: ${error.runtimeType}');
  }
}

/// The screen may still show a picture for one frame.
Future<void> _disposeView(RTCVideoRenderer view) async {
  await _attempt(() async => view.srcObject = null);
  await Future<void>.delayed(const Duration(milliseconds: 600));
  await _attempt(view.dispose);
}

class WebRtcCallDevice implements CallDevice {
  final _view = RTCVideoRenderer();
  final List<WebRtcCallPeer> _peers = [];
  MediaStream? _local;
  bool _isClosed = false;

  @override
  bool get hasCamera => _local?.getVideoTracks().isNotEmpty ?? false;

  static Map<String, dynamic> _camera({required bool front}) => {
    'facingMode': front ? 'user' : 'environment',
    'width': {'ideal': 640},
    'height': {'ideal': 480},
    'frameRate': {'ideal': 24},
  };

  @override
  Future<void> openMedia({required bool video}) async {
    const audio = {
      'echoCancellation': true,
      'noiseSuppression': true,
      'autoGainControl': true,
    };
    MediaStream? stream;
    if (video) {
      try {
        stream = await navigator.mediaDevices.getUserMedia({
          'audio': audio,
          'video': _camera(front: true),
        });
      } on Object catch (error) {
        debugPrint('No camera for this call: ${error.runtimeType}');
      }
    }
    try {
      stream ??= await navigator.mediaDevices.getUserMedia({
        'audio': audio,
        'video': false,
      });
    } on Object catch (error) {
      debugPrint('No microphone for this call: ${error.runtimeType}');
      throw const AppException(AppErrorType.microphoneUnavailable);
    }
    if (_isClosed) return _release(stream);
    _local = stream;
    await _view.initialize();
    if (_isClosed) return;
    _view.srcObject = stream;
  }

  @override
  Future<CallPeer> connect({
    List<Map<String, dynamic>> relays = const [],
  }) async {
    final peer = WebRtcCallPeer();
    _peers.add(peer);
    await peer.open(_local!, relays);
    return peer;
  }

  @override
  void setMicrophone({required bool on}) {
    for (final track in _local?.getAudioTracks() ?? <MediaStreamTrack>[]) {
      track.enabled = on;
    }
  }

  @override
  void setCamera({required bool on}) {
    for (final track in _local?.getVideoTracks() ?? <MediaStreamTrack>[]) {
      track.enabled = on;
    }
  }

  @override
  Future<void> flipCamera({required bool front}) async {
    final stream = _local;
    final old = stream?.getVideoTracks().firstOrNull;
    if (stream == null || old == null) return;
    if (!kIsWeb) {
      await Helper.switchCamera(old);
      return;
    }
    // Phone browsers open one camera at a time, so the old one stops first.
    await old.stop();
    final fresh = await navigator.mediaDevices.getUserMedia({
      'audio': false,
      'video': _camera(front: front),
    });
    if (_isClosed) return _release(fresh);
    final track = fresh.getVideoTracks().first;
    for (final peer in _peers) {
      await peer.replaceCamera(track);
    }
    await stream.removeTrack(old);
    await stream.addTrack(track);
    _view.srcObject = stream;
  }

  @override
  Future<void> setSpeaker({required bool on}) async {
    if (!kIsWeb) await Helper.setSpeakerphoneOn(on);
  }

  @override
  Widget view({bool mirror = false}) => RTCVideoView(
    _view,
    mirror: mirror,
    objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
  );

  static Future<void> _release(MediaStream stream) async {
    for (final track in stream.getTracks()) {
      await track.stop();
    }
    await stream.dispose();
  }

  @override
  Future<void> close() async {
    if (_isClosed) return;
    _isClosed = true;
    final stream = _local;
    if (stream != null) await _attempt(() => _release(stream));
    await _disposeView(_view);
  }
}

class WebRtcCallPeer implements CallPeer {
  /// Free public servers that only tell a device its own internet address.
  /// Sound and picture never pass through them.
  static const Map<String, dynamic> _addressServers = {
    'urls': ['stun:stun.l.google.com:19302', 'stun:stun.cloudflare.com:3478'],
  };

  final _connection = StreamController<PeerConnection>.broadcast();
  final _candidates = StreamController<Map<String, dynamic>>.broadcast();
  final _view = RTCVideoRenderer();
  RTCPeerConnection? _pc;
  RTCRtpSender? _cameraSender;
  bool _isClosed = false;

  @override
  Stream<PeerConnection> get connection => _connection.stream;

  @override
  Stream<Map<String, dynamic>> get candidates => _candidates.stream;

  Future<void> open(
    MediaStream stream,
    List<Map<String, dynamic>> relays,
  ) async {
    await _view.initialize();
    Future<RTCPeerConnection> create(List<Map<String, dynamic>> relays) =>
        createPeerConnection({
          'iceServers': [_addressServers, ...relays],
          'sdpSemantics': 'unified-plan',
        });
    late final RTCPeerConnection pc;
    try {
      pc = await create(relays);
    } on Object {
      // A relay with wrong settings must not prevent a direct connection.
      if (relays.isEmpty) rethrow;
      debugPrint('Relay not usable');
      pc = await create(const []);
    }
    if (_isClosed) return pc.dispose();
    _pc = pc;
    pc
      ..onIceCandidate = (candidate) {
        if (candidate.candidate?.isNotEmpty ?? false) {
          _emit(
            _candidates,
            Map<String, dynamic>.from(candidate.toMap() as Map),
          );
        }
      }
      ..onTrack = (event) {
        if (event.streams.isNotEmpty && !_isClosed) {
          _view.srcObject = event.streams.first;
        }
      }
      ..onConnectionState = (state) => switch (state) {
        RTCPeerConnectionState.RTCPeerConnectionStateConnected => _emit(
          _connection,
          PeerConnection.connected,
        ),
        RTCPeerConnectionState.RTCPeerConnectionStateDisconnected => _emit(
          _connection,
          PeerConnection.interrupted,
        ),
        RTCPeerConnectionState.RTCPeerConnectionStateFailed => _emit(
          _connection,
          PeerConnection.failed,
        ),
        _ => null,
      };
    for (final track in stream.getTracks()) {
      final sender = await pc.addTrack(track, stream);
      if (track.kind == 'video') _cameraSender = sender;
    }
  }

  void _emit<T>(StreamController<T> controller, T value) {
    if (!controller.isClosed) controller.add(value);
  }

  RTCPeerConnection get _open =>
      _pc ?? (throw const AppException(AppErrorType.callUnavailable));

  /// Both sides always ask for the picture, also when they send none.
  static const Map<String, dynamic> _wants = {
    'offerToReceiveAudio': true,
    'offerToReceiveVideo': true,
  };

  @override
  Future<String> createOffer({bool restart = false}) async {
    final pc = _open;
    final offer = await pc.createOffer({
      ..._wants,
      if (restart) 'iceRestart': true,
    });
    await pc.setLocalDescription(offer);
    return offer.sdp!;
  }

  @override
  Future<String> answerOffer(String sdp) async {
    final pc = _open;
    await pc.setRemoteDescription(RTCSessionDescription(sdp, 'offer'));
    final answer = await pc.createAnswer();
    await pc.setLocalDescription(answer);
    return answer.sdp!;
  }

  @override
  Future<void> acceptAnswer(String sdp) =>
      _open.setRemoteDescription(RTCSessionDescription(sdp, 'answer'));

  @override
  Future<void> addCandidate(Map<String, dynamic> candidate) =>
      _open.addCandidate(
        RTCIceCandidate(
          candidate['candidate'] as String?,
          candidate['sdpMid'] as String?,
          (candidate['sdpMLineIndex'] as num?)?.toInt(),
        ),
      );

  Future<void> replaceCamera(MediaStreamTrack track) async {
    if (!_isClosed) await _cameraSender?.replaceTrack(track);
  }

  @override
  Widget view() => RTCVideoView(
    _view,
    objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
  );

  @override
  Future<void> close() async {
    if (_isClosed) return;
    _isClosed = true;
    unawaited(_connection.close());
    unawaited(_candidates.close());
    await _attempt(() async => _pc?.close());
    await _attempt(() async => _pc?.dispose());
    await _disposeView(_view);
  }
}
