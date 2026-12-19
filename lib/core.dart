import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'theme.dart';

SupabaseClient get sb => Supabase.instance.client;
String get myId => sb.auth.currentUser!.id;
final navigatorKey = GlobalKey<NavigatorState>();

String isoNow() => DateTime.now().toUtc().toIso8601String();

/// نوع الرسالة: text / image / audio / video / file / location
String msgTypeOf(Map<String, dynamic> m) {
  final t = m['type'] as String?;
  if (t != null && t.isNotEmpty) return t;
  if (m['image_url'] != null) return 'image';
  return 'text';
}

class Profile {
  final String id, username, displayName;
  final String? avatarUrl;
  final bool isOnline;
  final DateTime? lastSeen;
  Profile({
    required this.id,
    required this.username,
    required this.displayName,
    this.avatarUrl,
    this.isOnline = false,
    this.lastSeen,
  });
  factory Profile.fromMap(Map<String, dynamic> m) => Profile(
        id: m['id'],
        username: m['username'] ?? '',
        displayName: m['display_name'] ?? m['username'] ?? 'مستخدم',
        avatarUrl: m['avatar_url'],
        isOnline: m['is_online'] == true,
        lastSeen: m['last_seen'] == null
            ? null
            : DateTime.tryParse(m['last_seen'].toString())?.toLocal(),
      );
}

class Msg {
  final String id, senderId, receiverId;
  final String type;
  final String? content, imageUrl, mediaUrl, fileName;
  final int? duration;
  final double? latitude, longitude;
  final DateTime createdAt;
  final DateTime? readAt, deliveredAt;

  Msg({
    required this.id,
    required this.senderId,
    required this.receiverId,
    this.type = 'text',
    this.content,
    this.imageUrl,
    this.mediaUrl,
    this.fileName,
    this.duration,
    this.latitude,
    this.longitude,
    required this.createdAt,
    this.readAt,
    this.deliveredAt,
  });

  factory Msg.fromMap(Map<String, dynamic> m) => Msg(
        id: m['id'],
        senderId: m['sender_id'],
        receiverId: m['receiver_id'] ?? '',
        type: msgTypeOf(m),
        content: m['content'],
        imageUrl: m['image_url'],
        mediaUrl: m['media_url'],
        fileName: m['file_name'],
        duration: (m['duration'] as num?)?.toInt(),
        latitude: (m['latitude'] as num?)?.toDouble(),
        longitude: (m['longitude'] as num?)?.toDouble(),
        createdAt: DateTime.parse(m['created_at']).toLocal(),
        readAt: m['read_at'] == null
            ? null
            : DateTime.parse(m['read_at']).toLocal(),
        deliveredAt: m['delivered_at'] == null
            ? null
            : DateTime.parse(m['delivered_at']).toLocal(),
      );
}

class Group {
  final String id, name;
  final String? avatarUrl, description;
  final String createdBy;
  final DateTime createdAt;
  Group({
    required this.id,
    required this.name,
    this.avatarUrl,
    this.description,
    this.createdBy = '',
    required this.createdAt,
  });
  factory Group.fromMap(Map<String, dynamic> m) => Group(
        id: m['id'],
        name: m['name'] ?? 'جروب',
        avatarUrl: m['avatar_url'],
        description: m['description'],
        createdBy: m['created_by'] ?? '',
        createdAt: m['created_at'] == null
            ? DateTime.now()
            : DateTime.parse(m['created_at']).toLocal(),
      );
}

class ProfileCache {
  static final _m = <String, Profile>{};
  static final version = ValueNotifier<int>(0);
  static Profile? get(String id) => _m[id];
  static void put(Profile p) {
    _m[p.id] = p;
    version.value++;
  }

  static void clear() => _m.clear();
  static Future<void> load(Iterable<String> ids) async {
    final missing = ids.where((i) => !_m.containsKey(i)).toList();
    if (missing.isEmpty) return;
    try {
      final rows = await sb.from('profiles').select().inFilter('id', missing);
      for (final r in rows) {
        _m[r['id']] = Profile.fromMap(r);
      }
      version.value++;
    } catch (_) {}
  }
}

String fmtTime(DateTime t) {
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  final m = t.minute.toString().padLeft(2, '0');
  return '$h:$m ${t.hour < 12 ? 'ص' : 'م'}';
}

bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

String fmtDay(DateTime t) {
  final now = DateTime.now();
  if (sameDay(t, now)) return 'النهاردة';
  if (sameDay(t, now.subtract(const Duration(days: 1)))) return 'امبارح';
  return '${t.day}/${t.month}/${t.year}';
}

