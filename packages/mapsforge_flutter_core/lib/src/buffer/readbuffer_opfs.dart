import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:mapsforge_flutter_core/src/buffer/readbuffer.dart';
import 'package:mapsforge_flutter_core/src/buffer/readbuffer_source.dart';
import 'package:mapsforge_flutter_core/src/utils/performance_profiler.dart';
import 'package:web/web.dart' as web;

/// [ReadbufferSource] backed by a file in the browser Origin Private File System (OPFS).
///
/// Compatible with both dart2js and dart2wasm (`package:web` / `dart:js_interop`).
/// Reads use [web.Blob.slice] + [web.Blob.arrayBuffer] so large mapfiles stay on disk
/// and only the requested byte ranges enter Dart memory.
///
/// The app is responsible for downloading and writing the file into OPFS; this class
/// only performs random-access reads.
class ReadbufferOpfs implements ReadbufferSource {
  /// OPFS file name (basename). Used when [_handle] is not yet resolved.
  final String? _fileName;

  web.FileSystemFileHandle? _handle;

  /// Cached [web.File] snapshot from the last [web.FileSystemFileHandle.getFile] call.
  web.File? _file;

  int? _length;
  int _position = 0;

  /// Opens (lazily) an existing OPFS file by [fileName].
  ///
  /// [fileName] may be a path; only the basename is used inside OPFS.
  ReadbufferOpfs(String fileName) : _fileName = _basename(fileName);

  /// Wraps an already-resolved OPFS file handle.
  ReadbufferOpfs.fromHandle(web.FileSystemFileHandle handle) : _handle = handle, _fileName = handle.name;

  static String _basename(String pathOrName) {
    final normalized = pathOrName.replaceAll('\\', '/');
    final idx = normalized.lastIndexOf('/');
    return idx >= 0 ? normalized.substring(idx + 1) : normalized;
  }

  /// Returns the OPFS root directory for this origin.
  static Future<web.FileSystemDirectoryHandle> rootDirectory() {
    return web.window.navigator.storage.getDirectory().toDart;
  }

  /// Creates or opens an OPFS file handle (for app-side writers).
  static Future<web.FileSystemFileHandle> getFileHandle(String fileName, {bool create = false}) async {
    final root = await rootDirectory();
    return root.getFileHandle(_basename(fileName), web.FileSystemGetFileOptions(create: create)).toDart;
  }

  Future<web.FileSystemFileHandle> _ensureHandle() async {
    if (_handle != null) return _handle!;
    final name = _fileName;
    if (name == null || name.isEmpty) {
      throw StateError('ReadbufferOpfs has neither a handle nor a file name');
    }
    final root = await rootDirectory();
    _handle = await root.getFileHandle(name).toDart;
    return _handle!;
  }

  Future<web.File> _ensureFile() async {
    if (_file != null) return _file!;
    final handle = await _ensureHandle();
    _file = await handle.getFile().toDart;
    _length ??= _file!.size;
    return _file!;
  }

  /// Drops the cached [web.File] so the next read reloads metadata after a rewrite.
  void invalidateCache() {
    _file = null;
    _length = null;
  }

  Future<Uint8List> _readBytes(int position, int length) async {
    final file = await _ensureFile();
    final end = math.min(position + length, file.size);
    if (position >= file.size || end <= position) {
      return Uint8List(0);
    }
    final blob = file.slice(position, end);
    final JSArrayBuffer buffer = await blob.arrayBuffer().toDart;
    return buffer.toDart.asUint8List();
  }

  @override
  void dispose() {
    _file = null;
    _handle = null;
    _length = null;
  }

  @override
  Future<void> freeRessources() async {
    // OPFS handles are not transferable to isolates; drop the File snapshot only.
    _file = null;
  }

  @override
  Future<Readbuffer> readFromFile(int length) async {
    assert(length > 0);
    final session = PerformanceProfiler().startSession(category: 'ReadbufferOpfs.read');
    final data = await _readBytes(_position, length);
    if (data.length != length) {
      throw StateError('ReadbufferOpfs.readFromFile expected $length bytes at $_position, got ${data.length}');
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
    final session = PerformanceProfiler().startSession(category: 'ReadbufferOpfs.readAt');
    final data = await _readBytes(position, length);
    if (data.length != length) {
      throw StateError('ReadbufferOpfs.readFromFileAt expected $length bytes at $position, got ${data.length}');
    }
    final result = Readbuffer(data, position);
    session.complete();
    return result;
  }

  @override
  Future<Readbuffer> readFromFileAtMax(int position, int maxLength) async {
    assert(maxLength > 0);
    assert(position >= 0);
    final session = PerformanceProfiler().startSession(category: 'ReadbufferOpfs.readAt');
    final data = await _readBytes(position, maxLength);
    final result = Readbuffer(data, position);
    session.complete();
    return result;
  }

  @override
  Future<int> length() async {
    if (_length != null) return _length!;
    final file = await _ensureFile();
    _length = file.size;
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
  String toString() {
    return 'ReadbufferOpfs{fileName: $_fileName, _length: $_length}';
  }
}
