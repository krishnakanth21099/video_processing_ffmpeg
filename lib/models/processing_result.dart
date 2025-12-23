enum ProcessingStatus {
  idle,
  processing,
  completed,
  failed,
}

class ProcessingResult {
  final ProcessingStatus status;
  final String? trimmedVideoPath;
  final String? compressedVideoPath;
  final String? hlsPlaylistPath;
  final List<String> hlsSegmentPaths;
  final String? errorMessage;
  final double progress;

  ProcessingResult({
    this.status = ProcessingStatus.idle,
    this.trimmedVideoPath,
    this.compressedVideoPath,
    this.hlsPlaylistPath,
    this.hlsSegmentPaths = const [],
    this.errorMessage,
    this.progress = 0.0,
  });

  bool get hasError => status == ProcessingStatus.failed;
  bool get isProcessing => status == ProcessingStatus.processing;
  bool get isCompleted => status == ProcessingStatus.completed;
  bool get hasTrimmedVideo => trimmedVideoPath != null;
  bool get hasCompressedVideo => compressedVideoPath != null;
  bool get hasHLSPlaylist => hlsPlaylistPath != null;

  ProcessingResult copyWith({
    ProcessingStatus? status,
    String? trimmedVideoPath,
    String? compressedVideoPath,
    String? hlsPlaylistPath,
    List<String>? hlsSegmentPaths,
    String? errorMessage,
    double? progress,
  }) {
    return ProcessingResult(
      status: status ?? this.status,
      trimmedVideoPath: trimmedVideoPath ?? this.trimmedVideoPath,
      compressedVideoPath: compressedVideoPath ?? this.compressedVideoPath,
      hlsPlaylistPath: hlsPlaylistPath ?? this.hlsPlaylistPath,
      hlsSegmentPaths: hlsSegmentPaths ?? this.hlsSegmentPaths,
      errorMessage: errorMessage ?? this.errorMessage,
      progress: progress ?? this.progress,
    );
  }
}
