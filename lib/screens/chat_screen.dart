import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core.dart';
import '../theme.dart';

class ChatScreen extends StatefulWidget {
  final Profile peer;
  const ChatScreen({super.key, required this.peer});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _ctrl = TextEditingController();
  late final Stream<List<Map<String, dynamic>>> _stream = sb
      .from('messages')
      .stream(primaryKey: ['id'])
      .order('created_at', ascending: false)
      .limit(1000);
  bool _marking = false, _sending = false, _hasText = false;

  @override
  void initState() {
    super.initState();
    _ctrl.addListener(() {
      final h = _ctrl.text.trim().isNotEmpty;
      if (h != _hasText) setState(() => _hasText = h);
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _toast(String s) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(s), behavior: SnackBarBehavior.floating));
  }

  Future<void> _send({String? text, String? imageUrl}) async {
    try {
      await sb.from('messages').insert({
        'receiver_id': widget.peer.id,
        if (text != null) 'content': text,
        if (imageUrl != null) 'image_url': imageUrl,
      });
    } catch (_) {
      _toast('الرسالة ماتبعتتش، اتأكد من النت');
    }
  }

  void _sendText() {
    final t = _ctrl.text.trim();
    if (t.isEmpty) return;
    _ctrl.clear();
    _send(text: t);
  }

