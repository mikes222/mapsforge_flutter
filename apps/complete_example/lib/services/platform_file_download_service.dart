import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'unzip_service.dart';
import 'web_map_store.dart';

/// Cross-platform file download service.
///
/// Native: streams to a filesystem path via Dio.
/// Web: concurrent Range downloads into OPFS (never buffers the whole file).
class PlatformFileDownloadService {
  final Dio _dio = Dio();
  final UnzipService _unzipService = UnzipService();

  /// Downloads a map file.
  ///
  /// Returns the local filesystem path (native) or the OPFS file name (web).
  Future<String> downloadFile({
    required String url,
    required String filename,
    String? savePath, // Used on native platforms
    Function(int received, int total)? onProgress,
  }) {
    if (kIsWeb) {
      return downloadMapToOpfs(url: url, fileName: filename, onProgress: onProgress);
    }
    return _downloadForNative(url, filename, savePath, onProgress);
  }

  /// Download file for native platforms
  Future<String> _downloadForNative(String url, String filename, String? savePath, Function(int received, int total)? onProgress) async {
    final path = savePath ?? filename;
    await _dio.download(
      url,
      path,
      onReceiveProgress: onProgress,
      options: Options(
        responseType: ResponseType.stream,
        followRedirects: false,
        validateStatus: (status) => status != null && status < 400,
        receiveTimeout: const Duration(seconds: 100),
      ),
    );

    await saveNativeFile(path);
    return path;
  }

  /// Save file on native platforms
  Future<void> saveNativeFile(String filePath) async {
    if (filePath.endsWith('.zip')) {
      String destination = filePath.substring(0, filePath.lastIndexOf('/'));
      await _unzipService.unzipAbsolute(filePath, destination);
    }
  }

  /// Check if platform supports custom save paths
  bool get supportsCustomSavePath => !kIsWeb;

  /// Check if platform requires user interaction for downloads
  bool get requiresUserInteraction => kIsWeb;

  void dispose() {
    _dio.close();
  }
}
