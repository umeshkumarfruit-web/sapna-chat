import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/app_exceptions.dart';
import 'call_platform.dart';
import 'screen_capture.dart';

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

  /// Hears when buds or a headset are connected or gone.
  set onHeadset(void Function({required bool isConnected}) listener);

  /// Sends the screen in place of the camera. False when the person decides
  /// against it. [onEnded] is called when the system stops it.
  Future<bool> shareScreen({required VoidCallback onEnded});
  Future<void> stopSharing();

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

  /// The picture of the other person. [isWhole] shows all of it, with bars
  /// beside it where needed.
  Widget view({bool isWhole = false});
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
  ScreenCapture? _screen;
  bool _hasHeadset = false;
  bool _isClosed = false;

  @override
  void Function({required bool isConnected})? onHeadset;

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
    unawaited(CallPlatform.begin());
    unawaited(_watchHeadset());
    await _view.initialize();
    if (_isClosed) return;
    _view.srcObject = stream;
  }

  /// Browsers choose the way of the sound themselves.
  Future<void> _watchHeadset() async {
    if (kIsWeb) return;
    navigator.mediaDevices.ondevicechange = (_) => _attempt(_findHeadset);
    await _attempt(_findHeadset);
  }

  Future<void> _findHeadset() async {
    if (_isClosed) return;
    final devices = await navigator.mediaDevices.enumerateDevices();
    final isConnected = devices.any(
      (device) =>
          device.kind == 'audiooutput' &&
          const {'bluetooth', 'wired-headset'}.contains(device.deviceId),
    );
    if (_isClosed || isConnected == _hasHeadset) return;
    _hasHeadset = isConnected;
    onHeadset?.call(isConnected: isConnected);
  }

  @override
  Future<CallPeer> connect({
    List<Map<String, dynamic>> relays = const [],
  }) async {
    final peer = WebRtcCallPeer();
    _peers.add(peer);
    await peer.open(_local!, relays);
    if (_screen case final screen?) await peer.sendPicture(screen.track);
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
    if (_screen == null) await _sendPicture(track);
    await stream.removeTrack(old);
    await stream.addTrack(track);
    _view.srcObject = stream;
  }

  Future<void> _sendPicture(MediaStreamTrack? track) async {
    for (final peer in _peers) {
      await peer.sendPicture(track);
    }
  }

  @override
  Future<bool> shareScreen({required VoidCallback onEnded}) async {
    final screen = await ScreenCapture.start(onEnded);
    if (screen == null) return false;
    if (_isClosed) {
      await screen.stop();
      return false;
    }
    _screen = screen;
    await _sendPicture(screen.track);
    return true;
  }

  @override
  Future<void> stopSharing() async {
    final screen = _screen;
    _screen = null;
    if (screen == null) return;
    await _attempt(() => _sendPicture(_local?.getVideoTracks().firstOrNull));
    await _attempt(screen.stop);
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
    if (stream != null) {
      unawaited(CallPlatform.end());
      await _attempt(() => _release(stream));
    }
    if (_screen case final screen?) await _attempt(screen.stop);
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
  RTCRtpSender? _pictureSender;
  MediaStream? _stream;
  MediaStreamTrack? _picture;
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
    Future<RTCPeerConnection> create(List<Map<String, dynamic>> relays) async {
      final pc = await createPeerConnection({
        'iceServers': [_addressServers, ...relays],
        'sdpSemantics': 'unified-plan',
      });
      try {
        // Android reports wrong settings only here, not in the step before.
        for (final track in stream.getTracks()) {
          final sender = await pc.addTrack(track, stream);
          if (track.kind == 'video') {
            _picture = track;
            _pictureSender = sender;
          }
        }
      } on Object {
        await _attempt(pc.dispose);
        rethrow;
      }
      return pc;
    }

    late final RTCPeerConnection pc;
    try {
      pc = await create(relays.where(_isUsable).toList());
    } on Object {
      // A relay with wrong settings must not prevent a direct connection.
      if (relays.isEmpty) rethrow;
      debugPrint('Relay not usable');
      pc = await create(const []);
    }
    if (_isClosed) return pc.dispose();
    _pc = pc;
    _stream = stream;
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
  }

  /// Android cannot recover from a wrong entry, not even by leaving it out
  /// afterwards. Every relay needs an address, a name and a password.
  static bool _isUsable(Map<String, dynamic> server) {
    final given = server['urls'];
    final urls = given is List ? given : [given];
    bool has(String key) => (server[key] as String? ?? '').isNotEmpty;
    return urls.isNotEmpty &&
        urls.every((url) => _address.hasMatch('$url')) &&
        (urls.every((url) => '$url'.startsWith('stun')) ||
            has('username') && has('credential'));
  }

  static final _address = RegExp(
    r'^(stun|turn)s?:[A-Za-z0-9.\-\[\]:]+(\?transport=(udp|tcp))?$',
  );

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

  /// Without a camera there is still a place for a picture, so that a screen
  /// can be shared later without a new agreement.
  Future<void> _keepPlace(RTCRtpTransceiver place) async {
    final sender = _pictureSender = place.sender;
    await sender.setStreams([_stream!]);
    if (_picture case final picture?) await sender.replaceTrack(picture);
  }

  @override
  Future<String> createOffer({bool restart = false}) async {
    final pc = _open;
    if (_pictureSender == null) {
      await _keepPlace(
        await pc.addTransceiver(
          kind: RTCRtpMediaType.RTCRtpMediaTypeVideo,
          init: RTCRtpTransceiverInit(direction: TransceiverDirection.SendRecv),
        ),
      );
    }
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
    if (_pictureSender == null) {
      for (final place in await pc.getTransceivers()) {
        if (place.receiver.track?.kind != 'video') continue;
        await place.setDirection(TransceiverDirection.SendRecv);
        await _keepPlace(place);
        break;
      }
    }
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

  Future<void> sendPicture(MediaStreamTrack? track) async {
    if (_isClosed) return;
    _picture = track;
    await _pictureSender?.replaceTrack(track);
  }

  @override
  Widget view({bool isWhole = false}) => RTCVideoView(
    _view,
    objectFit: isWhole
        ? RTCVideoViewObjectFit.RTCVideoViewObjectFitContain
        : RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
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