  Future<void> _pickImage() async {
    final x = await ImagePicker()
        .pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 80);
    if (x == null) return;
    setState(() => _sending = true);
    try {
      final bytes = await x.readAsBytes();
      final path = '$myId/${DateTime.now().microsecondsSinceEpoch}.jpg';
      await sb.storage.from('chat-images').uploadBinary(path, bytes,
          fileOptions: const FileOptions(contentType: 'image/jpeg'));
      final url = sb.storage.from('chat-images').getPublicUrl(path);
      await _send(imageUrl: url);
    } catch (_) {
      _toast('الصورة ماترفعتش، جرب تاني');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _markRead(List<Msg> ms) async {
    if (_marking) return;
    final has = ms.any((m) => m.receiverId == myId && m.readAt == null);
    if (!has) return;
    _marking = true;
    try {
      await sb
          .from('messages')
          .update({'read_at': DateTime.now().toUtc().toIso8601String()})
          .eq('sender_id', widget.peer.id)
          .eq('receiver_id', myId)
          .isFilter('read_at', null);
    } catch (_) {
      // ignore
    } finally {
      _marking = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final peer = widget.peer;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            Avatar(name: peer.displayName, id: peer.id, size: 40),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(peer.displayName,
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                Text('@${peer.username}',
                    textDirection: TextDirection.ltr,
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                        color: cs.onSurface.withAlpha(140))),
              ],
            ),
          ],
        ),
      ),
      body: Column(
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
                WidgetsBinding.instance.addPostFrameCallback((_) => _markRead(all));
                if (all.isEmpty) {
                  return const Center(child: Text('ابدأ المحادثة، قول أهلاً 👋'));
                }
                return ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                  itemCount: all.length,
                  itemBuilder: (context, i) {
                    final m = all[i];
                    final older = i + 1 < all.length ? all[i + 1] : null;
                    final showDay =
                        older == null || !sameDay(older.createdAt, m.createdAt);
                    return Column(
                      children: [
                        if (showDay) _DayChip(fmtDay(m.createdAt)),
                        _Bubble(key: ValueKey(m.id), m: m, mine: m.senderId == myId),
                      ],
                    );
                  },
                );
              },
            ),
          ),
          if (_sending) const LinearProgressIndicator(minHeight: 2),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerHighest.withAlpha(120),
                        borderRadius: BorderRadius.circular(26),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.image_rounded),
                            color: kViolet,
                            onPressed: _sending ? null : _pickImage,
                          ),
                          Expanded(
                            child: TextField(
                              controller: _ctrl,
                              minLines: 1,
                              maxLines: 5,
                              textInputAction: TextInputAction.newline,
                              decoration: const InputDecoration(
                                hintText: 'اكتب رسالة...',
                                border: InputBorder.none,
                                contentPadding: EdgeInsets.symmetric(vertical: 12),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: _hasText ? _sendText : null,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        gradient: _hasText ? kGradient : null,
                        color: _hasText ? null : cs.surfaceContainerHighest,
                        shape: BoxShape.circle,
                      ),
                      child: Transform.flip(
                        flipX: true,
                        child: Icon(Icons.send_rounded,
                            color: _hasText ? Colors.white : cs.onSurface.withAlpha(100)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DayChip extends StatelessWidget {
  final String text;
  const _DayChip(this.text);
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

class _Bubble extends StatelessWidget {
  final Msg m;
  final bool mine;
  const _Bubble({super.key, required this.m, required this.mine});

  void _openImage(BuildContext context, String url) {
    showDialog(
      context: context,
      builder: (_) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            InteractiveViewer(
              child: Center(child: CachedNetworkImage(imageUrl: url)),
            ),
            Positioned(
              top: 40,
              right: 12,
              child: IconButton(
                icon: const Icon(Icons.close_rounded, color: Colors.white, size: 30),
                onPressed: () => Navigator.pop(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final textColor = mine ? Colors.white : cs.onSurface;
    final radius = BorderRadius.only(
      topLeft: const Radius.circular(20),
      topRight: const Radius.circular(20),
      bottomLeft: Radius.circular(mine ? 20 : 5),
      bottomRight: Radius.circular(mine ? 5 : 20),
    );
    final hasImage = m.imageUrl != null;
    final tick = Icon(
      m.readAt != null ? Icons.done_all_rounded : Icons.done_rounded,
      size: 15,
      color: m.readAt != null ? const Color(0xFF7DF9E0) : Colors.white70,
    );

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      builder: (context, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, 14 * (1 - v)), child: child),
      ),
      child: Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: ConstrainedBox(
          constraints:
              BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 2.5),
            padding: EdgeInsets.all(hasImage ? 4 : 0),
            decoration: BoxDecoration(
              gradient: mine ? kGradient : null,
              color: mine ? null : (dark ? const Color(0xFF1E2029) : Colors.white),
              borderRadius: radius,
              boxShadow: mine || dark
                  ? null
                  : [
                      BoxShadow(
                          color: Colors.black.withAlpha(14),
                          blurRadius: 6,
                          offset: const Offset(0, 2))
                    ],
            ),
            child: Padding(
              padding: hasImage
                  ? EdgeInsets.zero
                  : const EdgeInsets.fromLTRB(14, 9, 14, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (hasImage)
                    GestureDetector(
                      onTap: () => _openImage(context, m.imageUrl!),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: CachedNetworkImage(
                          imageUrl: m.imageUrl!,
                          fit: BoxFit.cover,
                          placeholder: (c, u) => const SizedBox(
                              height: 180,
                              child: Center(child: CircularProgressIndicator())),
                          errorWidget: (c, u, e) => const SizedBox(
                              height: 120,
                              child: Center(child: Icon(Icons.broken_image_rounded))),
                        ),
                      ),
                    ),
                  if (m.content != null && m.content!.isNotEmpty)
                    Padding(
                      padding: EdgeInsets.fromLTRB(hasImage ? 10 : 0, hasImage ? 6 : 0,
                          hasImage ? 10 : 0, 0),
                      child: Text(m.content!,
                          style: TextStyle(color: textColor, fontSize: 16, height: 1.35)),
                    ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                        hasImage ? 10 : 0, 2, hasImage ? 10 : 0, hasImage ? 4 : 0),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(fmtTime(m.createdAt),
                              style: TextStyle(
                                  fontSize: 11,
                                  color: mine
                                      ? Colors.white70
                                      : cs.onSurface.withAlpha(120))),
                          if (mine) ...[const SizedBox(width: 4), tick],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
