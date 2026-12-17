import 'package:mapsforge_flutter_renderer/cache.dart';
import 'package:mapsforge_flutter_renderer/offline_renderer.dart';
import 'package:path_provider/path_provider.dart';

/// Native-only: register filesystem image loader used by hillshading themes.
Future<void> configureNativeSymbolFileLoader() async {
  final directory = await getTemporaryDirectory();
  SymbolCacheMgr().addLoader('file:ele_res/', ImageFileLoader(pathPrefix: '${directory.path}/sicilia_oam/'));
}

/// Native-only: wrap [baseRenderer] with [HgtRenderer] when hillshading is requested.
Future<Renderer?> wrapWithHillshadingIfNeeded({
  required Renderer baseRenderer,
  required bool enableHillshading,
}) async {
  if (!enableHillshading) return null;
  final hgtProvider = NoaaFileProvider(directoryPath: (await getTemporaryDirectory()).path);
  return HgtRenderer(
    tileColorRenderer: HgtTileColorRenderer(maxElevation: 2000),
    hgtProvider: hgtProvider,
  );
}
