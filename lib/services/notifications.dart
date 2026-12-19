import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:permission_handler/permission_handler.dart';
import '../config.dart';
import '../core.dart';

@pragma('vm:entry-point')
Future<void> lammaBackgroundHandler(RemoteMessage message) async {
  // الإشعار بيظهر تلقائيًا من النظام لأن الرسالة فيها notification payload.
}

class Notifications {
  static Future<void> init() async {
    try {
      await Permission.notification.request();
    } catch (_) {}
    if (!firebaseConfigured) return;
    try {
      await Firebase.initializeApp(
        options: FirebaseOptions(
          apiKey: fbApiKey,
          appId: fbAppId,
          messagingSenderId: fbMessagingSenderId,
          projectId: fbProjectId,
        ),
      );
      FirebaseMessaging.onBackgroundMessage(lammaBackgroundHandler);
      final fm = FirebaseMessaging.instance;
      await fm.requestPermission(alert: true, badge: true, sound: true);
      fm.onTokenRefresh.listen((t) => saveToken(t));
      FirebaseMessaging.onMessage.listen((m) {
        final n = m.notification;
        final ctx = navigatorKey.currentContext;
        if (n != null && ctx != null) {
          showToast(ctx, '💬 ${n.title ?? 'رسالة جديدة'}: ${n.body ?? ''}');
        }
      });
      await registerToken();
    } catch (_) {
      // Firebase مش متظبطش، التطبيق يكمل عادي.
    }
  }

  static Future<void> registerToken() async {
    if (!firebaseConfigured) return;
    try {
      final t = await FirebaseMessaging.instance.getToken();
      if (t != null) await saveToken(t);
    } catch (_) {}
  }

  static Future<void> saveToken(String t) async {
    try {
      if (sb.auth.currentUser != null) {
        await sb.from('profiles').update({'fcm_token': t}).eq('id', myId);
      }
    } catch (_) {}
  }

  static Future<void> clearToken() async {
    try {
      if (sb.auth.currentUser != null) {
        await sb.from('profiles').update({'fcm_token': null}).eq('id', myId);
      }
    } catch (_) {}
  }

  /// يبعت إشعار للمستلمين. لو Firebase/الدالة مش متظبطين بيفشل بهدوء.
  static Future<void> push({
    required List<String> to,
    required String title,
    required String body,
  }) async {
    final ids = to.where((e) => e.isNotEmpty && e != myId).toList();
    if (ids.isEmpty) return;
    try {
      await sb.functions.invoke('push-on-message', body: {
        'to': ids,
        'title': title,
        'body': body,
      });
    } catch (_) {}
  }
}

class PresenceService {
  static Future<void> online() async {
    try {
      await sb.from('profiles').update({
        'is_online': true,
        'last_seen': isoNow(),
      }).eq('id', myId);
    } catch (_) {}
  }

  static Future<void> offline() async {
    try {
      await sb.from('profiles').update({
        'is_online': false,
        'last_seen': isoNow(),
      }).eq('id', myId);
    } catch (_) {}
  }
}
