import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core.dart';
import '../theme.dart';

typedef SendCallback = Future<void> Function(Map<String, dynamic> data);

class Composer extends StatefulWidget {
  final SendCallback onSend;
  final String hint;
  const Composer({
    super.key,
    required this.onSend,
    this.hint = 'اكتب رسالة...',
  });
  @override
  State<Composer> createState() => _ComposerState();
}

class _ComposerState extends State<Composer> {
  final _ctrl = TextEditingController();
  final _rec = AudioRecorder();
  bool _hasText = false, _busy = false, _recording = false;
  int _recSeconds = 0;
  Timer? _recTimer;
  String? _recPath;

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
    _recTimer?.cancel();
    try {
      _rec.dispose();
    } catch (_) {}
    _ctrl.dispose();
    super.dispose();
  }

  void _toast(String s) {
    if (mounted) showToast(context, s);
  }

  Future<String> _upload(String bucket, Uint8List bytes, String ext,
      String contentType) async {
    final path = '$myId/${DateTime.now().microsecondsSinceEpoch}.$ext';
    await sb.storage.from(bucket).uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: contentType, upsert: true),
        );
    return sb.storage.from(bucket).getPublicUrl(path);
  }

  Future<void> _sendData(Map<String, dynamic> data) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.onSend(data);
    } catch (_) {
      _toast('الرسالة ماتبعتتش، اتأكد من النت');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _sendText() {
    final t = _ctrl.text.trim();
    if (t.isEmpty || _busy) return;
    _ctrl.clear();
    _sendData({'content': t});
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      if (source == ImageSource.camera) {
        try {
          await Permission.camera.request();
        } catch (_) {}
      }
      final x = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1600,
        imageQuality: 80,
      );
      if (x == null) return;
      setState(() => _busy = true);
      final bytes = await x.readAsBytes();
      final url = await _upload('chat-images', bytes, 'jpg', 'image/jpeg');
      await widget.onSend({'type': 'image', 'image_url': url});
    } catch (_) {
      _toast('الصورة ماترفعتش، جرب تاني');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickVideo(ImageSource source) async {
    try {
      final x = await ImagePicker().pickVideo(
        source: source,
        maxDuration: const Duration(seconds: 60),
      );
      if (x == null) return;
      setState(() => _busy = true);
      final bytes = await x.readAsBytes();
      final url = await _upload('chat-videos', bytes, 'mp4', 'video/mp4');
      await widget.onSend({'type': 'video', 'media_url': url});
    } catch (_) {
      _toast('الفيديو ماترفعتش، جرب تاني');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickFile() async {
    try {
      final res = await FilePicker.platform.pickFiles(withData: true);
      if (res == null || res.files.isEmpty) return;
      final f = res.files.single;
      Uint8List? bytes = f.bytes;
      if (bytes == null && f.path != null) {
        bytes = await File(f.path!).readAsBytes();
      }
      if (bytes == null) return;
      setState(() => _busy = true);
      final name = f.name;
      final ext = name.contains('.') ? name.split('.').last : 'bin';
      final url = await _upload('chat-files', bytes, ext, 'application/octet-stream');
      await widget.onSend({
        'type': 'file',
        'media_url': url,
        'file_name': name,
      });
    } catch (_) {
      _toast('الملف ماترفعش، جرب تاني');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendLocation() async {
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) {
        _toast('فعّل خدمات الموقع الأول');
        return;
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        _toast('محتاج إذن الموقع');
        return;
      }
      setState(() => _busy = true);
      final pos = await Geolocator.getCurrentPosition(
        locationSettings:
            const LocationSettings(accuracy: LocationAccuracy.high),
      );
      await widget.onSend({
        'type': 'location',
        'latitude': pos.latitude,
        'longitude': pos.longitude,
      });
    } catch (_) {
      _toast('مش قادر يجيب الموقع');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _startRecording() async {
    if (_recording || _busy) return;
    try {
      final ok = await _rec.hasPermission();
      if (!ok) {
        _toast('محتاج إذن المايك');
        return;
      }
      final dir = await getTemporaryDirectory();
      final path =
          '${dir.path}/lamma_voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
      await _rec.start(const RecordConfig(encoder: AudioEncoder.aacLc), path: path);
      setState(() {
        _recording = true;
        _recSeconds = 0;
        _recPath = path;
      });
      _recTimer?.cancel();
      _recTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() => _recSeconds++);
      });
    } catch (_) {
      _toast('مش قادر يبدأ التسجيل');
    }
  }

  Future<void> _stopRecording({required bool send}) async {
    _recTimer?.cancel();
    String? path;
    try {
      path = await _rec.stop();
    } catch (_) {}
    final secs = _recSeconds;
    final tmp = _recPath;
    if (mounted) {
      setState(() {
        _recording = false;
        _recPath = null;
      });
    }
    if (!send) {
      try {
        if (tmp != null) await File(tmp).delete();
      } catch (_) {}
      return;
    }
    if (path == null || secs < 1) {
      _toast('التسجيل قصير جدًا');
      return;
    }
    setState(() => _busy = true);
    try {
      final bytes = await File(path).readAsBytes();
      final url = await _upload('chat-voices', bytes, 'm4a', 'audio/mp4');
      await widget.onSend({
        'type': 'audio',
        'media_url': url,
        'duration': secs,
      });
    } catch (_) {
      _toast('الرسالة الصوتية ماتبعتتش، جرب تاني');
    } finally {
      if (mounted) setState(() => _busy = false);
      try {
        final f = File(path);
        if (await f.exists()) await f.delete();
      } catch (_) {}
    }
  }

  void _showPlusSheet() {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        Widget item(IconData icon, String label, Color color, VoidCallback tap) {
          return Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () {
                Navigator.pop(ctx);
                Future.delayed(const Duration(milliseconds: 150), tap);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 16),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest.withAlpha(90),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  children: [
                    Icon(icon, color: color, size: 30),
                    const SizedBox(height: 6),
                    Text(label,
                        style: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ),
          );
        }

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(children: [
                  item(Icons.photo_library_rounded, 'معرض الصور',
                      const Color(0xFF7B5CFF), () => _pickImage(ImageSource.gallery)),
                  const SizedBox(width: 10),
                  item(Icons.camera_alt_rounded, 'الكاميرا',
                      const Color(0xFFFF6B9A), () => _pickImage(ImageSource.camera)),
                  const SizedBox(width: 10),
                  item(Icons.videocam_rounded, 'فيديو',
                      const Color(0xFFFF9A5C),
                      () => _pickVideo(ImageSource.gallery)),
                ]),
                const SizedBox(height: 10),
                Row(children: [
                  item(Icons.mic_rounded, 'تسجيل صوتي',
                      const Color(0xFF00C2A8), _startRecording),
                  const SizedBox(width: 10),
                  item(Icons.attach_file_rounded, 'ملف',
                      const Color(0xFF4F7BFF), _pickFile),
                  const SizedBox(width: 10),
                  item(Icons.location_on_rounded, 'موقعي',
                      const Color(0xFFEF4444), _sendLocation),
                ]),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SafeArea(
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
                child: _recording
                    ? Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Row(
                          children: [
                            IconButton(
                              icon: const Icon(Icons.delete_outline_rounded),
                              color: const Color(0xFFEF4444),
                              onPressed: () => _stopRecording(send: false),
                            ),
                            const Icon(Icons.fiber_manual_record,
                                color: Color(0xFFEF4444), size: 14),
                            const SizedBox(width: 6),
                            Text(fmtDuration(_recSeconds),
                                textDirection: TextDirection.ltr,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700)),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text('جاري التسجيل...',
                                  style: TextStyle(
                                      color: cs.onSurface.withAlpha(150),
                                      fontSize: 13)),
                            ),
                            IconButton(
                              icon: const Icon(Icons.send_rounded),
                              color: settings.palette.c1,
                              onPressed: () => _stopRecording(send: true),
                            ),
                          ],
                        ),
                      )
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.add_circle_outline_rounded),
                            color: settings.palette.c1,
                            onPressed: _busy ? null : _showPlusSheet,
                          ),
                          Expanded(
                            child: TextField(
                              controller: _ctrl,
                              minLines: 1,
                              maxLines: 5,
                              textInputAction: TextInputAction.newline,
                              decoration: InputDecoration(
                                hintText: widget.hint,
                                border: InputBorder.none,
                                contentPadding:
                                    const EdgeInsets.symmetric(vertical: 12),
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
              onTap: _busy
                  ? null
                  : _recording
                      ? () => _stopRecording(send: true)
                      : _hasText
                          ? _sendText
                          : _startRecording,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  gradient: (_hasText || _recording) ? settings.gradient : null,
                  color: (_hasText || _recording)
                      ? null
                      : cs.surfaceContainerHighest,
                  shape: BoxShape.circle,
                ),
                child: _busy
                    ? const Padding(
                        padding: EdgeInsets.all(14),
                        child: CircularProgressIndicator(
                            strokeWidth: 2.5, color: Colors.white),
                      )
                    : _recording
                        ? const Icon(Icons.stop_rounded, color: Colors.white)
                        : _hasText
                            ? Transform.flip(
                                flipX: true,
                                child: const Icon(Icons.send_rounded,
                                    color: Colors.white),
                              )
                            : Icon(Icons.mic_rounded,
                                color: cs.onSurface.withAlpha(130)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
