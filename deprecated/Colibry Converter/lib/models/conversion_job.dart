import 'track_info.dart';
import 'audio_format.dart';

enum ConversionStatus { pending, downloading, converting, completed, failed }

enum ConversionFailureStage { download, conversion, unknown }

class ConversionJob {
  final TrackInfo track;
  final int index;
  final int total;
  ConversionStatus status;
  double progress;
  String? outputPath;
  String? errorMessage;
  String? errorTitle;
  String? errorDetails;
  String? errorSuggestion;
  ConversionFailureStage failureStage;
  int downloadedBytes;
  AudioFormat? outputFormat;

  ConversionJob({
    required this.track,
    required this.index,
    required this.total,
    this.status = ConversionStatus.pending,
    this.progress = 0.0,
    this.outputPath,
    this.errorMessage,
    this.errorTitle,
    this.errorDetails,
    this.errorSuggestion,
    this.failureStage = ConversionFailureStage.unknown,
    this.downloadedBytes = -1,
    this.outputFormat,
  });

  bool get hasError => errorMessage != null && errorMessage!.isNotEmpty;
}
