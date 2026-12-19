import 'dart:async';
import 'package:flutter/material.dart';
import '../core.dart';
import '../services/call_service.dart';
import '../services/notifications.dart';
import '../theme.dart';
import 'call_screen.dart';
import 'chat_screen.dart';
import 'group_chat_screen.dart';
import 'new_chat_screen.dart';
import 'new_group_screen.dart';
import 'profile_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this);
  late final Stream<List<Map<String, dynamic>>> _stream = sb
      .from('messages')
      .stream(primaryKey: ['id'])
      .order('created_at', ascending: false)
      .limit(1000);
  StreamSubscription? _msgSub, _profileSub, _incomingSub;
  bool _markingDelivered = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    PresenceService.online();
    Notifications.registerToken();
    ProfileCache.load([myId]);
    CallService.I.start();
    _incomingSub = CallService.I.incoming.stream.listen(_onIncoming);
    _profileSub = sb.from('profiles').stream(primaryKey: ['id']).listen((rows) {
      for (final r in rows) {
        ProfileCache.put(Profile.fromMap(r));
      }
    }, onError: (_) {});
    _msgSub = _stream.listen((rows) => _markDelivered(rows), onError: (_) {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _msgSub?.cancel();
    _profileSub?.cancel();
    _incomingSub?.cancel();
    _tabs.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      PresenceService.online();
      Notifications.registerToken();
      _refreshDelivered();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.hidden) {
      PresenceService.offline();
    }
  }

  void _onIncoming(IncomingCall c) {
    if (CallService.inCall) return;
    CallService.inCall = true;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CallScreen(
          callId: c.callId,
          peerId: c.from,
          peerName: c.callerName,
          peerAvatar: c.callerAvatar,
          incoming: true,
          offerSdp: c.sdp,
        ),
      ),
    );
  }

  Future<void> _refreshDelivered() async {
    try {
      final rows = await sb
          .from('messages')
          .select('id')
          .eq('receiver_id', myId)
          .isFilter('delivered_at', null)
          .limit(200);
      if (rows.isEmpty) return;
      await sb
          .from('messages')
          .update({'delivered_at': isoNow()})
          .eq('receiver_id', myId)
          .isFilter('delivered_at', null);
    } catch (_) {}
  }

  Future<void> _markDelivered(List<Map<String, dynamic>> rows) async {
    if (_markingDelivered) return;
    final has = rows.any((r) =>
        r['receiver_id'] == myId && r['delivered_at'] == null);
    if (!has) return;
    _markingDelivered = true;
    try {
      await sb
          .from('messages')
          .update({'delivered_at': isoNow()})
          .eq('receiver_id', myId)
          .isFilter('delivered_at', null);
    } catch (_) {
    } finally {
      _markingDelivered = false;
    }
  }

  Future<void> _logout() async {
    await Notifications.clearToken();
    await PresenceService.offline();
    await sb.auth.signOut();
  }

  void _openFabMenu() {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.chat_bubble_rounded),
                title: const Text('محادثة جديدة'),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const NewChatScreen()));
                },
              ),
              ListTile(
                leading: const Icon(Icons.group_add_rounded),
                title: const Text('مجموعة جديدة'),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const NewGroupScreen()));
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: ValueListenableBuilder<int>(
          valueListenable: ProfileCache.version,
          builder: (context, _, __) {
            final me = ProfileCache.get(myId);
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                GestureDetector(
                  onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const ProfileScreen())),
                  child: Avatar(
                    name: me?.displayName ?? '؟',
                    id: myId,
                    size: 40,
                    avatarUrl: me?.avatarUrl,
                  ),
                ),
                const SizedBox(width: 10),
                const Text('لمّة'),
              ],
            );
          },
        ),
        actions: [
          IconButton(
            tooltip: 'الإعدادات والثيمات',
            icon: const Icon(Icons.palette_rounded),
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const SettingsScreen())),
          ),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'profile') {
                Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const ProfileScreen()));
              } else if (v == 'settings') {
                Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const SettingsScreen()));
              } else if (v == 'out') {
                _logout();
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'profile', child: Text('ملفي الشخصي')),
              PopupMenuItem(value: 'settings', child: Text('الإعدادات')),
              PopupMenuItem(value: 'out', child: Text('تسجيل الخروج')),
            ],
          ),
        ],
        bottom: TabBar(
          controller: _tabs,
          labelColor: settings.palette.c1,
          indicatorColor: settings.palette.c1,
          tabs: const [
            Tab(text: 'الدردشات'),
            Tab(text: 'الجروبات'),
          ],
        ),
      ),
      floatingActionButton: GestureDetector(
        onTap: _openFabMenu,
        child: Container(
          width: 62,
          height: 62,
          decoration: BoxDecoration(
            gradient: settings.gradient,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                  color: settings.palette.c1.withAlpha(100),
                  blurRadius: 18,
                  offset: const Offset(0, 8))
            ],
          ),
          child: const Icon(Icons.add_rounded, color: Colors.white, size: 32),
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _ChatsTab(stream: _stream),
          const _GroupsTab(),
        ],
      ),
      backgroundColor: cs.surface,
    );
  }
}

