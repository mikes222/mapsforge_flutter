import 'package:mapsforge_flutter_core/buffer.dart';
import 'package:mapsforge_flutter_core/model.dart';
import 'package:mapsforge_flutter_mapfile/mapfile.dart';

import 'opfs_map_downloader.dart';

/// Chunked Range download into OPFS. Returns the OPFS file name.
Future<String> downloadMapToOpfs({
  required String url,
  required String fileName,
  void Function(int received, int total)? onProgress,
}) async {
  final downloader = OpfsMapDownloader();
  await downloader.downloadToOpfs(url: url, fileName: fileName, onProgress: onProgress);
  return fileName;
}

/// Opens a mapfile already stored in OPFS (main-thread [Mapfile], no isolates).
Future<Datastore> openMapfileFromOpfs(String fileName) {
  return Mapfile.createFromSource(source: ReadbufferOpfs(fileName));
}

/// Opens a remote mapfile with on-demand HTTP Range reads (no OPFS download).
///
/// Requires CORS + Accept-Ranges on the map host (see `doc/web-opfs-readbuffer.md`).
Future<Datastore> openMapfileFromHttpRange(String url) {
  return Mapfile.createFromSource(source: ReadbufferHttp(url));
}
