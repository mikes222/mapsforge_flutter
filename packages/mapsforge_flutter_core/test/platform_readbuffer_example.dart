import 'package:mapsforge_flutter_core/src/buffer/readbuffer_factory.dart';
import 'package:mapsforge_flutter_core/src/buffer/readbuffer_source.dart';

/// Example usage patterns for cross-platform file reading.
///
/// On native platforms [createReadbufferSource] opens a filesystem path.
/// On web: `http(s)://` → [ReadbufferHttp]; otherwise OPFS basename ([ReadbufferOpfs]).
class PlatformReadbufferExample {
  /// Reading a local file on native platforms, or an OPFS / HTTP Range source on web.
  static Future<void> readNamedFile(String filePathOrOpfsName) async {
    final source = createReadbufferSource(filePathOrOpfsName);

    final length = await source.length();
    print('File length: $length bytes');

    final buffer = await source.readFromFileAt(0, 1024);
    print('Read buffer offset ${buffer.offset}');

    source.dispose();
  }

  /// Integration helper: create a [ReadbufferSource] from a path / OPFS name / URL.
  static ReadbufferSource createMapfileSource({required String pathOrOpfsName}) {
    return createReadbufferSource(pathOrOpfsName);
  }
}
