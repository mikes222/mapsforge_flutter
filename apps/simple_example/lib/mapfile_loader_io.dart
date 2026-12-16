import 'package:flutter/services.dart';
import 'package:mapsforge_flutter/mapsforge.dart';
import 'package:mapsforge_flutter_core/model.dart';
import 'package:mapsforge_flutter_mapfile/mapfile.dart';

// Datastore + MapPosition used by shared mapfile_loader.dart API.

/// Native / desktop / mobile: load the small Monaco asset into memory.
Future<Datastore> loadExampleMapfile({void Function(double progress)? onProgress}) async {
  onProgress?.call(0);
  final ByteData mapContent = await rootBundle.load('assets/monaco.map');
  onProgress?.call(1);
  return Mapfile.createFromContent(content: mapContent.buffer.asUint8List());
}

/// Monaco demo position.
Future<MapPosition> exampleStartPosition(Datastore datastore) async {
  return MapPosition(43.7399, 7.4262, 18);
}
