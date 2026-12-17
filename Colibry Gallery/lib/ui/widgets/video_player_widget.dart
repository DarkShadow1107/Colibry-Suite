import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

import '../../services/native_media_service.dart';

class VideoPlayerWidget extends StatefulWidget {
  final Uri source;
  final String name;
  final bool autoplay;
  final bool showControls;
  final double bottomInset;
  final VoidCallback onTrimSaved;

  const VideoPlayerWidget({
    super.key,
    required this.source,
    required this.name,
    required this.autoplay,
    required this.showControls,
    required this.bottomInset,
    required this.onTrimSaved,
  });

  @override
  State<VideoPlayerWidget> createState() => _VideoPlayerWidgetState();
}

class _VideoPlayerWidgetState extends State<VideoPlayerWidget>
    with WidgetsBindingObserver {
  static const _speeds = [0.5, 1.0, 1.25, 1.5, 2.0];
  VideoPlayerController? _controller;
  double? _scrubMs;
  bool _error = false;
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_open());
  }

  Future<void> _open() async {
    final old = _controller;
    old?.removeListener(_checkPlaybackError);
    final source = widget.source;
    final player = source.scheme == 'content'
        ? VideoPlayerController.contentUri(source)
        : VideoPlayerController.file(File.fromUri(source));
    setState(() {
      _error = false;
      _controller = player;
      _scrubMs = null;
    });
    try {
      await old?.dispose();
      if (!mounted || !identical(_controller, player)) return;
      await player.initialize();
      if (!mounted || !identical(_controller, player)) return;
      player.addListener(_checkPlaybackError);
      setState(() {});
      final lifecycle = WidgetsBinding.instance.lifecycleState;
      if (widget.autoplay &&
          (lifecycle == null || lifecycle == AppLifecycleState.resumed)) {
        await player.play();
      }
    } catch (error) {
      debugPrint('Gallery video: $error');
      if (mounted && identical(_controller, player)) {
        setState(() => _error = true);
      }
    }
  }

  void _checkPlaybackError() {
    if (mounted && !_error && (_controller?.value.hasError ?? false)) {
      setState(() => _error = true);
    }
  }

  @override
  void didUpdateWidget(covariant VideoPlayerWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.source != oldWidget.source) unawaited(_open());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final player = _controller;
    if (state != AppLifecycleState.resumed &&
        player != null &&
        player.value.isInitialized) {
      unawaited(_perform(player, player.pause, notify: false));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final player = _controller;
    _controller = null;
    player?.removeListener(_checkPlaybackError);
    unawaited(player?.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final player = _controller;
    if (_error) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Unable to play this video',
              style: TextStyle(color: Colors.white),
            ),
            TextButton(onPressed: _open, child: const Text('Retry')),
          ],
        ),
      );
    }
    if (player == null || !player.value.isInitialized) {
      return const Center(child: CircularProgressIndicator());
    }
    return SizedBox.expand(
      child: Stack(
        children: [
          Center(
            child: AspectRatio(
              aspectRatio: player.value.aspectRatio,
              child: VideoPlayer(player),
            ),
          ),
          if (widget.showControls)
            Positioned(
              left: 12,
              right: 12,
              bottom: widget.bottomInset,
              child: ValueListenableBuilder<VideoPlayerValue>(
                valueListenable: player,
                builder: (_, value, _) => _controls(player, value),
              ),
            ),
        ],
      ),
    );
  }

  Widget _controls(VideoPlayerController player, VideoPlayerValue value) {
    final length = value.duration.inMilliseconds.toDouble();
    final position = (_scrubMs ?? value.position.inMilliseconds.toDouble())
        .clamp(0.0, length);
    return Material(
      color: const Color(0xDB171525),
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Text(_clock(Duration(milliseconds: position.round()))),
                Expanded(
                  child: Slider(
                    value: position,
                    max: length > 0 ? length : 1,
                    onChanged: length == 0
                        ? null
                        : (next) => setState(() => _scrubMs = next),
                    onChangeEnd: (next) async {
                      await _perform(
                        player,
                        () =>
                            player.seekTo(Duration(milliseconds: next.round())),
                      );
                      if (mounted && identical(player, _controller)) {
                        setState(() => _scrubMs = null);
                      }
                    },
                  ),
                ),
                Text(_clock(value.duration)),
              ],
            ),
            Wrap(
              alignment: WrapAlignment.center,
              children: [
                IconButton(
                  tooltip: 'Back 10 seconds',
                  onPressed: () => _perform(player, () => _skip(player, -10)),
                  icon: const Icon(Icons.replay_10_rounded),
                ),
                IconButton(
                  tooltip: value.isPlaying ? 'Pause' : 'Play',
                  onPressed: () => _perform(
                    player,
                    value.isPlaying ? player.pause : player.play,
                  ),
                  icon: Icon(
                    value.isPlaying
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                  ),
                ),
                IconButton(
                  tooltip: 'Forward 10 seconds',
                  onPressed: () => _perform(player, () => _skip(player, 10)),
                  icon: const Icon(Icons.forward_10_rounded),
                ),
                PopupMenuButton<double>(
                  tooltip: 'Playback speed',
                  initialValue: value.playbackSpeed,
                  onSelected: (speed) =>
                      _perform(player, () => player.setPlaybackSpeed(speed)),
                  itemBuilder: (_) => [
                    for (final speed in _speeds)
                      PopupMenuItem(value: speed, child: Text('$speed×')),
                  ],
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 14,
                    ),
                    child: Text('${value.playbackSpeed}×'),
                  ),
                ),
                IconButton(
                  tooltip: value.volume == 0 ? 'Unmute' : 'Mute',
                  onPressed: () => _perform(
                    player,
                    () => player.setVolume(value.volume == 0 ? 1 : 0),
                  ),
                  icon: Icon(
                    value.volume == 0
                        ? Icons.volume_off_rounded
                        : Icons.volume_up_rounded,
                  ),
                ),
                IconButton(
                  tooltip: value.isLooping ? 'Turn loop off' : 'Loop video',
                  isSelected: value.isLooping,
                  onPressed: () => _perform(
                    player,
                    () => player.setLooping(!value.isLooping),
                  ),
                  icon: const Icon(Icons.repeat_rounded),
                  selectedIcon: const Icon(Icons.repeat_one_rounded),
                ),
                if (Platform.isAndroid)
                  IconButton(
                    tooltip: 'Edit video',
                    onPressed: length > 0 && !_exporting
                        ? () => _trim(player)
                        : null,
                    icon: const Icon(Icons.content_cut_rounded),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _perform(
    VideoPlayerController player,
    Future<void> Function() action, {
    bool notify = true,
  }) async {
    if (!mounted || !identical(player, _controller)) return;
    try {
      await action();
    } catch (error) {
      debugPrint('Gallery video action: $error');
      if (notify && mounted && identical(player, _controller)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('The player could not complete that action.'),
          ),
        );
      }
    }
  }

  Future<void> _skip(VideoPlayerController player, int seconds) {
    final value = player.value;
    final position = (value.position.inMilliseconds + seconds * 1000).clamp(
      0,
      value.duration.inMilliseconds,
    );
    return player.seekTo(Duration(milliseconds: position));
  }

  Future<void> _trim(VideoPlayerController player) async {
    await _perform(player, player.pause);
    if (!mounted || !identical(player, _controller)) return;
    final duration = player.value.duration.inMilliseconds.toDouble();
    var range = RangeValues(0, duration);
    var rotation = 0;
    var keepAudio = true;
    final chosen =
        await showModalBottomSheet<
          ({RangeValues range, int rotation, bool keepAudio})
        >(
          context: context,
          backgroundColor: Theme.of(context).colorScheme.surface,
          showDragHandle: true,
          isScrollControlled: true,
          builder: (context) => StatefulBuilder(
            builder: (context, update) => SafeArea(
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Edit video',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      Text(
                        '${_clock(Duration(milliseconds: range.start.round()))} – ${_clock(Duration(milliseconds: range.end.round()))}',
                      ),
                      RangeSlider(
                        values: range,
                        max: duration,
                        onChanged: (value) => update(() => range = value),
                        onChangeEnd: (value) => unawaited(
                          _perform(
                            player,
                            () => player.seekTo(
                              Duration(milliseconds: value.start.round()),
                            ),
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          IconButton(
                            tooltip: 'Rotate clockwise',
                            icon: const Icon(Icons.rotate_right_rounded),
                            onPressed: () =>
                                update(() => rotation = (rotation + 90) % 360),
                          ),
                          Text('Rotate $rotation°'),
                        ],
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Keep audio'),
                        value: keepAudio,
                        onChanged: (value) => update(() => keepAudio = value),
                      ),
                      const Text(
                        'Save an MP4 copy. Trim starts at the next video keyframe.',
                      ),
                      FilledButton(
                        onPressed: range.end - range.start >= 100
                            ? () => Navigator.pop(context, (
                                range: range,
                                rotation: rotation,
                                keepAudio: keepAudio,
                              ))
                            : null,
                        child: const Text('Save edited copy'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
    if (!mounted || chosen == null) return;
    setState(() => _exporting = true);
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(const SnackBar(content: Text('Saving video copy…')));
    try {
      await NativeMediaService.trimVideo(
        widget.source,
        widget.name,
        chosen.range.start.round(),
        chosen.range.end.round(),
        rotation: chosen.rotation,
        keepAudio: chosen.keepAudio,
      );
      if (!mounted) return;
      widget.onTrimSaved();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Edited copy saved to Movies/Colibry.')),
        );
    } on PlatformException catch (error) {
      if (mounted) {
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(error.message ?? 'Could not export this video.'),
            ),
          );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  String _clock(Duration duration) {
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return duration.inHours == 0
        ? '$minutes:$seconds'
        : '${duration.inHours}:$minutes:$seconds';
  }
}
