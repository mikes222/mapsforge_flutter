import 'dart:math';

import 'package:mapsforge_flutter_core/model.dart';
import 'package:mapsforge_flutter_core/projection.dart';
import 'package:mapsforge_flutter_rendertheme/model.dart';
import 'package:mapsforge_flutter_rendertheme/rendertheme.dart';
import 'package:test/test.dart';

/// Where a theme's pathText ends up on a way: which texts a way gets and where their boxes are.
void main() {
  const int zoom = 16;
  final projection = PixelProjection(zoom);
  const theme = '''
<rendertheme xmlns="http://mapsforge.org/renderTheme" version="6">
  <rule e="way" k="contour" v="*">
    <pathText k="ele" font-size="10" stroke-width="1" repeat-start="10" repeat-gap="100"/>
  </rule>
</rendertheme>''';
  late RenderthemeZoomlevel level;

  setUpAll(() {
    level = RenderThemeBuilder.createFromString(theme).prepareZoomlevel(zoom);
  });

  const double cx = 100000, cy = 100000;

  /// The texts placed along an open way through the map pixels [points].
  List<RenderInfo> textsAlong(List<Mappoint> points) {
    final way = Way(
      0,
      const [Tag('contour', 'yes'), Tag('ele', '2000')],
      [
        [for (final p in points) LatLong(projection.pixelYToLatitude(p.y), projection.pixelXToLongitude(p.x))],
      ],
      null,
    );
    final collection = LayerContainerCollection(level.maxLevels);
    final wayProperties = WayProperties(way, projection);
    for (final ri in level.matchOpenWay(Tile(0, 0, zoom, 0), way)) {
      ri.matchWay(collection.getLayer(0), wayProperties);
    }
    collection.reduce();
    return collection.clashingInfoCollection.renderInfos;
  }

  test('a straight way gets a text at repeat-start and every repeat-gap', () {
    final texts = textsAlong([const Mappoint(cx, cy), const Mappoint(cx + 400, cy)]);
    expect(texts, hasLength(3));
    final first = texts.first.getBoundaryAbsolute();
    // the box is around the text, which starts repeat-start into the way
    expect(first.left, closeTo(cx + 10, 1));
    expect(first.getCenter().y, closeTo(cy, 1e-3));
  });

  test('a winding way with gentle corners gets its texts', () {
    // 20 px segments turning 15° left and right in turn, like a contour line in a valley
    final points = <Mappoint>[const Mappoint(cx, cy)];
    double heading = 0;
    for (int i = 0; i < 40; i++) {
      heading += (i.isEven ? 15 : -15) * pi / 180;
      final last = points.last;
      points.add(Mappoint(last.x + 20 * cos(heading), last.y + 20 * sin(heading)));
    }
    expect(textsAlong(points), isNotEmpty);
  });

  test('a way bending steadily one way gets its texts all along', () {
    // a quarter circle of 400 px radius in 10 px segments: corners of 1.4°, all turning the same way
    final points = [for (int i = 0; i <= 63; i++) Mappoint(cx + 400 * cos(i * pi / 2 / 63), cy + 400 * sin(i * pi / 2 / 63))];
    // 628 px long: a text at repeat-start and every repeat-gap + text width, as on a straight way
    expect(textsAlong(points), hasLength(5));
  });

  test('a way with sharp corners gets no text across them', () {
    // 15 px steps zigzagging at 90°, shorter than the text: no window of the text's width stays straight
    final points = [for (int i = 0; i <= 20; i++) Mappoint(cx + 15.0 * i, cy + (i.isEven ? 0 : 15))];
    expect(textsAlong(points), isEmpty);
  });
}
