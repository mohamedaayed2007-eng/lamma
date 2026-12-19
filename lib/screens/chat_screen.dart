import 'dart:async';
import 'package:flutter/material.dart';
import '../core.dart';
import '../services/call_service.dart';
import '../services/notifications.dart';
import '../theme.dart';
import '../widgets/composer.dart';
import '../widgets/message_bubble.dart';
import 'call_screen.dart';

class ChatScreen extends StatefulWidget {
  final Profile peer;
  const ChatScreen({super.key, required this.peer});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  late final Stream<List<Map<String, dynamic>>> _stream = sb
      .from('messages')
      .stream(primaryKey: ['id'])
      .order('created_at', ascending: false)
      .limit(1000);
  late final Stream<List<Map<String, dynamic>>> _peerStream = sb
      .from('profiles')
      .stream(primaryKey: ['id'])
      .eq('id', widget.peer.id);
  bool _markingRead = false, _markingDelivered = false;

  @override
  void initState() {
    super.initState();
    ProfileCache.load([myId, widget.peer.id]);
  }

  Future<void> _onSend(Map<String, dynamic> data) async {
    await sb.from('messages').insert({
      'receiver_id': widget.peer.id,
      ...data,
    });
    final type = (data['type'] as String?) ?? (data['image_url'] != null ? 'image' : 'text');
    final preview = msgPreview(type, data['content'] as String?, data['file_name'] as String?);
    final me = ProfileCache.get(myId)?.displayName ?? 'رسالة جديدة';
    unawaited(Notifications.push(
      to: [widget.peer.id],
      title: me,
      body: preview,
    ));
  }

  Future<void> _markDelivered(List<Msg> ms) async {
    if (_markingDelivered) return;
    final has = ms.any((m) => m.receiverId == myId && m.deliveredAt == null);
    if (!has) return;
    _markingDelivered = true;
    try {
      await sb
          .from('messages')
          .update({'delivered_at': isoNow()})
          .eq('sender_id', widget.peer.id)
          .eq('receiver_id', myId)
          .isFilter('delivered_at', null);
    } catch (_) {
    } finally {
      _markingDelivered = false;
    }
  }

  Future<void> _markRead(List<Msg> ms) async {
    if (_markingRead) return;
    final has = ms.any((m) => m.receiverId == myId && m.readAt == null);
    if (!has) return;
    _markingRead = true;
    try {
      await sb
          .from('messages')
          .update({'read_at': isoNow()})
          .eq('sender_id', widget.peer.id)
          .eq('receiver_id', myId)
          .isFilter('read_at', null);
    } catch (_) {
    } finally {
      _markingRead = false;
    }
  }

  void _startCall(Profile p) {
    if (CallService.inCall) {
      showToast(context, 'في مكالمة شغالة بالفعل');
      return;
    }
    CallService.inCall = true;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CallScreen(
          callId: '${DateTime.now().microsecondsSinceEpoch}-$myId',
          peerId: p.id,
          peerName: p.displayName,
          peerAvatar: p.avatarUrl,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final wallpaper = settings.wallpaper;
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _peerStream,
      builder: (context, peerSnap) {
        final peer = (peerSnap.hasData && peerSnap.data!.isNotEmpty)
            ? Profile.fromMap(peerSnap.data!.first)
            : widget.peer;
        return Scaffold(
          appBar: AppBar(
            titleSpacing: 0,
            title: Row(
              children: [
                Avatar(
                  name: peer.displayName,
                  id: peer.id,
                  size: 40,
                  avatarUrl: peer.avatarUrl,
                  online: peer.isOnline,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(peer.displayName,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 17, fontWeight: FontWeight.w700)),
                      Text(
                        peer.isOnline ? 'متصل' : fmtLastSeen(peer.lastSeen),
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: peer.isOnline
                                ? const Color(0xFF22C55E)
                                : cs.onSurface.withAlpha(140)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'مكالمة صوتية',
                icon: const Icon(Icons.call_rounded),
                onPressed: () => _startCall(peer),
              ),
              const SizedBox(width: 4),
            ],
          ),
          body: AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            decoration: BoxDecoration(
              gradient: wallpaper.colors == null
                  ? null
                  : LinearGradient(
                      colors: wallpaper.colors!,
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
            ),
            child: Column(
              children: [
                Expanded(
                  child: StreamBuilder<List<Map<String, dynamic>>>(
                    stream: _stream,
                    builder: (context, snap) {
                      if (snap.hasError) {
                        return const Center(child: Text('حصلت مشكلة في التحميل'));
                      }
                      if (!snap.hasData) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final all = snap.data!
                          .map(Msg.fromMap)
                          .where((m) =>
                              (m.senderId == peer.id && m.receiverId == myId) ||
                              (m.senderId == myId && m.receiverId == peer.id))
                          .toList();
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        _markDelivered(all);
                        _markRead(all);
                      });
                      if (all.isEmpty) {
                        return const Center(
                            child: Text('ابدأ المحادثة، قول أهلاً 👋'));
                      }
                      return ListView.builder(
                        reverse: true,
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                        itemCount: all.length,
                        itemBuilder: (context, i) {
                          final m = all[i];
                          final older = i + 1 < all.length ? all[i + 1] : null;
                          final showDay = older == null ||
                              !sameDay(older.createdAt, m.createdAt);
                          return Column(
                            children: [
                              if (showDay) DayChip(fmtDay(m.createdAt)),
                              MessageBubble(
                                key: ValueKey(m.id),
                                m: m,
                                mine: m.senderId == myId,
                              ),
                            ],
                          );
                        },
                      );
                    },
                  ),
                ),
                Composer(onSend: _onSend),
              ],
            ),
          ),
        );
      },
    );
  }
}

class DayChip extends StatelessWidget {
  final String text;
  const DayChip(this.text, {super.key});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        decoration: BoxDecoration(
            color: cs.surfaceContainerHighest.withAlpha(140),
            borderRadius: BorderRadius.circular(12)),
        child: Text(text, style: const TextStyle(fontSize: 12)),
      ),
    );
  }
}
