import 'package:flutter/material.dart';
import '../core.dart';
import 'chat_screen.dart';

class NewChatScreen extends StatefulWidget {
  const NewChatScreen({super.key});
  @override
  State<NewChatScreen> createState() => _NewChatScreenState();
}

class _NewChatScreenState extends State<NewChatScreen> {
  List<Profile> results = [];
  bool loading = false;
  String q = '';

  Future<void> _search(String raw) async {
    final query = raw.trim().replaceAll(RegExp(r'[%,()]'), '');
    q = query;
    if (query.isEmpty) {
      setState(() => results = []);
      return;
    }
    setState(() => loading = true);
    try {
      final rows = await sb
          .from('profiles')
          .select()
          .or('username.ilike.%$query%,display_name.ilike.%$query%')
          .neq('id', myId)
          .limit(20);
      if (q != query) return;
      final list = rows.map<Profile>(Profile.fromMap).toList();
      for (final p in list) {
        ProfileCache.put(p);
      }
      setState(() => results = list);
    } catch (_) {
      // ignore
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('محادثة جديدة', style: TextStyle(fontSize: 22))),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              autofocus: true,
              onChanged: _search,
              decoration: InputDecoration(
                hintText: 'ابحث بالاسم أو اسم المستخدم',
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: cs.surfaceContainerHighest.withAlpha(110),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none),
              ),
            ),
          ),
          if (loading) const LinearProgressIndicator(minHeight: 2),
          Expanded(
            child: results.isEmpty
                ? Center(
                    child: Text(q.isEmpty ? 'اكتب اسم صاحبك' : 'مفيش نتايج',
                        style: TextStyle(color: cs.onSurface.withAlpha(140))))
                : ListView.builder(
                    itemCount: results.length,
                    itemBuilder: (c, i) {
                      final p = results[i];
                      return ListTile(
                        leading: Avatar(
                          name: p.displayName,
                          id: p.id,
                          size: 46,
                          avatarUrl: p.avatarUrl,
                          online: p.isOnline,
                        ),
                        title: Text(p.displayName,
                            style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text('@${p.username}',
                            textDirection: TextDirection.ltr,
                            textAlign: TextAlign.start),
                        onTap: () {
                          ProfileCache.put(p);
                          Navigator.pushReplacement(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => ChatScreen(peer: p)));
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
