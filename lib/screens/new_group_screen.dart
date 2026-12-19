import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core.dart';
import '../theme.dart';
import 'group_chat_screen.dart';

class NewGroupScreen extends StatefulWidget {
  const NewGroupScreen({super.key});
  @override
  State<NewGroupScreen> createState() => _NewGroupScreenState();
}

class _NewGroupScreenState extends State<NewGroupScreen> {
  final _name = TextEditingController();
  final _search = TextEditingController();
  List<Profile> all = [];
  final Set<String> selected = {};
  bool loading = true, creating = false;
  String? _avatarUrl;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final rows = await sb
          .from('profiles')
          .select()
          .neq('id', myId)
          .limit(200);
      all = rows.map<Profile>(Profile.fromMap).toList();
    } catch (_) {}
    if (mounted) setState(() => loading = false);
  }

  Future<void> _pickAvatar() async {
    try {
      final x = await ImagePicker()
          .pickImage(source: ImageSource.gallery, maxWidth: 800, imageQuality: 80);
      if (x == null) return;
      final bytes = await x.readAsBytes();
      final path =
          '$myId/group_${DateTime.now().microsecondsSinceEpoch}.jpg';
      await sb.storage.from('avatars').uploadBinary(path, bytes,
          fileOptions: const FileOptions(contentType: 'image/jpeg', upsert: true));
      setState(() => _avatarUrl = sb.storage.from('avatars').getPublicUrl(path));
    } catch (_) {
      if (mounted) showToast(context, 'الصورة ماترفعتش');
    }
  }

  Future<void> _create() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      showToast(context, 'اكتب اسم للجروب');
      return;
    }
    if (selected.isEmpty) {
      showToast(context, 'اختار عضو واحد على الأقل');
      return;
    }
    setState(() => creating = true);
    try {
      final g = await sb.from('groups').insert({
        'name': name,
        'created_by': myId,
        if (_avatarUrl != null) 'avatar_url': _avatarUrl,
      }).select().single();
      final gid = g['id'] as String;
      await sb.from('group_members').insert({
        'group_id': gid,
        'user_id': myId,
        'role': 'admin',
      });
      await sb.from('group_members').insert(
        selected.map((id) => {'group_id': gid, 'user_id': id}).toList(),
      );
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => GroupChatScreen(group: Group.fromMap(g)),
        ),
      );
    } catch (_) {
      if (mounted) showToast(context, 'الجروب ماتعملش، جرب تاني');
    } finally {
      if (mounted) setState(() => creating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final q = _search.text.trim().toLowerCase();
    final shown = q.isEmpty
        ? all
        : all
            .where((p) =>
                p.displayName.toLowerCase().contains(q) ||
                p.username.toLowerCase().contains(q))
            .toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('جروب جديد', style: TextStyle(fontSize: 22)),
        actions: [
          Padding(
            padding: const EdgeInsets.only(left: 12),
            child: TextButton(
              onPressed: creating ? null : _create,
              child: creating
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('إنشاء',
                      style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Row(
              children: [
                GestureDetector(
                  onTap: _pickAvatar,
                  child: Stack(
                    children: [
                      Avatar(
                        name: _name.text.isEmpty ? 'ج' : _name.text,
                        id: 'group',
                        size: 56,
                        avatarUrl: _avatarUrl,
                      ),
                      Positioned(
                        bottom: 0,
                        right: 0,
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: settings.palette.c1,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.camera_alt_rounded,
                              color: Colors.white, size: 14),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _name,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'اسم الجروب',
                      filled: true,
                      fillColor: cs.surfaceContainerHighest.withAlpha(110),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'ابحث عن أعضاء',
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: cs.surfaceContainerHighest.withAlpha(110),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          if (selected.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Align(
                alignment: Alignment.centerRight,
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: selected.map((id) {
                    final p = all.firstWhere(
                      (e) => e.id == id,
                      orElse: () => Profile(id: id, username: '', displayName: 'عضو'),
                    );
                    return Chip(
                      label: Text(p.displayName, style: const TextStyle(fontSize: 12)),
                      onDeleted: () => setState(() => selected.remove(id)),
                    );
                  }).toList(),
                ),
              ),
            ),
          if (loading) const LinearProgressIndicator(minHeight: 2),
          Expanded(
            child: shown.isEmpty
                ? Center(
                    child: Text(loading ? '' : 'مفيش نتايج',
                        style: TextStyle(color: cs.onSurface.withAlpha(140))))
                : ListView.builder(
                    itemCount: shown.length,
                    itemBuilder: (c, i) {
                      final p = shown[i];
                      final sel = selected.contains(p.id);
                      return ListTile(
                        leading: Avatar(
                          name: p.displayName,
                          id: p.id,
                          size: 46,
                          avatarUrl: p.avatarUrl,
                        ),
                        title: Text(p.displayName,
                            style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text('@${p.username}',
                            textDirection: TextDirection.ltr,
                            textAlign: TextAlign.start),
                        trailing: Icon(
                          sel
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_unchecked_rounded,
                          color: sel
                              ? settings.palette.c1
                              : cs.onSurface.withAlpha(100),
                        ),
                        onTap: () => setState(() {
                          if (sel) {
                            selected.remove(p.id);
                          } else {
                            selected.add(p.id);
                          }
                        }),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
