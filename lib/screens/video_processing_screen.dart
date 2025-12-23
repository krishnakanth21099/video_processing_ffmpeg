import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'dart:io';
import '../models/video_info.dart';
import '../models/processing_result.dart';
import '../services/ffmpeg_service.dart';
import '../services/file_service.dart';

class VideoProcessingScreen extends StatefulWidget {
  final VideoInfo videoInfo;

  const VideoProcessingScreen({super.key, required this.videoInfo});

  @override
  State<VideoProcessingScreen> createState() => _VideoProcessingScreenState();
}

class _VideoProcessingScreenState extends State<VideoProcessingScreen> {
  late VideoPlayerController _videoController;
  final FFmpegService _ffmpegService = FFmpegService();
  final FileService _fileService = FileService();

  late VideoInfo _videoInfo;
  ProcessingResult _processingResult = ProcessingResult();

  bool _isVideoInitialized = false;
  double _processingProgress = 0.0;
  List<String> _logs = [];

  @override
  void initState() {
    super.initState();
    _videoInfo = widget.videoInfo;
    _initializeVideo();
    _setupFFmpegCallbacks();
  }

  void _initializeVideo() async {
    _videoController = VideoPlayerController.file(File(_videoInfo.filePath));
    await _videoController.initialize();
    setState(() => _isVideoInitialized = true);
  }

  void _setupFFmpegCallbacks() {
    _ffmpegService.onProgress = (progress) {
      setState(() => _processingProgress = progress);
    };

    _ffmpegService.onLog = (log) {
      setState(() {
        _logs.add(log);
        if (_logs.length > 100) _logs.removeAt(0);
      });
    };

    _ffmpegService.enableLogs();
  }

