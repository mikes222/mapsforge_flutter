import 'dart:async';
import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:logging/logging.dart';
import 'package:mapsforge_flutter_core/buffer.dart';
import 'package:web/web.dart' as web;

/// Downloads a remote mapfile into OPFS in fixed-size Range chunks.
///
/// Chunks are fetched concurrently; each chunk is written to OPFS as soon as it
/// arrives. The full file is never held in Dart memory.
///
/// Requires CORS on the map host (see `doc/web-opfs-readbuffer.md`).
class OpfsMapDownloader {
  static final _log = Logger('OpfsMapDownloader');

  static const String defaultUrl = 'https://dailyflightbuddy.com/mapsforge_examples/austria.map';
  static const String defaultFileName = 'austria.map';

  /// Bytes per Range request / OPFS write.
  final int chunkSize;

  /// Max concurrent HTTP Range downloads.
  final int maxConcurrentDownloads;

  OpfsMapDownloader({
    this.chunkSize = 4 * 1024 * 1024,
    this.maxConcurrentDownloads = 4,
  });

  Future<web.FileSystemDirectoryHandle> _root() => web.window.navigator.storage.getDirectory().toDart;

  Future<web.FileSystemFileHandle> _fileHandle(String fileName, {bool create = false}) async {
    final root = await _root();
    return root.getFileHandle(fileName, web.FileSystemGetFileOptions(create: create)).toDart;
  }

  /// If [fileName] already exists in OPFS with [expectedLength], skips download.
  Future<bool> existsWithLength(String fileName, int expectedLength) async {
    try {
      final handle = await _fileHandle(fileName);
      final file = await handle.getFile().toDart;
      return file.size == expectedLength;
    } catch (_) {
      return false;
    }
  }

  static const String _corsHint =
      'Browser blocked the request (TypeError: Failed to fetch). '
      'Cross-origin access to the map host requires CORS. On dailyflightbuddy.com set at least: '
      'Access-Control-Allow-Origin (e.g. * or http://localhost:<port>), '
      'Access-Control-Allow-Methods: GET, HEAD, OPTIONS, '
      'Access-Control-Allow-Headers: Range, '
      'Access-Control-Expose-Headers: Content-Length, Content-Range, Accept-Ranges, '
      'and answer OPTIONS with 204 (not 405). See doc/web-opfs-readbuffer.md.';

  /// Cross-origin [web.window.fetch] with a CORS-oriented error if the browser blocks it.
  Future<web.Response> _fetch(String url, [web.RequestInit? init]) async {
    try {
      return await web.window.fetch(url.toJS, init ?? web.RequestInit(mode: 'cors')).toDart;
    } catch (e) {
      throw StateError('$_corsHint Underlying error: $e');
    }
  }

  /// Resolves remote size via HEAD (simple CORS request), or Range `bytes=0-0` + Content-Range.
  ///
  /// HEAD does not send a custom `Range` header, so it avoids OPTIONS preflight. Chunked
  /// downloads still need a working OPTIONS + Allow-Headers: Range on the server.
  Future<int> resolveContentLength(String url) async {
    final head = await _fetch(url, web.RequestInit(method: 'HEAD', mode: 'cors'));
    if (head.ok) {
      final raw = head.headers.get('Content-Length');
      if (raw != null && raw.isNotEmpty) {
        return int.parse(raw);
      }
    }

    final probeHeaders = web.Headers()..set('Range', 'bytes=0-0');
    final range = await _fetch(url, web.RequestInit(method: 'GET', headers: probeHeaders, mode: 'cors'));
    if (range.status != 206 && !range.ok) {
      throw StateError('Could not determine Content-Length for $url (status ${range.status})');
    }
    final contentRange = range.headers.get('Content-Range');
    if (contentRange != null) {
      final slash = contentRange.lastIndexOf('/');
      if (slash >= 0) {
        return int.parse(contentRange.substring(slash + 1));
      }
    }
    final cl = range.headers.get('Content-Length');
    if (cl != null && cl.isNotEmpty) {
      return int.parse(cl);
    }
    throw StateError('Could not determine Content-Length for $url');
  }

  /// Downloads [url] into OPFS as [fileName], then returns a [ReadbufferOpfs] reader.
  ///
  /// [onProgress] reports `(receivedBytes, totalBytes)`.
  Future<ReadbufferOpfs> downloadToOpfs({
    String url = defaultUrl,
    String fileName = defaultFileName,
    void Function(int received, int total)? onProgress,
    bool skipIfPresent = true,
  }) async {
    final total = await resolveContentLength(url);
    _log.info('Remote map size: $total bytes for $url');

    if (skipIfPresent && await existsWithLength(fileName, total)) {
      _log.info('OPFS already has $fileName ($total bytes), skipping download');
      onProgress?.call(total, total);
      return ReadbufferOpfs(fileName);
    }

    final handle = await _fileHandle(fileName, create: true);
    final writable = await handle.createWritable().toDart;
    await writable.truncate(total).toDart;

    var received = 0;
    Future<void> writeChain = Future.value();

    Future<void> enqueueWrite(int offset, Uint8List data) {
      writeChain = writeChain.then((_) async {
        await writable.seek(offset).toDart;
        await writable.write(data.toJS).toDart;
        received += data.length;
        onProgress?.call(received, total);
      });
      return writeChain;
    }

    final offsets = <int>[];
    for (var offset = 0; offset < total; offset += chunkSize) {
      offsets.add(offset);
    }

    var nextJob = 0;
    Future<void> worker() async {
      while (true) {
        final jobIndex = nextJob;
        if (jobIndex >= offsets.length) return;
        nextJob++;
        final offset = offsets[jobIndex];
        final length = math.min(chunkSize, total - offset);
        final bytes = await _fetchRange(url, offset, length);
        await enqueueWrite(offset, bytes);
      }
    }

    final workers = List.generate(math.min(maxConcurrentDownloads, offsets.length), (_) => worker());
    try {
      await Future.wait(workers);
      await writeChain;
      await writable.close().toDart;
    } catch (e, st) {
      _log.severe('Download/write failed, aborting writable', e, st);
      try {
        await writable.abort().toDart;
      } catch (_) {}
      rethrow;
    }

    _log.info('Finished writing $fileName to OPFS ($total bytes)');
    return ReadbufferOpfs.fromHandle(handle);
  }

  Future<Uint8List> _fetchRange(String url, int offset, int length) async {
    final end = offset + length - 1;
    final headers = web.Headers()..set('Range', 'bytes=$offset-$end');
    final response = await _fetch(url, web.RequestInit(method: 'GET', headers: headers, mode: 'cors'));

    if (response.status != 206 && response.status != 200) {
      throw StateError('Range GET failed for $url [$offset-$end]: HTTP ${response.status}');
    }

    final JSArrayBuffer buffer = await response.arrayBuffer().toDart;
    final data = buffer.toDart.asUint8List();

    if (response.status == 200 && data.length > length) {
      // Server ignored Range and returned the whole file — refuse (would defeat chunked download).
      throw StateError(
        'Server returned HTTP 200 with ${data.length} bytes for a Range request. '
        'Chunked download requires Accept-Ranges / HTTP 206. Refusing to buffer the whole file.',
      );
    }
    if (data.length != length && response.status == 206) {
      throw StateError('Expected $length bytes at offset $offset, got ${data.length}');
    }
    return data.length == length ? data : Uint8List.sublistView(data, 0, length);
  }
}
