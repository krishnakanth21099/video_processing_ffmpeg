class VideoInfo {
  final String filePath;
  final String fileName;
  final Duration duration;
  final int fileSize;
  final String? resolution;

  Duration trimStart;
  Duration trimEnd;
  String compressionQuality;
  bool generateHLS;

  VideoInfo({
    required this.filePath,
    required this.fileName,
    required this.duration,
    required this.fileSize,
    this.resolution,
    Duration? trimStart,
    Duration? trimEnd,
    this.compressionQuality = 'medium',
    this.generateHLS = false,
  })  : trimStart = trimStart ?? Duration.zero,
        trimEnd = trimEnd ?? duration;

  Duration get trimDuration => trimEnd - trimStart;

  String get formattedDuration => _formatDuration(duration);
  String get formattedTrimStart => _formatDuration(trimStart);
  String get formattedTrimEnd => _formatDuration(trimEnd);
  String get formattedTrimDuration => _formatDuration(trimDuration);

  String get formattedFileSize {
    if (fileSize < 1024) return '$fileSize B';
    if (fileSize < 1024 * 1024)
      return '${(fileSize / 1024).toStringAsFixed(2)} KB';
    if (fileSize < 1024 * 1024 * 1024) {
      return '${(fileSize / (1024 * 1024)).toStringAsFixed(2)} MB';
    }
    return '${(fileSize / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final hours = twoDigits(duration.inHours);
    final minutes = twoDigits(duration.inMinutes.remainder(60));
    final seconds = twoDigits(duration.inSeconds.remainder(60));
    return '$hours:$minutes:$seconds';
  }

  VideoInfo copyWith({
    String? filePath,
    String? fileName,
    Duration? duration,
    int? fileSize,
    String? resolution,
    Duration? trimStart,
    Duration? trimEnd,
    String? compressionQuality,
    bool? generateHLS,
  }) {
    return VideoInfo(
      filePath: filePath ?? this.filePath,
      fileName: fileName ?? this.fileName,
      duration: duration ?? this.duration,
      fileSize: fileSize ?? this.fileSize,
      resolution: resolution ?? this.resolution,
      trimStart: trimStart ?? this.trimStart,
      trimEnd: trimEnd ?? this.trimEnd,
      compressionQuality: compressionQuality ?? this.compressionQuality,
      generateHLS: generateHLS ?? this.generateHLS,
    );
  }
}