class _ChatsTab extends StatelessWidget {
  final Stream<List<Map<String, dynamic>>> stream;
  const _ChatsTab({required this.stream});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: stream,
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
        if (!ready) {
          ProfileCache.load(ids);
        }
        return ValueListenableBuilder<int>(
          valueListenable: ProfileCache.version,
          builder: (context, _, __) {
            final cs = Theme.of(context).colorScheme;
            return ListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 100),
              itemCount: ids.length,
              itemBuilder: (context, i) {
                final id = ids[i];
                final p = ProfileCache.get(id);
                final m = last[id]!;
                final n = unread[id] ?? 0;
                final name = p?.displayName ?? 'مستخدم';
                final preview = msgPreview(m.type, m.content, m.fileName);
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Material(
                    color: cs.surfaceContainerHighest.withAlpha(60),
                    borderRadius: BorderRadius.circular(20),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: p == null
                          ? null
                          : () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => ChatScreen(peer: p))),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            Avatar(
                              name: name,
                              id: id,
                              avatarUrl: p?.avatarUrl,
                              online: p?.isOnline ?? false,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(name,
                                      style: const TextStyle(
                                          fontSize: 16.5,
                                          fontWeight: FontWeight.w700)),
                                  const SizedBox(height: 3),
                                  Text(
                                    (m.senderId == myId ? 'انت: ' : '') + preview,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        color: n > 0
                                            ? cs.onSurface
                                            : cs.onSurface.withAlpha(140),
                                        fontWeight: n > 0
                                            ? FontWeight.w600
                                            : FontWeight.w400),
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
                                        color: n > 0
                                            ? settings.palette.c1
                                            : cs.onSurface.withAlpha(120))),
                                const SizedBox(height: 6),
                                if (n > 0)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                        gradient: settings.gradient,
                                        borderRadius:
                                            BorderRadius.circular(12)),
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
          },
        );
      },
    );
  }
}

class _GroupsTab extends StatefulWidget {
  const _GroupsTab();
  @override
  State<_GroupsTab> createState() => _GroupsTabState();
}

class _GroupsTabState extends State<_GroupsTab> {
  List<Group> groups = [];
  bool loading = true;
  StreamSubscription? _sub;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _load();
    _sub = sb.from('group_members').stream(primaryKey: ['group_id', 'user_id'])
        .listen((_) {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 400), _load);
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final rows = await sb
          .from('group_members')
          .select('group_id, groups(*)')
          .eq('user_id', myId);
      final list = <Group>[];
      for (final r in rows) {
        final g = r['groups'];
        if (g is Map) list.add(Group.fromMap(Map<String, dynamic>.from(g)));
      }
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      if (mounted) setState(() => groups = list);
    } catch (_) {}
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (loading) return const Center(child: CircularProgressIndicator());
    if (groups.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.groups_rounded,
                size: 72, color: settings.palette.c1.withAlpha(160)),
            const SizedBox(height: 14),
            const Text('لسه مفيش جروبات',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            const Text('دوس على + تحت واعمل مجموعة جديدة'),
          ],
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 100),
      itemCount: groups.length,
      itemBuilder: (context, i) {
        final g = groups[i];
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Material(
            color: cs.surfaceContainerHighest.withAlpha(60),
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => GroupChatScreen(group: g)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Avatar(
                      name: g.name,
                      id: g.id,
                      avatarUrl: g.avatarUrl,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(g.name,
                              style: const TextStyle(
                                  fontSize: 16.5, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 3),
                          Text(g.description ?? 'اضغط لفتح الجروب',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  color: cs.onSurface.withAlpha(140))),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_left_rounded,
                        color: cs.onSurface.withAlpha(120)),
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
              size: 72, color: settings.palette.c1.withAlpha(160)),
          const SizedBox(height: 14),
          const Text('لسه مفيش محادثات',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          const Text('دوس على + تحت وابحث عن صاحبك'),
        ],
      ),
    );
  }
}
