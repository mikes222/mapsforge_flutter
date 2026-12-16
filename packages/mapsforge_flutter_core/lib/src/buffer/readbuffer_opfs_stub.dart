import 'package:mapsforge_flutter_core/src/buffer/readbuffer.dart';
import 'package:mapsforge_flutter_core/src/buffer/readbuffer_source.dart';

/// Stub for non-web platforms. OPFS is only available in the browser.
class ReadbufferOpfs implements ReadbufferSource {
  ReadbufferOpfs(String fileName) {
    throw UnsupportedError('ReadbufferOpfs is only available on web (OPFS).');
  }

  ReadbufferOpfs.fromHandle(Object handle) {
    throw UnsupportedError('ReadbufferOpfs is only available on web (OPFS).');
  }

  static Future<Object> rootDirectory() async {
    throw UnsupportedError('ReadbufferOpfs is only available on web (OPFS).');
  }

  static Future<Object> getFileHandle(String fileName, {bool create = false}) async {
    throw UnsupportedError('ReadbufferOpfs is only available on web (OPFS).');
  }

  void invalidateCache() {}

  @override
  void dispose() {}

  @override
  Future<void> freeRessources() async {}

  @override
  Future<int> length() => throw UnsupportedError('ReadbufferOpfs is only available on web (OPFS).');

  @override
  int getPosition() => 0;

  @override
  Future<void> setPosition(int position) async {}

  @override
  Future<Readbuffer> readFromFile(int length) => throw UnsupportedError('ReadbufferOpfs is only available on web (OPFS).');

  @override
  Future<Readbuffer> readFromFileAt(int position, int length) => throw UnsupportedError('ReadbufferOpfs is only available on web (OPFS).');

  @override
  Future<Readbuffer> readFromFileAtMax(int position, int maxLength) => throw UnsupportedError('ReadbufferOpfs is only available on web (OPFS).');

  @override
  Stream<List<int>> get inputStream => const Stream.empty();
}
