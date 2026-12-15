import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:mapsforge_flutter_core/model.dart';
import 'package:mapsforge_flutter_core/projection.dart';
import 'package:mapsforge_flutter_core/utils.dart';
import 'package:mapsforge_flutter_renderer/offline_renderer.dart';
import 'package:mapsforge_flutter_renderer/ui.dart';
import 'package:mapsforge_flutter_rendertheme/rendertheme.dart';

/// A datastore that covers [box] only, up to zoom level 12, like a map file.
class _BoundedDatastore extends MemoryDatastore {
  _BoundedDatastore(this.box);

  final BoundingBox box;

  @override
  Future<bool> supportsTile(Tile tile) async => tile.zoomLevel <= 12 && tile.getBoundingBox().intersects(box);

  /// Calls of [getBoundingBox] on this instance (not on a copy in an isolate).
  int boundingBoxCalls = 0;

  @override
  Future<BoundingBox> getBoundingBox() async {
    ++boundingBoxCalls;
    return box;
  }
}

/// A [_BoundedDatastore] whose bounding box arrives only when [release] is called.
class _SlowBoundsDatastore extends _BoundedDatastore {
  _SlowBoundsDatastore(super.box);

  final Completer<void> _released = Completer();
  final Completer<void> asked = Completer();

  void release() => _released.complete();

  @override
  Future<BoundingBox> getBoundingBox() async {
    if (!asked.isCompleted) asked.complete();
    await _released.future;
    return box;
  }
}

String _theme(String outside) =>
    '<?xml version="1.0" encoding="UTF-8"?>'
    '<rendertheme xmlns="http://mapsforge.org/renderTheme" version="5" map-background="#FFFFFF" $outside>'
    '<rule e="way" k="natural" v="water"><area fill="#0000FF"/></rule>'
    '<rule e="node" k="place" v="*"><caption k="name" font-size="20" fill="#FFFF0000"/></rule>'
    '</rendertheme>';

Future<Rendertheme> _rendertheme(String outside) async => RenderThemeBuilder.createFromString(_theme(outside));

