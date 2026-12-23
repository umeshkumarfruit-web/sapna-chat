import '../../models/call_model.dart';

abstract final class SampleCalls {
  static List<CallModel> build() {
    final now = DateTime.now();
    var n = 0;
    CallModel call(
      String user,
      CallType type,
      CallDirection direction,
      int minutes, [
      int seconds = 0,
    ]) => CallModel(
      id: 'call${n++}',
      userId: user,
      type: type,
      direction: direction,
      startedAt: now.subtract(Duration(minutes: minutes)),
      duration: Duration(seconds: seconds),
    );

    return [
      call('ananya', CallType.video, CallDirection.incoming, 72, 764),
      call('kabir', CallType.audio, CallDirection.missed, 150),
      call('meera', CallType.audio, CallDirection.outgoing, 430, 305),
      call('zoya', CallType.video, CallDirection.outgoing, 1520, 1210),
      call('arjun', CallType.audio, CallDirection.incoming, 1610, 92),
      call('sara', CallType.video, CallDirection.missed, 2990),
      call('ishita', CallType.audio, CallDirection.outgoing, 4300, 48),
      call('kabir', CallType.audio, CallDirection.incoming, 5800, 610),
    ];
  }
}
