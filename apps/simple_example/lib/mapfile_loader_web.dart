import 'package:mapsforge_flutter/mapsforge.dart';
import 'package:mapsforge_flutter_core/model.dart';
import 'package:mapsforge_flutter_mapfile/mapfile.dart';

import 'opfs_map_downloader.dart';

/// Web (JS + Wasm): stream-download austria.map into OPFS, open via [ReadbufferOpfs].
Future<Datastore> loadExampleMapfile({void Function(double progress)? onProgress}) async {
  final downloader = OpfsMapDownloader();
  final source = await downloader.downloadToOpfs(
    onProgress: (received, total) {
      if (total > 0) onProgress?.call(received / total);
    },
  );
  return Mapfile.createFromSource(source: source);
}

/// Prefer the mapfile's own start position / bounding-box center.
Future<MapPosition> exampleStartPosition(Datastore datastore) async {
  if (datastore is Mapfile) {
    final start = await datastore.getStartPosition();
    final zoom = await datastore.getStartZoomLevel() ?? 8;
    if (start != null) {
      return MapPosition(start.latitude, start.longitude, zoom);
    }
  }
  // Austria-ish fallback
  return MapPosition(47.5, 14.0, 8);
}
