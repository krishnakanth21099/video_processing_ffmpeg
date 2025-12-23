import 'dart:io';
import 'package:ffmpeg_kit_min_gpl/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_min_gpl/ffmpeg_kit_config.dart';
import 'package:ffmpeg_kit_min_gpl/return_code.dart';
import 'package:path_provider/path_provider.dart';
import '../models/video_info.dart';
import '../models/processing_result.dart';

class FFmpegService {
  Function(double)? onProgress;
  Function(String)? onLog;

  /// Trim a video
  Future<String> trimVideo(VideoInfo videoInfo) async {
    try {
      final tempDir = await getTemporaryDirectory();
      final outputPath =
          '${tempDir.path}/trimmed_${DateTime.now().millisecondsSinceEpoch}.mp4';

      final startTime = _formatDurationForFFmpeg(videoInfo.trimStart);
      final duration = _formatDurationForFFmpeg(videoInfo.trimDuration);

      final command =
          '-i "${videoInfo.filePath}" -ss $startTime -t $duration -c copy "$outputPath"';

      onLog?.call('Trimming video with command: ffmpeg $command');

      final session = await FFmpegKit.execute(command);
      final returnCode = await session.getReturnCode();

      if (ReturnCode.isSuccess(returnCode)) {
        onLog?.call('Video trimmed successfully: $outputPath');
        return outputPath;
      } else {
        final output = await session.getOutput();
        throw Exception('Failed to trim video: $output');
      }
    } catch (e) {
      throw Exception('Error trimming video: $e');
    }
  }

  /// Compress a video
  Future<String> compressVideo(String inputPath, String quality) async {
    try {
      final tempDir = await getTemporaryDirectory();
      final outputPath =
          '${tempDir.path}/compressed_${DateTime.now().millisecondsSinceEpoch}.mp4';

      // final settings = _getCompressionSettings(quality);

      // final command =
      //     '-y '
      //     '-i "$inputPath" '
      //     '-vf "scale=${settings['scale']}:force_original_aspect_ratio=decrease,'
      //     'scale=trunc(iw/2)*2:trunc(ih/2)*2" '
      //     '-c:v libx264 '
      //     '-preset medium '
      //     '-crf 23 '
      //     '-pix_fmt yuv420p '
      //     '-movflags +faststart '
      //     '-c:a aac '
      //     '-b:a 128k '
      //     '"$outputPath"';
// '-vf "scale=1280:720:flags=lanczos,fps=30,'
//             'scale=trunc(iw/2)*2:trunc(ih/2)*2" '
      // final command =
      //   '-y '
      //   '-i "$inputPath" '
      //   '-vf "scale=1280:720:flags=lanczos,fps=30" '
      //   '-c:v libx264 '
      //   '-preset veryslow '
      //   '-crf 21 '
      //   '-profile:v high '
      //   '-level 4.1 '
      //   '-pix_fmt yuv420p '
      //   '-movflags +faststart '
      //   '-map_metadata -1 '
      //   '-c:a aac '
      //   '-ac 2 '
      //   '-b:a 96k '
      //   '"$outputPath"';

      final command =
        '-y '
        '-i "$inputPath" '
        '-vf "scale=\'if(gt(a,1),1280,if(eq(a,1),720,-2))\':'
            '\'if(gt(a,1),-2,if(eq(a,1),720,1280))\':'
            'flags=lanczos,'
            'fps=30,'
            'scale=trunc(iw/2)*2:trunc(ih/2)*2" '
        '-c:v libx264 '
        '-preset veryslow '
        '-crf 21 '
        '-profile:v high '
        '-level 4.1 '
        '-pix_fmt yuv420p '
        '-movflags +faststart '
        '-map_metadata -1 '
        '-c:a aac '
        '-ac 2 '
        '-b:a 96k '
        '"$outputPath"';

      onLog?.call('Compressing video: ffmpeg $command');

      final session = await FFmpegKit.execute(command);
      final returnCode = await session.getReturnCode();

      if (ReturnCode.isSuccess(returnCode)) {
        return outputPath;
      } else {
        final logs = await session.getAllLogsAsString();
        throw Exception('FFmpeg failed:\n$logs');
      }
    } catch (e) {
      throw Exception('Error compressing video: $e');
    }
  }

