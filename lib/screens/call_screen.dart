import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core.dart';
import '../services/call_service.dart';
import '../theme.dart';

class CallScreen extends StatefulWidget {
  final String callId, peerId, peerName;
  final String? peerAvatar;
  final bool incoming;
  final String? offerSdp;
  const CallScreen({
    super.key,
    required this.callId,
    required this.peerId,
    required this.peerName,
    this.peerAvatar,
    this.incoming = false,
    this.offerSdp,
  });
  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> {
  RTCPeerConnection? _pc;
  MediaStream? _local, _remote;
  RealtimeChannel? _ch;
  Timer? _timer;
  int _secs = 0;
  bool _micOn = true, _speaker = true, _connected = false;
  bool _ending = false, _accepted = false, _starting = false;
  String _status = '';

  static const _ice = {
    'iceServers': [
      {'urls': 'stun:stun.l.google.com:19302'},
      {'urls': 'stun:stun1.l.google.com:19302'},
    ]
  };

  @override
  void initState() {
    super.initState();
    CallService.inCall = true;
    _status = widget.incoming ? 'مكالمة واردة...' : 'جاري الاتصال...';
    _ch = sb.channel('lamma-call-${widget.callId}');
    _ch!.onBroadcast(event: 'signal', callback: (payload) {
      try {
        _onSignal(Map<String, dynamic>.from(payload as Map));
      } catch (_) {}
    }).subscribe();
    if (!widget.incoming) _startCaller();
    Timer(const Duration(seconds: 60), () {
      if (mounted && !_connected && !_ending) {
        _end(widget.incoming ? 'انتهت المكالمة' : 'محدش رد على المكالمة');
      }
    });
  }

  @override
  void dispose() {
    _cleanup();
    super.dispose();
  }

  Future<void> _cleanup() async {
    _timer?.cancel();
    try {
      await _ch?.unsubscribe();
    } catch (_) {}
    try {
      for (final t in (_local?.getTracks() ?? <MediaStreamTrack>[])) {
        await t.stop();
      }
      await _local?.dispose();
      await _remote?.dispose();
      await _pc?.close();
    } catch (_) {}
    _local = null;
    _remote = null;
    _pc = null;
    CallService.inCall = false;
  }

  Future<RTCPeerConnection> _newPc() async {
    final pc = await createPeerConnection(_ice);
    pc.onTrack = (e) {
      if (e.streams.isNotEmpty) {
        if (mounted) setState(() => _remote = e.streams.first);
      }
    };
    pc.onIceConnectionState = (s) {
      if (s == RTCIceConnectionState.RTCIceConnectionStateConnected ||
          s == RTCIceConnectionState.RTCIceConnectionStateCompleted) {
        _markConnected();
      } else if (s == RTCIceConnectionState.RTCIceConnectionStateFailed) {
        _end('فشل الاتصال بالمكالمة', send: true);
      }
    };
    return pc;
  }

  void _markConnected() {
    if (_connected || !mounted) return;
    setState(() {
      _connected = true;
      _status = 'متصل';
    });
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _secs++);
    });
    try {
      Helper.setSpeakerphoneOn(true);
    } catch (_) {}
  }

  Future<String> _gatherIce(RTCPeerConnection pc) async {
    final done = Completer<void>();
    Timer? t;
    pc.onIceGatheringState = (s) {
      if (s == RTCIceGatheringState.RTCIceGatheringStateComplete &&
          !done.isCompleted) {
        done.complete();
      }
    };
    t = Timer(const Duration(milliseconds: 2500), () {
      if (!done.isCompleted) done.complete();
    });
    try {
      final st = await pc.iceGatheringState;
      if (st == RTCIceGatheringState.RTCIceGatheringStateComplete &&
          !done.isCompleted) {
        done.complete();
      }
    } catch (_) {}
    await done.future;
    t.cancel();
    final d = await pc.getLocalDescription();
    return d?.sdp ?? '';
  }

  void _emit(Map<String, dynamic> data) {
    try {
      _ch?.sendBroadcastMessage(event: 'signal', payload: {
        ...data,
        'callId': widget.callId,
        'from': myId,
        'to': widget.peerId,
      });
    } catch (_) {}
  }

  Future<void> _startCaller() async {
    if (_starting) return;
    _starting = true;
    try {
      await ProfileCache.load([myId]);
      final me = ProfileCache.get(myId);
      _pc = await _newPc();
      _local = await navigator.mediaDevices
          .getUserMedia({'audio': true, 'video': false});
      for (final t in _local!.getTracks()) {
        await _pc!.addTrack(t, _local!);
      }
      final offer = await _pc!.createOffer();
      await _pc!.setLocalDescription(offer);
      final sdp = await _gatherIce(_pc!);
      await CallService.I.sendInvite({
        'callId': widget.callId,
        'from': myId,
        'to': widget.peerId,
        'callerName': me?.displayName ?? 'مستخدم',
        'callerAvatar': me?.avatarUrl,
        'sdp': sdp,
      });
    } catch (_) {
      _end('مش قادر يبدأ المكالمة. اتأكد من إذن المايك والنت', send: false);
    }
  }

  Future<void> _accept() async {
    if (_starting || _accepted) return;
    _accepted = true;
    _starting = true;
    setState(() => _status = 'جاري الاتصال...');
    try {
      _pc = await _newPc();
      _local = await navigator.mediaDevices
          .getUserMedia({'audio': true, 'video': false});
      for (final t in _local!.getTracks()) {
        await _pc!.addTrack(t, _local!);
      }
      await _pc!.setRemoteDescription(
          RTCSessionDescription(widget.offerSdp ?? '', 'offer'));
      final answer = await _pc!.createAnswer();
      await _pc!.setLocalDescription(answer);
      final sdp = await _gatherIce(_pc!);
      _emit({'type': 'accept', 'sdp': sdp});
    } catch (_) {
      _emit({'type': 'decline'});
      _end('مش قادر يرد على المكالمة. اتأكد من إذن المايك', send: false);
    }
  }

  Future<void> _onSignal(Map<String, dynamic> p) async {
    if (p['to'] != myId || _ending) return;
    final type = p['type'];
    if (type == 'accept' && !widget.incoming && _pc != null) {
      try {
        await _pc!.setRemoteDescription(
            RTCSessionDescription(p['sdp'] ?? '', 'answer'));
        if (mounted) setState(() => _status = 'جاري الاتصال...');
      } catch (_) {}
    } else if (type == 'decline') {
      _end('تم رفض المكالمة', send: false);
    } else if (type == 'hangup') {
      _end('انتهت المكالمة', send: false);
    }
  }

  void _decline() {
    _emit({'type': 'decline'});
    _end('تم رفض المكالمة', send: false);
  }

  void _hangup() {
    _emit({'type': 'hangup'});
    _end('انتهت المكالمة', send: false);
  }

  Future<void> _end(String msg, {bool send = true}) async {
    if (_ending) return;
    _ending = true;
    if (send) _emit({'type': 'hangup'});
    await _cleanup();
    if (!mounted) return;
    final ctx = navigatorKey.currentContext;
    if (ctx != null) showToast(ctx, msg);
    if (Navigator.of(context).canPop()) Navigator.of(context).pop();
  }

  void _toggleMic() {
    setState(() => _micOn = !_micOn);
    try {
      for (final t in _local?.getAudioTracks() ?? <MediaStreamTrack>[]) {
        t.enabled = _micOn;
      }
    } catch (_) {}
  }

  void _toggleSpeaker() {
    setState(() => _speaker = !_speaker);
    try {
      Helper.setSpeakerphoneOn(_speaker);
    } catch (_) {}
  }

  String get _clock {
    final m = (_secs ~/ 60).toString().padLeft(2, '0');
    final s = (_secs % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final incomingWaiting = widget.incoming && !_connected && !_accepted;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_ending) _hangup();
      },
      child: Scaffold(
        body: Container(
          decoration: BoxDecoration(gradient: settings.gradient),
          child: SafeArea(
            child: Column(
              children: [
                const SizedBox(height: 50),
                Avatar(
                  name: widget.peerName,
                  id: widget.peerId,
                  avatarUrl: widget.peerAvatar,
                  size: 130,
                ),
                const SizedBox(height: 22),
                Text(widget.peerName,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                Text(
                  _connected ? _clock : _status,
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 17,
                      fontWeight: FontWeight.w600),
                ),
                const Spacer(),
                if (incomingWaiting) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _CallBtn(
                        icon: Icons.call_end_rounded,
                        color: const Color(0xFFEF4444),
                        label: 'رفض',
                        onTap: _decline,
                      ),
                      _CallBtn(
                        icon: Icons.call_rounded,
                        color: const Color(0xFF22C55E),
                        label: 'رد',
                        onTap: _accept,
                      ),
                    ],
                  ),
                ] else ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _CallBtn(
                        icon: _micOn ? Icons.mic_rounded : Icons.mic_off_rounded,
                        color: Colors.white24,
                        label: _micOn ? 'كتم' : 'إلغاء الكتم',
                        onTap: _toggleMic,
                      ),
                      _CallBtn(
                        icon: Icons.call_end_rounded,
                        color: const Color(0xFFEF4444),
                        label: 'إنهاء',
                        onTap: _hangup,
                      ),
                      _CallBtn(
                        icon: _speaker
                            ? Icons.volume_up_rounded
                            : Icons.volume_off_rounded,
                        color: Colors.white24,
                        label: 'مكبر الصوت',
                        onTap: _toggleSpeaker,
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 50),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CallBtn extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;
  const _CallBtn({
    required this.icon,
    required this.color,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Material(
          color: color,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: 70,
              height: 70,
              child: Icon(icon, color: Colors.white, size: 32),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(label,
            style: const TextStyle(color: Colors.white, fontSize: 13)),
      ],
    );
  }
}
