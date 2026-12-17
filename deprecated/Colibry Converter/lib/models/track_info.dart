class TrackInfo {
  final String videoId;
  final String title;
  final String author;
  final String album;
  final Duration duration;
  final String thumbnailUrl;
  final String url;

  const TrackInfo({
    required this.videoId,
    required this.title,
    required this.author,
    required this.album,
    required this.duration,
    required this.thumbnailUrl,
    required this.url,
  });

  String get durationFormatted {
    final h = duration.inHours;
    final m = duration.inMinutes.remainder(60);
    final s = duration.inSeconds.remainder(60);
    if (h > 0) {
      return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }
}

class PlaylistInfo {
  final String id;
  final String title;
  final String author;
  final String thumbnailUrl;
  final List<TrackInfo> tracks;

  const PlaylistInfo({
    required this.id,
    required this.title,
    required this.author,
    required this.thumbnailUrl,
    required this.tracks,
  });

  int get totalTracks => tracks.length;
}
