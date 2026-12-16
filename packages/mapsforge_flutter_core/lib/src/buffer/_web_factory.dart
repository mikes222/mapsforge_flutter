import 'dart:js_interop';

import 'package:mapsforge_flutter_core/src/buffer/readbuffer_opfs.dart';
import 'package:mapsforge_flutter_core/src/buffer/readbuffer_source.dart';
import 'package:web/web.dart' as web;

/// Factory for creating a [ReadbufferSource] on web (dart2js and dart2wasm).
///
/// [pathOrUrl] is treated as an OPFS file name (basename). The app must have
/// written the mapfile into OPFS before opening.
///
/// If [file] is a [web.FileSystemFileHandle], that handle is used directly.
ReadbufferSource createReadbufferSource(String pathOrUrl, [Object? file]) {
  if (file != null && file.isA<web.FileSystemFileHandle>()) {
    return ReadbufferOpfs.fromHandle(file as web.FileSystemFileHandle);
  }
  return ReadbufferOpfs(pathOrUrl);
}
