import 'package:dio/dio.dart';

/// Web stub — ZIP extraction uses the filesystem and is not available on web.
class UnzipService {
  Future<void> unzipAbsolute(
    String sourceFilename,
    String destinationDirectory, {
    Function(int extractedFiles, int totalFiles, String currentFile)? onProgress,
    CancelToken? cancelToken,
  }) async {
    throw UnsupportedError('UnzipService is not available on web');
  }
}
