enum DownloadStatus { queued, downloading, paused, completed, failed, cancelled }

class DownloadItem {
  final String id;
  final String url;
  final String filename;
  final String? mimeType;
  final String savedPath;
  final int bytesDownloaded;
  final int bytesTotal;
  final DownloadStatus status;
  final DateTime createdAt;
  final String? error;
  final bool isIncognito;

  const DownloadItem({
    required this.id,
    required this.url,
    required this.filename,
    this.mimeType,
    required this.savedPath,
    this.bytesDownloaded = 0,
    this.bytesTotal = 0,
    this.status = DownloadStatus.queued,
    required this.createdAt,
    this.error,
    this.isIncognito = false,
  });

  double get progress =>
      bytesTotal > 0 ? (bytesDownloaded / bytesTotal).clamp(0.0, 1.0) : 0.0;

  DownloadItem copyWith({
    int? bytesDownloaded,
    int? bytesTotal,
    DownloadStatus? status,
    String? savedPath,
    String? error,
  }) {
    return DownloadItem(
      id: id,
      url: url,
      filename: filename,
      mimeType: mimeType,
      savedPath: savedPath ?? this.savedPath,
      bytesDownloaded: bytesDownloaded ?? this.bytesDownloaded,
      bytesTotal: bytesTotal ?? this.bytesTotal,
      status: status ?? this.status,
      createdAt: createdAt,
      error: error ?? this.error,
      isIncognito: isIncognito,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'url': url,
        'filename': filename,
        'mimeType': mimeType,
        'savedPath': savedPath,
        'bytesDownloaded': bytesDownloaded,
        'bytesTotal': bytesTotal,
        'status': status.name,
        'createdAt': createdAt.millisecondsSinceEpoch,
        'error': error,
        'isIncognito': isIncognito,
      };

  factory DownloadItem.fromJson(Map<String, dynamic> j) => DownloadItem(
        id: j['id'] as String,
        url: (j['url'] ?? '') as String,
        filename: (j['filename'] ?? '') as String,
        mimeType: j['mimeType'] as String?,
        savedPath: (j['savedPath'] ?? '') as String,
        bytesDownloaded: (j['bytesDownloaded'] ?? 0) as int,
        bytesTotal: (j['bytesTotal'] ?? 0) as int,
        status: DownloadStatus.values.firstWhere(
          (s) => s.name == (j['status'] ?? 'queued'),
          orElse: () => DownloadStatus.queued,
        ),
        createdAt:
            DateTime.fromMillisecondsSinceEpoch(j['createdAt'] as int),
        error: j['error'] as String?,
        isIncognito: (j['isIncognito'] ?? false) as bool,
      );
}
