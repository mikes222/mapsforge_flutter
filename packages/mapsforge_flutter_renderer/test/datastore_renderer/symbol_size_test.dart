import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:mapsforge_flutter_core/model.dart';
import 'package:mapsforge_flutter_core/projection.dart';
import 'package:mapsforge_flutter_renderer/cache.dart';
import 'package:mapsforge_flutter_renderer/offline_renderer.dart';
import 'package:mapsforge_flutter_renderer/ui.dart';
import 'package:mapsforge_flutter_rendertheme/rendertheme.dart';

import '../test_asset_bundle.dart';

/// A symbol for which the theme sets only `symbol-width` or only
/// `symbol-height` keeps the proportions of its image, as in mapsforge,
/// instead of getting 20 px for the other side.
///
///     cd packages/mapsforge_flutter_renderer
///     flutter test test/datastore_renderer/symbol_size_test.dart
///
/// The images are solid red: `red_wide.svg` is 40×10, `red_tall.png` 10×40.
/// Each test draws POIs with the library's own [DatastoreRenderer] and
/// measures the red pixels. A one-sided symbol is compared with the same
/// image given both sides explicitly, so the checks do not depend on the
/// scale settings.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SymbolCacheMgr().symbolCache = FileSymbolCache();
    SymbolCacheMgr().symbolCache.addLoader(
      "jar:",
      ImageBundleLoader(bundle: TestAssetBundle("test/assets")),
    );
  });

  const int zoomlevel = 16;
  final PixelProjection projection = PixelProjection(zoomlevel);
  final Tile tile = Tile(
    projection.longitudeToTileX(18),
    projection.latitudeToTileY(46),
    zoomlevel,
    0,
  );
  final double tileLeft = tile.tileX * projection.tileSize;
  final double tileTop = tile.tileY * projection.tileSize;
  final double centerX = projection.tileSize / 2;
  final double centerY = projection.tileSize / 2;

  /// The POI [dx] pixels right of the middle of the tile.
  LatLong poiAt(double dx) => LatLong(
    projection.pixelYToLatitude(tileTop + centerY),
    projection.pixelXToLongitude(tileLeft + centerX + dx),
  );

  /// Draws a POI with [symbol] (a `<symbol>` element) at each of the
  /// horizontal offsets [dxs] from the middle of the tile and returns the box
  /// of the red pixels.
  Future<ui.Rect> drawnBox(
    WidgetTester tester,
    String symbol, {
    List<double> dxs = const [0],
  }) async {
    ui.Rect? rect = await tester.runAsync<ui.Rect?>(() async {
      Rendertheme renderTheme = RenderThemeBuilder.createFromString(
        '''<?xml version="1.0" encoding="UTF-8"?>
<rendertheme xmlns="http://mapsforge.org/renderTheme" version="6" map-background="#ffffff">
  <rule e="node" k="test" v="symbol">
    $symbol
  </rule>
</rendertheme>''',
      );
      MemoryDatastore datastore = MemoryDatastore();
      for (double dx in dxs) {
        datastore.addPoi(
          PointOfInterest(
            0,
            TagCollection(tags: [const Tag('test', 'symbol')]),
            poiAt(dx),
          ),
        );
      }
      DatastoreRenderer renderer = DatastoreRenderer(
        datastore,
        renderTheme,
        useSeparateLabelLayer: false,
      );
      addTearDown(renderer.dispose);
      JobResult jobResult = await renderer.executeJob(JobRequest(tile));
      expect(jobResult.picture, isNotNull);
      addTearDown(jobResult.picture!.dispose);
      TilePicture picture = jobResult.picture!;
      ui.Image image =
          picture.getImage() ??
          picture.getPicture()!.toImageSync(
            projection.tileSize.round(),
            projection.tileSize.round(),
          );
      addTearDown(image.dispose);
      ByteData rgba = (await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!;
      return _redBox(rgba, image.width, image.height);
    });
    expect(rect, isNotNull, reason: "the symbol should be drawn");
    return rect!;
  }

  void expectSameBox(ui.Rect actual, ui.Rect expected) {
    String reason = "drawn $actual, expected $expected";
    expect(actual.width, closeTo(expected.width, 1), reason: reason);
    expect(actual.height, closeTo(expected.height, 1), reason: reason);
    expect(actual.center.dx, closeTo(expected.center.dx, 1), reason: reason);
    expect(actual.center.dy, closeTo(expected.center.dy, 1), reason: reason);
  }

  testWidgets(
    'symbol-height only: a 40×10 SVG at height 20 is drawn as at 80×20',
    (WidgetTester tester) async {
      ui.Rect explicit = await drawnBox(
        tester,
        '<symbol src="jar:symbols/red_wide.svg" symbol-width="80" symbol-height="20"/>',
      );
      ui.Rect heightOnly = await drawnBox(
        tester,
        '<symbol src="jar:symbols/red_wide.svg" symbol-height="20"/>',
      );
      expectSameBox(heightOnly, explicit);
    },
  );

  testWidgets('symbol-width only: a 10×40 PNG at width 4 is drawn as at 4×16', (
    WidgetTester tester,
  ) async {
    ui.Rect explicit = await drawnBox(
      tester,
      '<symbol src="jar:symbols/red_tall.png" symbol-width="4" symbol-height="16"/>',
    );
    ui.Rect widthOnly = await drawnBox(
      tester,
      '<symbol src="jar:symbols/red_tall.png" symbol-width="4"/>',
    );
    expectSameBox(widthOnly, explicit);
  });

  testWidgets(
    'symbol-height only: labels are placed with the derived width, so two overlapping symbols are not both drawn',
    (WidgetTester tester) async {
      const String symbol =
          '<symbol src="jar:symbols/red_wide.svg" symbol-height="10"/>';
      ui.Rect single = await drawnBox(
        tester,
        '<symbol src="jar:symbols/red_wide.svg" symbol-width="40" symbol-height="10"/>',
      );
      // Three quarters of a symbol apart: they overlap at the image's
      // proportions, and would not if placement assumed the 20 px default.
      double distance = single.width * 0.75;
      ui.Rect pair = await drawnBox(tester, symbol, dxs: [0, distance]);
      expect(
        pair.width,
        closeTo(single.width, 1),
        reason:
            "only one of two overlapping symbols should be drawn; drawn $pair, one symbol $single",
      );
    },
  );

  testWidgets(
    "both sides set: the theme's size is kept, not the image's proportions",
    (WidgetTester tester) async {
      ui.Rect rect = await drawnBox(
        tester,
        '<symbol src="jar:symbols/red_wide.svg" symbol-width="20" symbol-height="20"/>',
      );
      expect(rect.width / rect.height, closeTo(1, 0.1), reason: "drawn $rect");
    },
  );
}

/// The bounding box of the clearly red pixels, or null if there are none.
ui.Rect? _redBox(ByteData rgba, int width, int height) {
  int left = width, top = height, right = -1, bottom = -1;
  for (int y = 0; y < height; y++) {
    for (int x = 0; x < width; x++) {
      int offset = (y * width + x) * 4;
      int r = rgba.getUint8(offset),
          g = rgba.getUint8(offset + 1),
          b = rgba.getUint8(offset + 2);
      if (r > 200 && g < 80 && b < 80) {
        if (x < left) left = x;
        if (x > right) right = x;
        if (y < top) top = y;
        if (y > bottom) bottom = y;
      }
    }
  }
  if (right < 0) return null;
  return ui.Rect.fromLTRB(
    left.toDouble(),
    top.toDouble(),
    right + 1.0,
    bottom + 1.0,
  );
}
