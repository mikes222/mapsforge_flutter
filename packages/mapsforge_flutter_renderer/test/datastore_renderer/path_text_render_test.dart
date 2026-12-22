import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:mapsforge_flutter_core/model.dart';
import 'package:mapsforge_flutter_core/projection.dart';
import 'package:mapsforge_flutter_renderer/offline_renderer.dart';
import 'package:mapsforge_flutter_rendertheme/rendertheme.dart';

/// Where a text along a way is painted in a rendered tile.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const int zoomlevel = 16;
  const double fontSize = 20;
  const theme =
      '''
<rendertheme xmlns="http://mapsforge.org/renderTheme" version="6">
  <rule e="way" k="highway" v="*">
    <pathText k="name" font-size="$fontSize" fill="#ff0000" repeat-start="0" repeat-gap="0"/>
  </rule>
</rendertheme>''';

  /// The rows of the tile at (18°E, 46°N) that hold red pixels, relative to the row of a way running along 46°N
  /// from [fromLon] to [toLon] whose name is [name].
  Future<List<int>> redRows(WidgetTester tester, String name, double fromLon, double toLon) async {
    final projection = PixelProjection(zoomlevel);
    final tile = Tile(projection.longitudeToTileX(18), projection.latitudeToTileY(46), zoomlevel, 0);
    final wayRow = (projection.latitudeToPixelY(46) - tile.getLeftUpper().y).round();
    final bytes = await tester.runAsync(() async {
      final datastore = MemoryDatastore();
      datastore.addWay(
        Way(
          0,
          [const Tag('highway', 'residential'), Tag('name', name)],
          [
            [LatLong(46, fromLon), LatLong(46, toLon)],
          ],
          null,
        ),
      );
      final renderer = DatastoreRenderer(datastore, RenderThemeBuilder.createFromString(theme), useSeparateLabelLayer: false);
      final result = await renderer.executeJob(JobRequest(tile));
      final ui.Image image = result.picture!.convertPictureToImage();
      final ByteData data = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
      final size = image.width;
      image.dispose();
      return (data, size);
    });
    final (ByteData data, int size) = bytes!;
    final rows = <int>{};
    for (int y = 0; y < size; y++) {
      for (int x = 0; x < size; x++) {
        final i = (y * size + x) * 4;
        if (data.getUint8(i) > 200 && data.getUint8(i + 1) < 80 && data.getUint8(i + 2) < 80) rows.add(y - wayRow);
      }
    }
    return rows.toList()..sort();
  }

  testWidgets('a long name along a way is painted on one line, centred on the way', (tester) async {
    // far wider than a tile, where the text used to wrap onto further lines; the way starts in the tile, so its
    // first text (at repeat-start 0) crosses it
    final rows = await redRows(tester, 'A very long name of a road across the whole map', 17.998, 18.05);
    expect(rows, isNotEmpty);
    expect(rows.first, greaterThanOrEqualTo(-fontSize));
    expect(rows.last, lessThanOrEqualTo(fontSize));
  });

  testWidgets('a way drawn westwards gets its name on the way too', (tester) async {
    final rows = await redRows(tester, 'A very long name of a road across the whole map', 18.002, 17.95);
    expect(rows, isNotEmpty);
    expect(rows.first, greaterThanOrEqualTo(-fontSize));
    expect(rows.last, lessThanOrEqualTo(fontSize));
  });
}
