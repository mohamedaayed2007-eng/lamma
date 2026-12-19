import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core.dart';
import '../services/notifications.dart';
import '../theme.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _name = TextEditingController();
  Profile? _me;
  bool _loading = true, _saving = false, _uploading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final row = await sb
          .from('profiles')
          .select()
          .eq('id', myId)
          .single();
      final p = Profile.fromMap(row);
      ProfileCache.put(p);
      _name.text = p.displayName;
      if (mounted) setState(() => _me = p);
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _pickAvatar(ImageSource source) async {
    try {
      final x = await ImagePicker()
          .pickImage(source: source, maxWidth: 900, imageQuality: 85);
      if (x == null) return;
      setState(() => _uploading = true);
      final bytes = await x.readAsBytes();
      final path = '$myId/avatar_${DateTime.now().microsecondsSinceEpoch}.jpg';
      await sb.storage.from('avatars').uploadBinary(path, bytes,
          fileOptions: const FileOptions(contentType: 'image/jpeg', upsert: true));
      final url = sb.storage.from('avatars').getPublicUrl(path);
      await sb.from('profiles').update({'avatar_url': url}).eq('id', myId);
      final p = Profile(
        id: myId,
        username: _me?.username ?? '',
        displayName: _name.text.trim().isEmpty
            ? (_me?.displayName ?? 'مستخدم')
            : _name.text.trim(),
        avatarUrl: url,
        isOnline: _me?.isOnline ?? true,
        lastSeen: _me?.lastSeen,
      );
      ProfileCache.put(p);
      if (mounted) setState(() => _me = p);
      if (mounted) showToast(context, 'الصورة اتغيرت');
    } catch (_) {
      if (mounted) showToast(context, 'الصورة ماترفعتش، جرب تاني');
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      showToast(context, 'الاسم مينفعش يكون فاضي');
      return;
    }
    setState(() => _saving = true);
    try {
      await sb.from('profiles').update({'display_name': name}).eq('id', myId);
      final p = Profile(
        id: myId,
        username: _me?.username ?? '',
        displayName: name,
        avatarUrl: _me?.avatarUrl,
        isOnline: _me?.isOnline ?? true,
        lastSeen: _me?.lastSeen,
      );
      ProfileCache.put(p);
      if (mounted) {
        setState(() => _me = p);
        showToast(context, 'الاسم اتعدل');
      }
    } catch (_) {
      if (mounted) showToast(context, 'الاسم ماتعدلش، جرب تاني');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _changePhotoSheet() {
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
                leading: const Icon(Icons.photo_library_rounded),
                title: const Text('من المعرض'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickAvatar(ImageSource.gallery);
                },
              ),
              ListTile(
                leading: const Icon(Icons.camera_alt_rounded),
                title: const Text('من الكاميرا'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickAvatar(ImageSource.camera);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _logout() async {
    await Notifications.clearToken();
    await PresenceService.offline();
    await sb.auth.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final me = _me;
    return Scaffold(
      appBar: AppBar(
        title: const Text('ملفي الشخصي', style: TextStyle(fontSize: 22)),
        actions: [
          IconButton(
            tooltip: 'تسجيل الخروج',
            icon: const Icon(Icons.logout_rounded),
            onPressed: _logout,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 40),
              children: [
                Center(
                  child: GestureDetector(
                    onTap: _uploading ? null : _changePhotoSheet,
                    child: Stack(
                      children: [
                        Avatar(
                          name: _name.text.isEmpty ? '؟' : _name.text,
                          id: myId,
                          size: 120,
                          avatarUrl: me?.avatarUrl,
                        ),
                        if (_uploading)
                          const Positioned.fill(
                            child: Center(child: CircularProgressIndicator()),
                          ),
                        Positioned(
                          bottom: 2,
                          right: 2,
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              gradient: settings.gradient,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.camera_alt_rounded,
                                color: Colors.white, size: 18),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Center(
                  child: TextButton(
                    onPressed: _uploading ? null : _changePhotoSheet,
                    child: const Text('تغيير الصورة الشخصية'),
                  ),
                ),
                Text('@${me?.username ?? ''}',
                    textDirection: TextDirection.ltr,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: cs.onSurface.withAlpha(140))),
                const SizedBox(height: 26),
                Text('الاسم اللي هيظهر للناس',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: cs.onSurface.withAlpha(160))),
                const SizedBox(height: 8),
                TextField(
                  controller: _name,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'اسمك',
                    prefixIcon: const Icon(Icons.person_rounded),
                    filled: true,
                    fillColor: cs.surfaceContainerHighest.withAlpha(110),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                GradButton(label: 'حفظ الاسم', busy: _saving, onTap: _save),
              ],
            ),
    );
  }
}