  Future<void> _processVideo() async {
    setState(() {
      _processingResult = ProcessingResult(status: ProcessingStatus.processing);
      _processingProgress = 0.0;
      _logs.clear();
    });

    final result = await _ffmpegService.processVideo(_videoInfo);

    setState(() {
      _processingResult = result;
    });

    if (result.isCompleted) {
      // Automatically save all processed files to device
      await _saveAllProcessedFiles();
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Video processed successfully! All files saved to device.'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } else if (result.hasError) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${result.errorMessage}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _saveAllProcessedFiles() async {
    try {
      // Save trimmed video if available
      if (_processingResult.hasTrimmedVideo) {
        await _downloadFile(
          _processingResult.trimmedVideoPath!,
          'trimmed_video.mp4',
          showSuccessMessage: false,
        );
      }

      // Save compressed video if available
      if (_processingResult.hasCompressedVideo) {
        await _downloadFile(
          _processingResult.compressedVideoPath!,
          'compressed_video.mp4',
          showSuccessMessage: false,
        );
      }

      // Save HLS playlist and segments if available
      if (_processingResult.hasHLSPlaylist) {
        await _downloadHLS();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error saving files: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _downloadFile(String filePath, String fileName, {bool showSuccessMessage = true}) async {
    try {
      final savedPath = await _fileService.saveToDownloads(filePath, fileName);
      if (mounted && savedPath != null && showSuccessMessage) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('File saved successfully!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error saving file: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _downloadHLS() async {
    if (_processingResult.hlsPlaylistPath != null) {
      try {
        final zipPath = await _fileService.createHLSZip(
          _processingResult.hlsPlaylistPath!,
          _processingResult.hlsSegmentPaths,
        );
        await _downloadFile(zipPath, 'hls_output.zip');
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error creating HLS ZIP: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  @override
  void dispose() {
    _videoController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Process Video'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Video Preview
            _buildVideoPreview(),
            const SizedBox(height: 24),

            // Trim Controls
            _buildTrimControls(),
            const SizedBox(height: 24),

            // Compression Settings
            _buildCompressionSettings(),
            const SizedBox(height: 24),

            // HLS Toggle
            _buildHLSToggle(),
            const SizedBox(height: 32),

            // Process Button
            _buildProcessButton(),
            const SizedBox(height: 24),

            // Progress Indicator
            if (_processingResult.isProcessing) _buildProgressIndicator(),

            // Download Buttons
            if (_processingResult.isCompleted) _buildDownloadButtons(),

            // Logs
            if (_logs.isNotEmpty) _buildLogs(),
          ],
        ),
      ),
    );
  }

  Widget _buildVideoPreview() {
    return Card(
      elevation: 4,
      child: Column(
        children: [
          if (_isVideoInitialized)
            AspectRatio(
              aspectRatio: _videoController.value.aspectRatio,
              child: VideoPlayer(_videoController),
            )
          else
            const SizedBox(
              height: 200,
              child: Center(child: CircularProgressIndicator()),
            ),
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  icon: Icon(
                    _videoController.value.isPlaying
                        ? Icons.pause
                        : Icons.play_arrow,
                  ),
                  onPressed: () {
                    setState(() {
                      _videoController.value.isPlaying
                          ? _videoController.pause()
                          : _videoController.play();
                    });
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTrimControls() {
    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Trim Settings',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Text('Start: ${_videoInfo.formattedTrimStart}'),
            Slider(
              value: _videoInfo.trimStart.inSeconds.toDouble(),
              min: 0,
              max: _videoInfo.duration.inSeconds.toDouble(),
              divisions: _videoInfo.duration.inSeconds,
              label: _videoInfo.formattedTrimStart,
              onChanged: (value) {
                setState(() {
                  _videoInfo = _videoInfo.copyWith(
                    trimStart: Duration(seconds: value.toInt()),
                  );
                });
              },
            ),
            const SizedBox(height: 8),
            Text('End: ${_videoInfo.formattedTrimEnd}'),
            Slider(
              value: _videoInfo.trimEnd.inSeconds.toDouble(),
              min: 0,
              max: _videoInfo.duration.inSeconds.toDouble(),
              divisions: _videoInfo.duration.inSeconds,
              label: _videoInfo.formattedTrimEnd,
              onChanged: (value) {
                setState(() {
                  _videoInfo = _videoInfo.copyWith(
                    trimEnd: Duration(seconds: value.toInt()),
                  );
                });
              },
            ),
            const SizedBox(height: 8),
            Text(
              'Trim Duration: ${_videoInfo.formattedTrimDuration}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompressionSettings() {
    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Compression Quality',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                    value: 'high', label: Text('High'), icon: Icon(Icons.hd)),
                ButtonSegment(
                    value: 'medium',
                    label: Text('Medium'),
                    icon: Icon(Icons.sd)),
                ButtonSegment(
                    value: 'low',
                    label: Text('Low'),
                    icon: Icon(Icons.low_priority)),
              ],
              selected: {_videoInfo.compressionQuality},
              onSelectionChanged: (Set<String> selected) {
                setState(() {
                  _videoInfo = _videoInfo.copyWith(
                    compressionQuality: selected.first,
                  );
                });
              },
            ),
            const SizedBox(height: 8),
            Text(
              _getQualityDescription(_videoInfo.compressionQuality),
              style: const TextStyle(color: Colors.grey, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHLSToggle() {
    return Card(
      elevation: 4,
      child: SwitchListTile(
        title: const Text(
          'Generate HLS Playlist',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        subtitle: const Text('Create .m3u8 playlist and .ts segments'),
        value: _videoInfo.generateHLS,
        onChanged: (value) {
          setState(() {
            _videoInfo = _videoInfo.copyWith(generateHLS: value);
          });
        },
      ),
    );
  }

  Widget _buildProcessButton() {
    return ElevatedButton.icon(
      onPressed: _processingResult.isProcessing ? null : _processVideo,
      icon: const Icon(Icons.play_arrow),
      label: const Text('Process Video'),
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 16),
        textStyle: const TextStyle(fontSize: 18),
      ),
    );
  }

  Widget _buildProgressIndicator() {
    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            const Text(
              'Processing...',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            LinearProgressIndicator(value: _processingProgress),
            const SizedBox(height: 8),
            Text('${(_processingProgress * 100).toStringAsFixed(0)}%'),
          ],
        ),
      ),
    );
  }

  Widget _buildDownloadButtons() {
    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Download Processed Files',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            if (_processingResult.hasTrimmedVideo)
              ElevatedButton.icon(
                onPressed: () => _downloadFile(
                  _processingResult.trimmedVideoPath!,
                  'trimmed_video.mp4',
                ),
                icon: const Icon(Icons.download),
                label: const Text('Download Trimmed Video'),
              ),
            const SizedBox(height: 8),
            if (_processingResult.hasCompressedVideo)
              ElevatedButton.icon(
                onPressed: () => _downloadFile(
                  _processingResult.compressedVideoPath!,
                  'compressed_video.mp4',
                ),
                icon: const Icon(Icons.download),
                label: const Text('Download Compressed Video'),
              ),
            const SizedBox(height: 8),
            if (_processingResult.hasHLSPlaylist)
              ElevatedButton.icon(
                onPressed: _downloadHLS,
                icon: const Icon(Icons.download),
                label: const Text('Download HLS Playlist (ZIP)'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildLogs() {
    return Card(
      elevation: 4,
      child: ExpansionTile(
        title: const Text('Processing Logs'),
        children: [
          Container(
            height: 200,
            padding: const EdgeInsets.all(8.0),
            child: ListView.builder(
              itemCount: _logs.length,
              itemBuilder: (context, index) {
                return Text(
                  _logs[index],
                  style: const TextStyle(fontSize: 10, fontFamily: 'monospace'),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  String _getQualityDescription(String quality) {
    switch (quality.toLowerCase()) {
      case 'high':
        return '1080p, 5000k bitrate - Best quality, larger file size';
      case 'medium':
        return '720p, 2500k bitrate - Balanced quality and size';
      case 'low':
        return '480p, 1000k bitrate - Smaller file size, lower quality';
      default:
        return '';
    }
  }
}
