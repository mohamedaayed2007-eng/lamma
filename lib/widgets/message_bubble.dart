import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';
import '../core.dart';
import '../theme.dart';

class MessageBubble extends StatelessWidget {
  final Msg m;
  final bool mine;
  final bool showTicks;
  final String? senderName;
  const MessageBubble({
    super.key,
    required this.m,
    required this.mine,
    this.showTicks = true,
    this.senderName,
  });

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
    final hasImage = m.type == 'image' && (m.imageUrl ?? m.mediaUrl) != null;
    final imageUrl = m.imageUrl ?? m.mediaUrl;

    Widget tick;
    if (m.readAt != null) {
      tick = const Icon(Icons.done_all_rounded,
          size: 15, color: Color(0xFF8EEBFF));
    } else if (m.deliveredAt != null) {
      tick = const Icon(Icons.done_all_rounded, size: 15, color: Colors.white70);
    } else {
      tick = const Icon(Icons.done_rounded, size: 15, color: Colors.white70);
    }

    final media = Padding(
      padding: const EdgeInsets.all(4),
      child: _media(context, imageUrl),
    );

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      builder: (context, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(
            offset: Offset(0, 14 * (1 - v)), child: child),
      ),
      child: Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: ConstrainedBox(
          constraints:
              BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 2.5),
            decoration: BoxDecoration(
              gradient: mine ? settings.gradient : null,
              color: mine
                  ? null
                  : (dark ? const Color(0xFF1E2029) : Colors.white),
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!hasImage && (m.type == 'audio' || m.type == 'video' || m.type == 'file' || m.type == 'location'))
                  media,
                if (hasImage)
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: GestureDetector(
                      onTap: () => _openImage(context, imageUrl!),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: CachedNetworkImage(
                          imageUrl: imageUrl!,
                          fit: BoxFit.cover,
                          placeholder: (c, u) => const SizedBox(
                              height: 180,
                              child: Center(child: CircularProgressIndicator())),
                          errorWidget: (c, u, e) => const SizedBox(
                              height: 120,
                              child:
                                  Center(child: Icon(Icons.broken_image_rounded))),
                        ),
                      ),
                    ),
                  ),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                      14, hasImage ? 4 : 9, 14, hasImage || m.type == 'audio' ? 6 : 7),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!mine && senderName != null && senderName!.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 3),
                          child: Text(senderName!,
                              style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: settings.palette.c1)),
                        ),
                      if ((m.content ?? '').isNotEmpty)
                        Text(m.content!,
                            style: TextStyle(
                                color: textColor, fontSize: 16, height: 1.35)),
                      const SizedBox(height: 2),
                      Row(
                        mainAxisAlignment: mine
                            ? MainAxisAlignment.end
                            : MainAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(fmtTime(m.createdAt),
                              style: TextStyle(
                                  fontSize: 11,
                                  color: mine
                                      ? Colors.white70
                                      : cs.onSurface.withAlpha(120))),
                          if (mine && showTicks) ...[
                            const SizedBox(width: 4),
                            tick
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _media(BuildContext context, String? imageUrl) {
    switch (m.type) {
      case 'audio':
        return _AudioPlayer(url: m.mediaUrl ?? '', duration: m.duration);
      case 'video':
        return _VideoPlayer(url: m.mediaUrl ?? '');
      case 'file':
        return InkWell(
          onTap: () => _openUrl(m.mediaUrl ?? ''),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                const Icon(Icons.insert_drive_file_rounded,
                    color: Colors.white, size: 34),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    m.fileName ?? 'ملف',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 14),
                  ),
                ),
              ],
            ),
          ),
        );
      case 'location':
        return InkWell(
          onTap: () {
            final lat = m.latitude ?? 0, lng = m.longitude ?? 0;
            _openUrl('https://www.google.com/maps/search/?api=1&query=$lat,$lng');
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            child: Row(
              children: [
                const Icon(Icons.location_on_rounded,
                    color: Colors.white, size: 32),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('موقع',
                          style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700)),
                      Text(
                        'اضغط لفتح الموقع على الخريطة',
                        style: TextStyle(
                            color: Colors.white.withAlpha(200), fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      default:
        return const SizedBox.shrink();
    }
  }

  static Future<void> _openUrl(String url) async {
    if (url.isEmpty) return;
    try {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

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
                icon: const Icon(Icons.close_rounded,
                    color: Colors.white, size: 30),
                onPressed: () => Navigator.pop(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AudioPlayer extends StatefulWidget {
  final String url;
  final int? duration;
  const _AudioPlayer({required this.url, this.duration});
  @override
  State<_AudioPlayer> createState() => _AudioPlayerState();
}

class _AudioPlayerState extends State<_AudioPlayer> {
  final _player = AudioPlayer();
  bool _playing = false;
  Duration _pos = Duration.zero;
  Duration _total = Duration.zero;

  @override
  void initState() {
    super.initState();
    _total = Duration(seconds: widget.duration ?? 0);
    _init();
  }

  Future<void> _init() async {
    try {
      final d = await _player.setUrl(widget.url);
      if (d != null && mounted) setState(() => _total = d);
    } catch (_) {}
    _player.playerStateStream.listen((s) {
      if (!mounted) return;
      if (s.processingState == ProcessingState.completed) {
        _player.seek(Duration.zero);
        _player.pause();
        setState(() {
          _playing = false;
          _pos = Duration.zero;
        });
      } else {
        setState(() => _playing = s.playing);
      }
    });
    _player.positionStream.listen((p) {
      if (mounted) setState(() => _pos = p);
    });
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  void _toggle() async {
    try {
      if (_player.playing) {
        await _player.pause();
      } else {
        await _player.play();
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final total = _total.inSeconds > 0 ? _total.inSeconds : 1;
    final pos = _pos.inSeconds.clamp(0, total);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          IconButton(
            onPressed: _toggle,
            icon: Icon(
              _playing ? Icons.pause_circle_filled_rounded : Icons.play_circle_fill_rounded,
              color: Colors.white,
              size: 36,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: pos / total,
                    minHeight: 4,
                    backgroundColor: Colors.white30,
                    valueColor: const AlwaysStoppedAnimation(Colors.white),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${fmtDuration(_playing || _pos > Duration.zero ? _pos.inSeconds : _total.inSeconds)}',
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          const Icon(Icons.mic_rounded, color: Colors.white70, size: 18),
        ],
      ),
    );
  }
}

class _VideoPlayer extends StatefulWidget {
  final String url;
  const _VideoPlayer({required this.url});
  @override
  State<_VideoPlayer> createState() => _VideoPlayerState();
}

class _VideoPlayerState extends State<_VideoPlayer> {
  VideoPlayerController? _c;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      final c = VideoPlayerController.networkUrl(Uri.parse(widget.url));
      await c.initialize();
      _c = c;
      if (mounted) setState(() => _ready = true);
    } catch (_) {}
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready || _c == null) {
      return const SizedBox(
        height: 180,
        width: 220,
        child: Center(
            child: CircularProgressIndicator(color: Colors.white)),
      );
    }
    final ratio = _c!.value.aspectRatio == 0 ? 16 / 9 : _c!.value.aspectRatio;
    return GestureDetector(
      onTap: () {
        setState(() {
          if (_c!.value.isPlaying) {
            _c!.pause();
          } else {
            _c!.play();
          }
        });
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          alignment: Alignment.center,
          children: [
            AspectRatio(
              aspectRatio: ratio,
              child: VideoPlayer(_c!),
            ),
            if (!_c!.value.isPlaying)
              const Icon(Icons.play_circle_fill_rounded,
                  color: Colors.white, size: 54),
          ],
        ),
      ),
    );
  }
}
