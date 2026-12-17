import 'dart:js_interop';

import 'package:mapsforge_flutter_core/src/buffer/readbuffer_http.dart';
import 'package:mapsforge_flutter_core/src/buffer/readbuffer_opfs.dart';
import 'package:mapsforge_flutter_core/src/buffer/readbuffer_source.dart';
import 'package:web/web.dart' as web;

/// Factory for creating a [ReadbufferSource] on web (dart2js and dart2wasm).
///
/// - If [file] is a [web.FileSystemFileHandle], that OPFS handle is used.
/// - If [pathOrUrl] is an `http(s)://` URL → [ReadbufferHttp] (on-demand Range GETs).
/// - Otherwise [pathOrUrl] is an OPFS file name (basename) → [ReadbufferOpfs].
ReadbufferSource createReadbufferSource(String pathOrUrl, [Object? file]) {
  if (file != null && file.isA<web.FileSystemFileHandle>()) {
    return ReadbufferOpfs.fromHandle(file as web.FileSystemFileHandle);
  }
  if (ReadbufferHttp.isHttpUrl(pathOrUrl)) {
    return ReadbufferHttp(pathOrUrl);
  }
  return ReadbufferOpfs(pathOrUrl);
}
