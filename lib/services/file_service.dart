import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_file_dialog/flutter_file_dialog.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:archive/archive_io.dart';
import '../models/video_info.dart';

class FileService {
  /// Request storage permissions
  Future<bool> requestPermissions() async {
    if (Platform.isAndroid) {
      final status = await Permission.storage.request();
      if (status.isDenied) {
        final manageStatus = await Permission.manageExternalStorage.request();
        return manageStatus.isGranted;
      }
      return status.isGranted;
    } else if (Platform.isIOS) {
      final status = await Permission.photos.request();
      return status.isGranted;
    }
    return true;
  }

  /// Pick a video file from device
  Future<VideoInfo?> pickVideo() async {
    try {
      final hasPermission = await requestPermissions();
      if (!hasPermission) {
        throw Exception('Storage permission denied');
      }

      final result = await FilePicker.platform.pickFiles(
        type: FileType.video,
        allowMultiple: false,
      );

      if (result == null || result.files.isEmpty) {
        return null;
      }

      final file = File(result.files.first.path!);
      final fileName = result.files.first.name;
      final fileSize = await file.length();

      // Get video duration and resolution using a basic approach
      // Note: For production, consider using video_player or media_info package
      final duration = Duration(seconds: 60); // Placeholder

      return VideoInfo(
        filePath: file.path,
        fileName: fileName,
        duration: duration,
        fileSize: fileSize,
        resolution: '1920x1080', // Placeholder
      );
    } catch (e) {
      throw Exception('Failed to pick video: $e');
    }
  }

  /// Get the app's temporary directory for processing
  Future<Directory> getTempDirectory() async {
    return await getTemporaryDirectory();
  }

  /// Get the app's documents directory
  Future<Directory> getAppDirectory() async {
    return await getApplicationDocumentsDirectory();
  }

  /// Save a file to the device's Downloads folder
  Future<String?> saveToDownloads(String filePath, String fileName) async {
    try {
      final file = File(filePath);
      if (!await file.exists()) {
        throw Exception('File does not exist: $filePath');
      }

      final params = SaveFileDialogParams(
        sourceFilePath: filePath,
        fileName: fileName,
      );

      final savedPath = await FlutterFileDialog.saveFile(params: params);
      return savedPath;
    } catch (e) {
      throw Exception('Failed to save file: $e');
    }
  }

  /// Create a ZIP file from HLS playlist and segments
  Future<String> createHLSZip(
      String playlistPath, List<String> segmentPaths) async {
    try {
      final tempDir = await getTempDirectory();
      final zipPath =
          '${tempDir.path}/hls_output_${DateTime.now().millisecondsSinceEpoch}.zip';

      final encoder = ZipFileEncoder();
      encoder.create(zipPath);

      // Add playlist file
      final playlistFile = File(playlistPath);
      if (await playlistFile.exists()) {
        encoder.addFile(playlistFile, playlistFile.path.split('/').last);
      }

      // Add segment files
      for (final segmentPath in segmentPaths) {
        final segmentFile = File(segmentPath);
        if (await segmentFile.exists()) {
          encoder.addFile(segmentFile, segmentFile.path.split('/').last);
        }
      }

      encoder.close();
      return zipPath;
    } catch (e) {
      throw Exception('Failed to create HLS ZIP: $e');
    }
  }

  /// Clean up temporary files
  Future<void> cleanupTempFiles(List<String> filePaths) async {
    for (final path in filePaths) {
      try {
        final file = File(path);
        if (await file.exists()) {
          await file.delete();
        }
      } catch (e) {
        // Ignore cleanup errors
      }
    }
  }

  /// Get file size in bytes
  Future<int> getFileSize(String filePath) async {
    final file = File(filePath);
    return await file.length();
  }

  /// Check if file exists
  Future<bool> fileExists(String filePath) async {
    final file = File(filePath);
    return await file.exists();
  }
}
