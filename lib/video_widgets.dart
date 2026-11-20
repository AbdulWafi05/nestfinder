import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import 'theme.dart';

/// Full-screen player (used when a chat video or a listing video is tapped).
class VideoPlayerPage extends StatefulWidget {
  final String url;
  final String? title;
  const VideoPlayerPage(this.url, {super.key, this.title});

  @override
  State<VideoPlayerPage> createState() => _VideoPlayerPageState();
}

class _VideoPlayerPageState extends State<VideoPlayerPage> {
  late final VideoPlayerController _c;
  bool _ready = false, _failed = false;

  @override
  void initState() {
    super.initState();
    _c = VideoPlayerController.networkUrl(Uri.parse(widget.url));
    _c
        .initialize()
        .then((_) {
          if (!mounted) return;
          setState(() => _ready = true);
          _c.play();
        })
        .catchError((_) {
          if (mounted) setState(() => _failed = true);
        });
    _c.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(
      backgroundColor: Colors.black,
      foregroundColor: Colors.white,
      title: Text(widget.title ?? 'Video', style: const TextStyle(fontSize: 15)),
    ),
    body: Center(
      child: _failed
          ? const Text(
              'Could not play this video',
              style: TextStyle(color: Colors.white70),
            )
          : !_ready
          ? const CircularProgressIndicator()
          : Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AspectRatio(
                  aspectRatio: _c.value.aspectRatio,
                  child: GestureDetector(
                    onTap: () =>
                        _c.value.isPlaying ? _c.pause() : _c.play(),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        VideoPlayer(_c),
                        if (!_c.value.isPlaying)
                          const Icon(
                            Icons.play_circle_fill_rounded,
                            size: 64,
                            color: Colors.white70,
                          ),
                      ],
                    ),
                  ),
                ),
                VideoProgressIndicator(
                  _c,
                  allowScrubbing: true,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                ),
                Text(
                  '${_fmt(_c.value.position)} / ${_fmt(_c.value.duration)}',
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
    ),
  );
}

void openVideo(BuildContext context, String url, {String? title}) =>
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => VideoPlayerPage(url, title: title)),
    );

/// A tappable "play" tile (no video is loaded until it is tapped, so a
/// long chat with many videos stays light).
class VideoTile extends StatelessWidget {
  final String url;
  final double width, height;
  final String? title;
  const VideoTile(
    this.url, {
    super.key,
    this.width = 220,
    this.height = 140,
    this.title,
  });

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(10),
    onTap: () => openVideo(context, url, title: title),
    child: Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: const Color(0xFF0B1B52),
        borderRadius: BorderRadius.circular(10),
        gradient: kGradient,
      ),
      child: const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.play_circle_fill_rounded, size: 52, color: Colors.white),
          SizedBox(height: 6),
          Text('Video', style: TextStyle(color: Colors.white70, fontSize: 12)),
        ],
      ),
    ),
  );
}
