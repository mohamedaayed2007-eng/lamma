import 'dart:async';
import 'package:flutter/material.dart';
import '../core.dart';
import '../services/notifications.dart';
import '../theme.dart';
import '../widgets/composer.dart';
import '../widgets/message_bubble.dart';
import 'chat_screen.dart';

class GroupChatScreen extends StatefulWidget {
  final Group group;
  const GroupChatScreen({super.key, required this.group});
  @override
  State<GroupChatScreen> createState() => _GroupChatScreenState();
}

class _GroupChatScreenState extends State<GroupChatScreen> {
  late final Stream<List<Map<String, dynamic>>> _stream = sb
      .from('group_messages')
      .stream(primaryKey: ['id'])
      .order('created_at', ascending: false)
      .limit(1000);

  @override
  void initState() {
    super.initState();
    ProfileCache.load([myId]);
    _loadMembers();
  }

  Future<List<String>> _memberIds() async {
    try {
      final rows = await sb
          .from('group_members')
          .select('user_id')
          .eq('group_id', widget.group.id);
      return rows.map<String>((r) => r['user_id'] as String).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _loadMembers() async {
    final ids = await _memberIds();
    if (ids.isNotEmpty) ProfileCache.load(ids);
    if (mounted) setState(() => _count = ids.length);
  }

  int _count = 0;

  Future<void> _onSend(Map<String, dynamic> data) async {
    await sb.from('group_messages').insert({
      'group_id': widget.group.id,
      ...data,
    });
    final type = (data['type'] as String?) ??
        (data['image_url'] != null ? 'image' : 'text');
    final preview = msgPreview(
        type, data['content'] as String?, data['file_name'] as String?);
    final me = ProfileCache.get(myId)?.displayName ?? 'مستخدم';
    final ids = await _memberIds();
    unawaited(Notifications.push(
      to: ids.where((i) => i != myId).toList(),
      title: widget.group.name,
      body: '$me: $preview',
    ));
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final wallpaper = settings.wallpaper;
    final g = widget.group;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            Avatar(
              name: g.name,
              id: g.id,
              size: 40,
              avatarUrl: g.avatarUrl,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(g.name,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.w700)),
                  Text(
                    _count > 0 ? '$_count أعضاء' : 'جروب',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: cs.onSurface.withAlpha(140)),
                  ),
                ],
              ),
            ),
          ],
        ),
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
                      .where((m) => m['group_id'] == g.id)
                      .map((m) => Msg.fromMap({...m, 'receiver_id': g.id}))
                      .toList();
                  final senderIds = all
                      .map((m) => m.senderId)
                      .where((id) => ProfileCache.get(id) == null)
                      .toSet();
                  if (senderIds.isNotEmpty) {
                    WidgetsBinding.instance.addPostFrameCallback((_) async {
                      await ProfileCache.load(senderIds);
                      if (mounted) setState(() {});
                    });
                  }
                  if (all.isEmpty) {
                    return const Center(
                        child: Text('ابدأ الكلام في الجروب 👋'));
                  }
                  return ValueListenableBuilder<int>(
                    valueListenable: ProfileCache.version,
                    builder: (context, _, __) => ListView.builder(
                      reverse: true,
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                      itemCount: all.length,
                      itemBuilder: (context, i) {
                        final m = all[i];
                        final older = i + 1 < all.length ? all[i + 1] : null;
                        final showDay = older == null ||
                            !sameDay(older.createdAt, m.createdAt);
                        final sender = ProfileCache.get(m.senderId);
                        return Column(
                          children: [
                            if (showDay) DayChip(fmtDay(m.createdAt)),
                            MessageBubble(
                              key: ValueKey(m.id),
                              m: m,
                              mine: m.senderId == myId,
                              showTicks: false,
                              senderName: sender?.displayName ?? 'عضو',
                            ),
                          ],
                        );
                      },
                    ),
                  );
                },
              ),
            ),
            Composer(onSend: _onSend),
          ],
        ),
      ),
    );
  }
}
