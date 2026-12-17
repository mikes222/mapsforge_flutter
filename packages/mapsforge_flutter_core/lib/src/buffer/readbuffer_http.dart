import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:mapsforge_flutter_core/src/buffer/readbuffer.dart';
import 'package:mapsforge_flutter_core/src/buffer/readbuffer_source.dart';
import 'package:mapsforge_flutter_core/src/utils/performance_profiler.dart';
import 'package:web/web.dart' as web;

/// [ReadbufferSource] that reads a remote file via HTTP Range requests.
///
/// Compatible with dart2js and dart2wasm (`package:web` / `dart:js_interop`).
/// Only the requested byte ranges enter Dart memory — there is **no** fallback
/// that downloads the entire file when the server ignores `Range`.
///
/// Requires CORS + byte ranges on the map host (see `doc/web-opfs-readbuffer.md`).
class ReadbufferHttp implements ReadbufferSource {
  static const String corsHint =
      'Browser blocked the request (TypeError: Failed to fetch). '
      'Cross-origin access to the map host requires CORS. On the map host set at least: '
      'Access-Control-Allow-Origin (e.g. * or http://localhost:<port>), '
      'Access-Control-Allow-Methods: GET, HEAD, OPTIONS, '
      'Access-Control-Allow-Headers: Range, '
      'Access-Control-Expose-Headers: Content-Length, Content-Range, Accept-Ranges, '
      'and answer OPTIONS with 204 (not 405). See doc/web-opfs-readbuffer.md.';

  final String url;

  int? _length;
  int _position = 0;

  ReadbufferHttp(this.url);

  /// True when [pathOrUrl] looks like an absolute http(s) URL.
  static bool isHttpUrl(String pathOrUrl) {
    final lower = pathOrUrl.trimLeft().toLowerCase();
    return lower.startsWith('https://') || lower.startsWith('http://');
  }

  Future<web.Response> _fetch([web.RequestInit? init]) async {
    try {
      return await web.window.fetch(url.toJS, init ?? web.RequestInit(mode: 'cors')).toDart;
    } catch (e) {
      throw StateError('$corsHint Underlying error: $e');
    }
  }

  /// Resolves remote size via HEAD, or a 1-byte Range probe + Content-Range.
  /// Never issues a full-file GET.
  Future<int> resolveContentLength() async {
    final head = await _fetch(web.RequestInit(method: 'HEAD', mode: 'cors'));
    if (head.ok) {
      final raw = head.headers.get('Content-Length');
      if (raw != null && raw.isNotEmpty) {
        return int.parse(raw);
      }
    }

    final probeHeaders = web.Headers()..set('Range', 'bytes=0-0');
    final range = await _fetch(web.RequestInit(method: 'GET', headers: probeHeaders, mode: 'cors'));
    if (range.status != 206 && !range.ok) {
      throw StateError('Could not determine Content-Length for $url (status ${range.status})');
    }

    final contentRange = range.headers.get('Content-Range');
    final fromRange = parseTotalFromContentRange(contentRange);
    if (fromRange != null) return fromRange;

    if (range.status == 206) {
      // Content-Length on 206 is only the range size — need Content-Range for the total.
      throw StateError(
        'Server returned HTTP 206 for $url without a usable Content-Range total. '
        'Expose Content-Range to CORS (Access-Control-Expose-Headers).',
      );
    }

    if (range.status == 200) {
      final JSArrayBuffer buffer = await range.arrayBuffer().toDart;
      final n = buffer.toDart.asUint8List().length;
      if (n == 1) {
        // Degenerate tiny file; acceptable.
        return 1;
      }
      throw StateError(
        'Server ignored Range for size probe on $url (HTTP 200, $n bytes). '
        'Refusing to download the whole file to learn its length. Need Accept-Ranges / HTTP 206.',
      );
    }

    throw StateError('Could not determine Content-Length for $url');
  }

  /// Parses the total size from a `Content-Range: bytes start-end/total` header.
  static int? parseTotalFromContentRange(String? contentRange) {
    if (contentRange == null || contentRange.isEmpty) return null;
    final slash = contentRange.lastIndexOf('/');
    if (slash < 0 || slash == contentRange.length - 1) return null;
    final total = contentRange.substring(slash + 1).trim();
    if (total == '*') return null;
    return int.parse(total);
  }

  Future<Uint8List> _readBytes(int position, int length) async {
    final end = position + length - 1;
    final headers = web.Headers()..set('Range', 'bytes=$position-$end');
    final response = await _fetch(web.RequestInit(method: 'GET', headers: headers, mode: 'cors'));

    if (response.status != 206 && response.status != 200) {
      throw StateError('Range GET failed for $url [$position-$end]: HTTP ${response.status}');
    }

    final JSArrayBuffer buffer = await response.arrayBuffer().toDart;
    final data = buffer.toDart.asUint8List();

    if (response.status == 200 && data.length > length) {
      throw StateError(
        'Server returned HTTP 200 with ${data.length} bytes for a Range request '
        '($length bytes wanted at $position). Chunked reads require Accept-Ranges / HTTP 206. '
        'Refusing to buffer the whole file.',
      );
    }

    if (response.status == 206 && data.length != length) {
      // Allow short read only at EOF (handled by callers via readFromFileAtMax).
      if (data.length > length) {
        throw StateError('Expected at most $length bytes at offset $position, got ${data.length}');
      }
    }

    if (data.length == length) return data;
    if (data.length < length) return data;
    return Uint8List.sublistView(data, 0, length);
  }

  @override
  void dispose() {
    _length = null;
  }

  @override
  Future<void> freeRessources() async {
    // Stateless HTTP client — nothing to free for isolates.
  }

  @override
  Future<Readbuffer> readFromFile(int length) async {
    assert(length > 0);
    final session = PerformanceProfiler().startSession(category: 'ReadbufferHttp.read');
    final data = await _readBytes(_position, length);
    if (data.length != length) {
      throw StateError('ReadbufferHttp.readFromFile expected $length bytes at $_position, got ${data.length}');
    }
    final result = Readbuffer(data, _position);
    session.complete();
    _position += length;
    return result;
  }

  @override
  Future<void> setPosition(int position) async {
    _position = position;
  }

  @override
  Future<Readbuffer> readFromFileAt(int position, int length) async {
    assert(length > 0);
    assert(position >= 0);
    final session = PerformanceProfiler().startSession(category: 'ReadbufferHttp.readAt');
    final data = await _readBytes(position, length);
    if (data.length != length) {
      throw StateError('ReadbufferHttp.readFromFileAt expected $length bytes at $position, got ${data.length}');
    }
    final result = Readbuffer(data, position);
    session.complete();
    return result;
  }

  @override
  Future<Readbuffer> readFromFileAtMax(int position, int maxLength) async {
    assert(maxLength > 0);
    assert(position >= 0);
    final session = PerformanceProfiler().startSession(category: 'ReadbufferHttp.readAt');
    final data = await _readBytes(position, maxLength);
    final result = Readbuffer(data, position);
    session.complete();
    return result;
  }

  @override
  Future<int> length() async {
    if (_length != null) return _length!;
    _length = await resolveContentLength();
    return _length!;
  }

  @override
  int getPosition() => _position;

  @override
  Stream<List<int>> get inputStream async* {
    final fileLength = await length();
    _position = 0;
    while (_position < fileLength) {
      final chunkSize = math.min(fileLength - _position, 10000);
      final readbuffer = await readFromFile(chunkSize);
      yield readbuffer.getBuffer(0, chunkSize);
    }
  }

  @override
  String toString() => 'ReadbufferHttp{url: $url, _length: $_length}';
}
