import 'package:mapsforge_flutter_renderer/offline_renderer.dart';

/// Web: no filesystem hillshading / HGT providers.
Future<void> configureNativeSymbolFileLoader() async {}

Future<Renderer?> wrapWithHillshadingIfNeeded({
  required Renderer baseRenderer,
  required bool enableHillshading,
}) async {
  return null;
}
