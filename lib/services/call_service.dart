import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core.dart';

class IncomingCall {
  final String callId, from, callerName, sdp;
  final String? callerAvatar;
  IncomingCall({
    required this.callId,
    required this.from,
    required this.callerName,
    required this.sdp,
    this.callerAvatar,
  });
}

class CallService {
  CallService._();
  static final I = CallService._();

  bool _started = false;
  RealtimeChannel? _inviteCh;
  final incoming = StreamController<IncomingCall>.broadcast();
  static bool inCall = false;

  void start() {
    if (_started) return;
    _started = true;
    final ch = sb.channel('lamma-call-invites');
    ch.onBroadcast(event: 'invite', callback: (payload) {
      try {
        final p = Map<String, dynamic>.from(payload as Map);
        if (p['to'] != myId) return;
        incoming.add(IncomingCall(
          callId: p['callId'] ?? '',
          from: p['from'] ?? '',
          callerName: p['callerName'] ?? 'مستخدم',
          callerAvatar: p['callerAvatar'],
          sdp: p['sdp'] ?? '',
        ));
      } catch (_) {}
    }).subscribe();
    _inviteCh = ch;
  }

  Future<void> sendInvite(Map<String, dynamic> payload) async {
    start();
    try {
      await _inviteCh?.sendBroadcastMessage(event: 'invite', payload: payload);
    } catch (_) {}
  }
}