  /// Generate HLS playlist
  Future<Map<String, dynamic>> generateHLS(String inputPath) async {
    try {
      final tempDir = await getTemporaryDirectory();
      final hlsDir = Directory(
          '${tempDir.path}/hls_${DateTime.now().millisecondsSinceEpoch}');
      await hlsDir.create(recursive: true);

      final playlistPath = '${hlsDir.path}/playlist.m3u8';

      final command = '-i "$inputPath" '
          '-codec: copy '
          '-start_number 0 '
          '-hls_time 10 '
          '-hls_list_size 0 '
          '-f hls '
          '"$playlistPath"';

      onLog?.call('Generating HLS with command: ffmpeg $command');

      final session = await FFmpegKit.execute(command);
      final returnCode = await session.getReturnCode();

      if (ReturnCode.isSuccess(returnCode)) {
        // Find all .ts segment files
        final segments = hlsDir
            .listSync()
            .where((file) => file.path.endsWith('.ts'))
            .map((file) => file.path)
            .toList();

        onLog?.call(
            'HLS generated successfully: $playlistPath with ${segments.length} segments');

        return {
          'playlistPath': playlistPath,
          'segmentPaths': segments,
        };
      } else {
        final output = await session.getOutput();
        throw Exception('Failed to generate HLS: $output');
      }
    } catch (e) {
      throw Exception('Error generating HLS: $e');
    }
  }

  /// Process video with all selected operations
  Future<ProcessingResult> processVideo(VideoInfo videoInfo) async {
    try {
      ProcessingResult result =
          ProcessingResult(status: ProcessingStatus.processing);

      // Step 1: Trim video
      onProgress?.call(0.1);
      final trimmedPath = await trimVideo(videoInfo);
      result = result.copyWith(
        trimmedVideoPath: trimmedPath,
        progress: 0.3,
      );

      // Step 2: Compress video
      onProgress?.call(0.4);
      final compressedPath =
          await compressVideo(trimmedPath, videoInfo.compressionQuality);
      result = result.copyWith(
        compressedVideoPath: compressedPath,
        progress: 0.7,
      );

      // Step 3: Generate HLS if requested
      if (videoInfo.generateHLS) {
        onProgress?.call(0.8);
        final hlsResult = await generateHLS(compressedPath);
        result = result.copyWith(
          hlsPlaylistPath: hlsResult['playlistPath'],
          hlsSegmentPaths: hlsResult['segmentPaths'],
          progress: 0.95,
        );
      }

      onProgress?.call(1.0);

      return result.copyWith(
        status: ProcessingStatus.completed,
        progress: 1.0,
      );
    } catch (e) {
      return ProcessingResult(
        status: ProcessingStatus.failed,
        errorMessage: e.toString(),
      );
    }
  }

  /// Get compression settings based on quality
  Map<String, String> _getCompressionSettings(String quality) {
    switch (quality.toLowerCase()) {
      case 'high':
        return {'scale': '1920:1080', 'bitrate': '5000k'};
      case 'medium':
        return {'scale': '1280:720', 'bitrate': '2500k'};
      case 'low':
        return {'scale': '854:480', 'bitrate': '1000k'};
      default:
        return {'scale': '1280:720', 'bitrate': '2500k'};
    }
  }

  /// Format Duration for FFmpeg (HH:MM:SS)
  String _formatDurationForFFmpeg(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final hours = twoDigits(duration.inHours);
    final minutes = twoDigits(duration.inMinutes.remainder(60));
    final seconds = twoDigits(duration.inSeconds.remainder(60));
    return '$hours:$minutes:$seconds';
  }

  /// Enable FFmpeg logs
  void enableLogs() {
    FFmpegKitConfig.enableLogCallback((log) {
      onLog?.call(log.getMessage());
    });
  }

  /// Enable statistics callback for progress tracking
  void enableStatistics(Duration totalDuration) {
    FFmpegKitConfig.enableStatisticsCallback((statistics) {
      if (statistics.getTime() > 0 && totalDuration.inMilliseconds > 0) {
        final progress = statistics.getTime() / totalDuration.inMilliseconds;
        onProgress?.call(progress.clamp(0.0, 1.0));
      }
    });
  }
}