String fmtListTime(DateTime t) {
  final now = DateTime.now();
  if (sameDay(t, now)) return fmtTime(t);
  if (sameDay(t, now.subtract(const Duration(days: 1)))) return 'امبارح';
  return '${t.day}/${t.month}';
}

String fmtLastSeen(DateTime? t) {
  if (t == null) return 'آخر ظهور غير معروف';
  final now = DateTime.now();
  final diff = now.difference(t);
  if (diff.inMinutes < 1) return 'آخر ظهور الآن';
  if (diff.inMinutes < 60) return 'آخر ظهور قبل ${diff.inMinutes} دقيقة';
  if (sameDay(t, now)) return 'آخر ظهور ${fmtTime(t)}';
  if (sameDay(t, now.subtract(const Duration(days: 1)))) {
    return 'آخر ظهور امبارح ${fmtTime(t)}';
  }
  return 'آخر ظهور ${t.day}/${t.month}/${t.year}';
}

String fmtDuration(int? seconds) {
  final s = seconds ?? 0;
  final m = (s ~/ 60).toString().padLeft(2, '0');
  final r = (s % 60).toString().padLeft(2, '0');
  return '$m:$r';
}

/// نص مختصر للرسالة يظهر في قائمة المحادثات والإشعارات
String msgPreview(String type, String? content, String? fileName) {
  switch (type) {
    case 'image':
      return '📷 صورة';
    case 'video':
      return '🎥 فيديو';
    case 'audio':
      return '🎤 رسالة صوتية';
    case 'file':
      return '📎 ${fileName ?? 'ملف'}';
    case 'location':
      return '📍 موقع';
    default:
      return content ?? '';
  }
}

const _palettes = [
  [Color(0xFF7B5CFF), Color(0xFF4F7BFF)],
  [Color(0xFFFF6B9A), Color(0xFFFF9A5C)],
  [Color(0xFF00C2A8), Color(0xFF4FC3F7)],
  [Color(0xFFFFB347), Color(0xFFFF6B6B)],
  [Color(0xFF9B5DE5), Color(0xFFF15BB5)],
  [Color(0xFF2EC4B6), Color(0xFF6C4DFF)],
];

class Avatar extends StatelessWidget {
  final String name, id;
  final double size;
  final String? avatarUrl;
  final bool? online;
  const Avatar({
    super.key,
    required this.name,
    required this.id,
    this.size = 52,
    this.avatarUrl,
    this.online,
  });

  @override
  Widget build(BuildContext context) {
    final colors = _palettes[id.hashCode.abs() % _palettes.length];
    final letter =
        name.isEmpty ? '?' : String.fromCharCode(name.runes.first).toUpperCase();
    final img = (avatarUrl != null && avatarUrl!.isNotEmpty)
        ? ClipOval(
            child: CachedNetworkImage(
              imageUrl: avatarUrl!,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorWidget: (c, u, e) => _letterBox(letter, colors),
              placeholder: (c, u) => _letterBox(letter, colors),
            ),
          )
        : _letterBox(letter, colors);
    if (online == null) return img;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        img,
        if (online!)
          Positioned(
            bottom: 0,
            right: 0,
            child: Container(
              width: size * 0.28,
              height: size * 0.28,
              decoration: BoxDecoration(
                color: const Color(0xFF22C55E),
                shape: BoxShape.circle,
                border: Border.all(
                    color: Theme.of(context).scaffoldBackgroundColor, width: 2),
              ),
            ),
          ),
      ],
    );
  }

  Widget _letterBox(String letter, List<Color> colors) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
              colors: colors,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight),
        ),
        child: Text(letter,
            style: TextStyle(
                color: Colors.white,
                fontSize: size * 0.42,
                fontWeight: FontWeight.w800)),
      );
}

class GradButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool busy;
  const GradButton({super.key, required this.label, this.onTap, this.busy = false});

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onTap == null ? 0.6 : 1,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: busy ? null : onTap,
          child: Ink(
            height: 54,
            decoration: BoxDecoration(
                gradient: settings.gradient,
                borderRadius: BorderRadius.circular(16)),
            child: Center(
              child: busy
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                          strokeWidth: 2.5, color: Colors.white))
                  : Text(label,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w700)),
            ),
          ),
        ),
      ),
    );
  }
}

void showToast(BuildContext context, String s) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(s)));
}
