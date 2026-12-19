import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'theme.dart';

SupabaseClient get sb => Supabase.instance.client;
String get myId => sb.auth.currentUser!.id;

class Profile {
  final String id, username, displayName;
  Profile({required this.id, required this.username, required this.displayName});
  factory Profile.fromMap(Map<String, dynamic> m) => Profile(
      id: m['id'], username: m['username'], displayName: m['display_name']);
}

class Msg {
  final String id, senderId, receiverId;
  final String? content, imageUrl;
  final DateTime createdAt;
  final DateTime? readAt;
  Msg({
    required this.id,
    required this.senderId,
    required this.receiverId,
    this.content,
    this.imageUrl,
    required this.createdAt,
    this.readAt,
  });
  factory Msg.fromMap(Map<String, dynamic> m) => Msg(
        id: m['id'],
        senderId: m['sender_id'],
        receiverId: m['receiver_id'],
        content: m['content'],
        imageUrl: m['image_url'],
        createdAt: DateTime.parse(m['created_at']).toLocal(),
        readAt: m['read_at'] == null ? null : DateTime.parse(m['read_at']).toLocal(),
      );
}

class ProfileCache {
  static final _m = <String, Profile>{};
  static Profile? get(String id) => _m[id];
  static void put(Profile p) => _m[p.id] = p;
  static Future<void> load(Iterable<String> ids) async {
    final missing = ids.where((i) => !_m.containsKey(i)).toList();
    if (missing.isEmpty) return;
    final rows = await sb.from('profiles').select().inFilter('id', missing);
    for (final r in rows) {
      final p = Profile.fromMap(r);
      _m[p.id] = p;
    }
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
  const Avatar({super.key, required this.name, required this.id, this.size = 52});

  @override
  Widget build(BuildContext context) {
    final colors = _palettes[id.hashCode.abs() % _palettes.length];
    final letter =
        name.isEmpty ? '?' : String.fromCharCode(name.runes.first).toUpperCase();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
            colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
      ),
      child: Text(letter,
          style: TextStyle(
              color: Colors.white,
              fontSize: size * 0.42,
              fontWeight: FontWeight.w800)),
    );
  }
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
                gradient: kGradient, borderRadius: BorderRadius.circular(16)),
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
