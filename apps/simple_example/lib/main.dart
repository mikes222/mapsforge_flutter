import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:logging/logging.dart';
import 'package:mapsforge_flutter/mapsforge.dart';
import 'package:mapsforge_flutter_core/model.dart';
import 'package:mapsforge_flutter_core/utils.dart';
import 'package:mapsforge_flutter_renderer/cache.dart';
import 'package:mapsforge_flutter_renderer/shape_painter.dart';
import 'package:mapsforge_flutter_renderer/ui.dart';

import 'mapfile_loader.dart';

void main() {
  _initLogging();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(title: 'Mapsforge simple example', home: MyHomePage());
  }
}

//////////////////////////////////////////////////////////////////////////////

class MyHomePage extends StatefulWidget {
  MyHomePage({super.key});

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

//////////////////////////////////////////////////////////////////////////////

class _MyHomePageState extends State<MyHomePage> {
  /// FutureBuilder should never call the method directly according to its documentation to avoid creating the model multiple times.
  Future? _createModelFuture;

  MapModel? _mapModel;

  double _loadProgress = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // FutureBuilder should NOT call the future directly because we would risk creating the model multiple times. Instead this is the first
    // time we can create the future AND having the context.
    _createModelFuture ??= createModel(context);
  }

  @override
  Future<void> dispose() async {
    // mapModel must be disposed after use
    await _mapModel?.dispose();
    // The following caches also may be disposed. If you intend to start a new map it may make sense to keep them for faster startup
    SymbolCacheMgr().dispose();
    ParagraphCacheMgr().dispose();
    PainterFactory().dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final title = kIsWeb ? 'Mapsforge web (OPFS austria.map)' : 'Mapsforge simple example';
    return Scaffold(
      appBar: AppBar(backgroundColor: Theme.of(context).colorScheme.inversePrimary, title: Text(title)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(8.0),
          child: Container(
            decoration: BoxDecoration(border: BoxBorder.all(color: Colors.green)),
            // create a future widget to asynchronously create the necessary MapModel
            child: FutureBuilder(
              future: _createModelFuture,
              builder: (BuildContext context, AsyncSnapshot snapshot) {
                if (snapshot.error != null) {
                  // an error occured, show it on screen
                  return ErrorhelperWidget(error: snapshot.error!, stackTrace: snapshot.stackTrace);
                }
                if (snapshot.data != null) {
                  // cool we have already the MapModel so we can start the view
                  MapModel mapsforgeModel = snapshot.data;
                  return MapsforgeView(mapModel: mapsforgeModel);
                }
                // mapModel is still not availabe or no position defined
                return Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const CircularProgressIndicator(),
                    if (kIsWeb) ...[
                      const SizedBox(height: 16),
                      Text('Downloading austria.map into OPFS… ${(_loadProgress * 100).toStringAsFixed(0)}%'),
                      const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 32),
                        child: LinearProgressIndicator(value: _loadProgress > 0 ? _loadProgress : null),
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Future<MapModel> createModel(BuildContext context) async {
    // find the device to pixel ratio end set the global property accordingly. This will shrink the tiles, requires to produce more tiles but makes the
    // map crispier.
    double ratio = MediaQuery.devicePixelRatioOf(context);
    MapsforgeSettingsMgr().setDeviceScaleFactor(ratio);

    final datastore = await loadExampleMapfile(
      onProgress: (progress) {
        if (!mounted) return;
        setState(() => _loadProgress = progress);
      },
    );

    // Now instantiate our mapModel. Our map does not support zoomlevel beyond 21 so restrict the zoomlevel range. MapModel must be disposed after use.
    // On web we intentionally use main-thread Mapfile (no IsolateMapfile).
    _mapModel = await MapModelHelper.createOfflineMapModel(datastore: datastore, zoomlevelRange: const ZoomlevelRange(0, 21));

    final mapPosition = await exampleStartPosition(datastore);
    _mapModel!.setPosition(mapPosition);

    return _mapModel!;
  }
}

/////////////////////////////////////////////////////////////////////////////

void _initLogging() {
  // Print output to console.
  Logger.root.onRecord.listen((LogRecord r) {
    print('${r.time}\t${r.loggerName}\t[${r.level.name}]:\t${r.message}');
  });
  Logger.root.level = Level.FINEST;
}