/// The pixels of [picture], which is disposed.
Future<ByteData> _pixels(TilePicture picture) async {
  ui.Image image = picture.getImage() ?? await picture.getPicture()!.toImage(256, 256);
  try {
    return (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
  } finally {
    image.dispose();
    picture.dispose();
  }
}

/// RGBA of the pixel at x, y.
List<int> _at(ByteData data, int x, int y) {
  int i = (y * 256 + x) * 4;
  return [for (int k = 0; k < 4; k++) data.getUint8(i + k)];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => MapsforgeSettingsMgr().tileSize = 256);

  // the map: one degree square, with water over all of it
  final box = const BoundingBox(46.0, 17.0, 47.0, 18.0);
  _BoundedDatastore datastore() => _BoundedDatastore(box)
    ..addWay(
      Way(
        0,
        const [Tag('natural', 'water')],
        [
          [LatLong(45.5, 16.5), LatLong(47.5, 16.5), LatLong(47.5, 18.5), LatLong(45.5, 18.5), LatLong(45.5, 16.5)],
        ],
        null,
      ),
    );
  const int zoom = 9;
  final projection = MercatorProjection.fromZoomlevel(zoom);

  testWidgets('a tile outside the map is filled with map-background-outside', (tester) async {
    await tester.runAsync(() async {
      DatastoreRenderer renderer = DatastoreRenderer(datastore(), await _rendertheme('map-background-outside="#FF00FF00"'), useIsolateReader: false);
      addTearDown(renderer.dispose);
      Tile tile = Tile(projection.longitudeToTileX(10), projection.latitudeToTileY(40), zoom, 0);
      JobResult result = await renderer.executeJob(JobRequest(tile));
      expect(result.result, JOBRESULT.NORMAL);
      ByteData data = await _pixels(result.picture!);
      expect(_at(data, 128, 128), [0, 255, 0, 255]);
    });
  });

  testWidgets('without map-background-outside a tile outside the map stays unsupported', (tester) async {
    await tester.runAsync(() async {
      DatastoreRenderer renderer = DatastoreRenderer(datastore(), await _rendertheme(''), useIsolateReader: false);
      addTearDown(renderer.dispose);
      Tile tile = Tile(projection.longitudeToTileX(10), projection.latitudeToTileY(40), zoom, 0);
      JobResult result = await renderer.executeJob(JobRequest(tile));
      expect(result.result, JOBRESULT.UNSUPPORTED);
    });
  });

  testWidgets('the part of an edge tile outside the map is filled, the rest is drawn', (tester) async {
    await tester.runAsync(() async {
      DatastoreRenderer renderer = DatastoreRenderer(datastore(), await _rendertheme('map-background-outside="#FF00FF00"'), useIsolateReader: false);
      addTearDown(renderer.dispose);
      // the tile with the map's south-west corner
      Tile tile = Tile(projection.longitudeToTileX(17.0), projection.latitudeToTileY(46.0), zoom, 0);
      PixelProjection pixels = PixelProjection(zoom);
      Mappoint leftUpper = pixels.getLeftUpper(tile);
      int west = (pixels.longitudeToPixelX(17.0) - leftUpper.x).round();
      int south = (pixels.latitudeToPixelY(46.0) - leftUpper.y).round();
      expect(west, inInclusiveRange(10, 245));
      expect(south, inInclusiveRange(10, 245));
      JobResult result = await renderer.executeJob(JobRequest(tile));
      expect(result.result, JOBRESULT.NORMAL);
      ByteData data = await _pixels(result.picture!);
      // inside: the water
      expect(_at(data, west + 5, south - 5), [0, 0, 255, 255]);
      // west of the map, and south of it: the outside colour, over the water
      expect(_at(data, west - 5, south - 5), [0, 255, 0, 255]);
      expect(_at(data, west + 5, south + 5), [0, 255, 0, 255]);
    });
  });

  testWidgets('a tile in the map at a zoom level it does not cover stays unsupported', (tester) async {
    await tester.runAsync(() async {
      DatastoreRenderer renderer = DatastoreRenderer(datastore(), await _rendertheme('map-background-outside="#FF00FF00"'), useIsolateReader: false);
      addTearDown(renderer.dispose);
      final projection14 = MercatorProjection.fromZoomlevel(14);
      Tile tile = Tile(projection14.longitudeToTileX(17.5), projection14.latitudeToTileY(46.5), 14, 0);
      JobResult result = await renderer.executeJob(JobRequest(tile));
      expect(result.result, JOBRESULT.UNSUPPORTED);
    });
  });

  testWidgets('a transparent map-background-outside clears what was drawn outside the map', (tester) async {
    await tester.runAsync(() async {
      DatastoreRenderer renderer = DatastoreRenderer(datastore(), await _rendertheme('map-background-outside="#00FFFFFF"'), useIsolateReader: false);
      addTearDown(renderer.dispose);
      Tile tile = Tile(projection.longitudeToTileX(17.0), projection.latitudeToTileY(46.0), zoom, 0);
      PixelProjection pixels = PixelProjection(zoom);
      Mappoint leftUpper = pixels.getLeftUpper(tile);
      int west = (pixels.longitudeToPixelX(17.0) - leftUpper.x).round();
      int south = (pixels.latitudeToPixelY(46.0) - leftUpper.y).round();
      JobResult result = await renderer.executeJob(JobRequest(tile));
      expect(result.result, JOBRESULT.NORMAL);
      ByteData data = await _pixels(result.picture!);
      expect(_at(data, west + 5, south - 5), [0, 0, 255, 255]);
      expect(_at(data, west - 5, south - 5)[3], 0);
      expect(_at(data, west + 5, south + 5)[3], 0);
    });
  });

  testWidgets('with the reader in an isolate, the bounding box comes from there', (tester) async {
    await tester.runAsync(() async {
      _BoundedDatastore store = datastore();
      DatastoreRenderer renderer = DatastoreRenderer(store, await _rendertheme('map-background-outside="#FF00FF00"'), useIsolateReader: true);
      addTearDown(renderer.dispose);
      Tile outside = Tile(projection.longitudeToTileX(10), projection.latitudeToTileY(40), zoom, 0);
      JobResult result = await renderer.executeJob(JobRequest(outside));
      expect(result.result, JOBRESULT.NORMAL);
      expect(_at(await _pixels(result.picture!), 128, 128), [0, 255, 0, 255]);
      Tile edge = Tile(projection.longitudeToTileX(17.0), projection.latitudeToTileY(46.0), zoom, 0);
      PixelProjection pixels = PixelProjection(zoom);
      Mappoint leftUpper = pixels.getLeftUpper(edge);
      int west = (pixels.longitudeToPixelX(17.0) - leftUpper.x).round();
      int south = (pixels.latitudeToPixelY(46.0) - leftUpper.y).round();
      ByteData data = await _pixels((await renderer.executeJob(JobRequest(edge))).picture!);
      expect(_at(data, west + 5, south - 5), [0, 0, 255, 255]);
      expect(_at(data, west - 5, south - 5), [0, 255, 0, 255]);
      // read in the reader isolate, from its copy of the datastore
      expect(store.boundingBoxCalls, 0);
    });
  });

  testWidgets('labels drawn into the tile are cut at the edge of the map', (tester) async {
    await tester.runAsync(() async {
      // a tile on the west edge of the map, away from its corners
      Tile tile = Tile(projection.longitudeToTileX(17.0), projection.latitudeToTileY(46.5), zoom, 0);
      PixelProjection pixels = PixelProjection(zoom);
      Mappoint leftUpper = pixels.getLeftUpper(tile);
      int west = (pixels.longitudeToPixelX(17.0) - leftUpper.x).round();
      expect(west, inInclusiveRange(30, 225));
      const int y = 128;
      // a place just inside the west edge, with a name wide enough to reach well across it
      _BoundedDatastore store = datastore()
        ..addPoi(
          PointOfInterest(
            0,
            TagCollection(tags: const [Tag('place', 'village'), Tag('name', 'WWWWWWWW')]),
            LatLong(pixels.pixelYToLatitude(leftUpper.y + y), pixels.pixelXToLongitude(leftUpper.x + west + 1)),
          ),
        );
      DatastoreRenderer renderer = DatastoreRenderer(
        store,
        await _rendertheme('map-background-outside="#FF00FF00"'),
        useIsolateReader: false,
        useSeparateLabelLayer: false,
      );
      addTearDown(renderer.dispose);
      JobResult result = await renderer.executeJob(JobRequest(tile));
      expect(result.result, JOBRESULT.NORMAL);
      ByteData data = await _pixels(result.picture!);
      bool redAround(int x) => [for (int dy = -15; dy <= 15; dy++) _at(data, x, y + dy)].any((p) => p[0] > 200 && p[1] < 50 && p[2] < 50);
      // the name is drawn inside the map, and covered by the outside colour west of it
      expect(redAround(west + 20), isTrue);
      expect(redAround(west - 20), isFalse);
      expect(_at(data, west - 20, y), [0, 255, 0, 255]);
    });
  });

  testWidgets('each tile outside the map can be disposed on its own', (tester) async {
    await tester.runAsync(() async {
      DatastoreRenderer renderer = DatastoreRenderer(datastore(), await _rendertheme('map-background-outside="#FF00FF00"'), useIsolateReader: false);
      addTearDown(renderer.dispose);
      JobResult first = await renderer.executeJob(JobRequest(Tile(projection.longitudeToTileX(10), projection.latitudeToTileY(40), zoom, 0)));
      JobResult second = await renderer.executeJob(JobRequest(Tile(projection.longitudeToTileX(11), projection.latitudeToTileY(40), zoom, 0)));
      // one bitmap behind both
      ui.Image a = first.picture!.getImage()!, b = second.picture!.getImage()!;
      expect(a.isCloneOf(b), isTrue);
      a.dispose();
      b.dispose();
      first.picture!.dispose();
      expect(_at(await _pixels(second.picture!), 128, 128), [0, 255, 0, 255]);
      JobResult third = await renderer.executeJob(JobRequest(Tile(projection.longitudeToTileX(12), projection.latitudeToTileY(40), zoom, 0)));
      expect(_at(await _pixels(third.picture!), 128, 128), [0, 255, 0, 255]);
    });
  });

  testWidgets('a renderer disposed while it reads the bounding box fails the job', (tester) async {
    await tester.runAsync(() async {
      _SlowBoundsDatastore store = _SlowBoundsDatastore(box);
      DatastoreRenderer renderer = DatastoreRenderer(store, await _rendertheme('map-background-outside="#FF00FF00"'), useIsolateReader: false);
      Future<JobResult> job = renderer.executeJob(JobRequest(Tile(projection.longitudeToTileX(10), projection.latitudeToTileY(40), zoom, 0)));
      // a renderer that never asks for the bounding box finishes the job first
      await Future.any([store.asked.future, job.then((_) {})]);
      expect(store.asked.isCompleted, isTrue);
      renderer.dispose();
      store.release();
      await expectLater(job, throwsStateError);
    });
  });
}
