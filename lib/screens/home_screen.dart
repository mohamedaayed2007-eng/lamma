import 'package:flutter/material.dart';
import '../core.dart';
import '../theme.dart';
import 'chat_screen.dart';
import 'new_chat_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final Stream<List<Map<String, dynamic>>> _stream = sb
      .from('messages')
      .stream(primaryKey: ['id'])
      .order('created_at', ascending: false)
      .limit(1000);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('لمّة'),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'out') sb.auth.signOut();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'out', child: Text('تسجيل الخروج')),
            ],
          ),
        ],
      ),
      floatingActionButton: GestureDetector(
        onTap: () => Navigator.push(
            context, MaterialPageRoute(builder: (_) => const NewChatScreen())),
        child: Container(
          width: 62,
          height: 62,
          decoration: BoxDecoration(
            gradient: kGradient,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                  color: kViolet.withAlpha(100),
                  blurRadius: 18,
                  offset: const Offset(0, 8))
            ],
          ),
          child: const Icon(Icons.edit_rounded, color: Colors.white),
        ),
      ),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: _stream,
        builder: (context, snap) {
          if (snap.hasError) {
            return const Center(child: Text('حصلت مشكلة في التحميل، اتأكد من النت'));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final msgs = snap.data!.map(Msg.fromMap).toList();
          final last = <String, Msg>{};
          final unread = <String, int>{};
          for (final m in msgs) {
            final peer = m.senderId == myId ? m.receiverId : m.senderId;
            last.putIfAbsent(peer, () => m);
            if (m.receiverId == myId && m.readAt == null) {
              unread[peer] = (unread[peer] ?? 0) + 1;
            }
          }
          if (last.isEmpty) return const _Empty();
          final ids = last.keys.toList();
          final ready = ids.every((i) => ProfileCache.get(i) != null);
          if (ready) return _list(ids, last, unread);
          return FutureBuilder<void>(
            future: ProfileCache.load(ids),
            builder: (c, s) => s.connectionState == ConnectionState.done
                ? _list(ids, last, unread)
                : const Center(child: CircularProgressIndicator()),
          );
        },
      ),
    );
  }

  Widget _list(List<String> ids, Map<String, Msg> last, Map<String, int> unread) {
    final cs = Theme.of(context).colorScheme;
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 100),
      itemCount: ids.length,
      itemBuilder: (context, i) {
        final id = ids[i];
        final p = ProfileCache.get(id);
        final m = last[id]!;
        final n = unread[id] ?? 0;
        final name = p?.displayName ?? 'مستخدم';
        final preview = m.imageUrl != null
            ? '📷 صورة'
            : (m.content ?? '');
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Material(
            color: cs.surfaceContainerHighest.withAlpha(60),
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: p == null
                  ? null
                  : () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => ChatScreen(peer: p))),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Avatar(name: name, id: id),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(name,
                              style: const TextStyle(
                                  fontSize: 16.5, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 3),
                          Text(
                            (m.senderId == myId ? 'انت: ' : '') + preview,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: n > 0
                                    ? cs.onSurface
                                    : cs.onSurface.withAlpha(140),
                                fontWeight:
                                    n > 0 ? FontWeight.w600 : FontWeight.w400),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      children: [
                        Text(fmtListTime(m.createdAt),
                            style: TextStyle(
                                fontSize: 12,
                                color: n > 0 ? kViolet : cs.onSurface.withAlpha(120))),
                        const SizedBox(height: 6),
                        if (n > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                                gradient: kGradient,
                                borderRadius: BorderRadius.circular(12)),
                            child: Text('$n',
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700)),
                          )
                        else
                          const SizedBox(height: 20),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.chat_bubble_outline_rounded,
              size: 72, color: kViolet.withAlpha(160)),
          const SizedBox(height: 14),
          const Text('لسه مفيش محادثات',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          const Text('دوس على القلم تحت وابحث عن صاحبك'),
        ],
      ),
    );
  }
}
