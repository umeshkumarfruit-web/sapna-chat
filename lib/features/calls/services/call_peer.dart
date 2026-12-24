import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/app_exceptions.dart';

enum PeerConnection { connected, interrupted, failed }

/// The sound and picture side of one call: microphone, camera and the direct
/// connection to the other device.
abstract interface class CallPeer {
  /// Asks for the microphone, and for the camera in a video call. A call
  /// without a usable camera goes on without one.
  Future<void> openMedia({required bool video});

  /// Prepares the connection. [relays] carry sound and picture when the two
  /// networks do not allow a direct way.
  Future<void> connect({List<Map<String, dynamic>> relays = const []});

  bool get hasCamera;
  Stream<PeerConnection> get connection;

  /// Ways to reach this device, for the other one.
  Stream<Map<String, dynamic>> get candidates;

  Future<String> createOffer({bool restart = false});

  /// Takes an offer and returns the answer.
  Future<String> answerOffer(String sdp);
  Future<void> acceptAnswer(String sdp);
  Future<void> addCandidate(Map<String, dynamic> candidate);

  void setMicrophone({required bool on});
  void setCamera({required bool on});
  Future<void> flipCamera({required bool front});
  Future<void> setSpeaker({required bool on});

  Widget view({required bool local, bool mirror = false});
  Future<void> close();
}

final callPeerProvider = Provider<CallPeer Function()>(
  (ref) => WebRtcCallPeer.new,
);

/// Phones switch between earpiece and speaker. Browsers leave it to the system.
final canSwitchSpeakerProvider = Provider<bool>((ref) => !kIsWeb);

class WebRtcCallPeer implements CallPeer {
  /// Free public servers that only tell a device its own internet address.
  /// Sound and picture never pass through them.
  static const Map<String, dynamic> _addressServers = {
    'urls': ['stun:stun.l.google.com:19302', 'stun:stun.cloudflare.com:3478'],
  };

  final _connection = StreamController<PeerConnection>.broadcast();
  final _candidates = StreamController<Map<String, dynamic>>.broadcast();
  final _localView = RTCVideoRenderer();
  final _remoteView = RTCVideoRenderer();
  MediaStream? _local;
  RTCPeerConnection? _pc;
  RTCRtpSender? _cameraSender;
  bool _isClosed = false;

  @override
  Stream<PeerConnection> get connection => _connection.stream;

  @override
  Stream<Map<String, dynamic>> get candidates => _candidates.stream;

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
    await _localView.initialize();
    await _remoteView.initialize();
    if (_isClosed) return;
    _localView.srcObject = stream;
  }

  @override
  Future<void> connect({List<Map<String, dynamic>> relays = const []}) async {
    final pc = await createPeerConnection({
      'iceServers': [_addressServers, ...relays],
      'sdpSemantics': 'unified-plan',
    });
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
          _remoteView.srcObject = event.streams.first;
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
    final stream = _local!;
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
    await _cameraSender?.replaceTrack(track);
    await stream.removeTrack(old);
    await stream.addTrack(track);
    _localView.srcObject = stream;
  }

  @override
  Future<void> setSpeaker({required bool on}) async {
    if (!kIsWeb) await Helper.setSpeakerphoneOn(on);
  }

  @override
  Widget view({required bool local, bool mirror = false}) => RTCVideoView(
    local ? _localView : _remoteView,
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
    unawaited(_connection.close());
    unawaited(_candidates.close());
    // Each step on its own: the camera must stop even if another step fails.
    Future<void> attempt(Future<void> Function() step) async {
      try {
        await step();
      } on Object catch (error) {
        debugPrint('Closing a call: ${error.runtimeType}');
      }
    }

    final stream = _local;
    if (stream != null) await attempt(() => _release(stream));
    await attempt(() async => _pc?.close());
    await attempt(() async => _pc?.dispose());
    await attempt(() async {
      _localView.srcObject = null;
      _remoteView.srcObject = null;
    });
    // The screen may still show the pictures for one frame.
    await Future<void>.delayed(const Duration(milliseconds: 600));
    await attempt(_localView.dispose);
    await attempt(_remoteView.dispose);
  }
}
