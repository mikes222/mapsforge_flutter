import 'package:mapsforge_flutter_core/src/buffer/readbuffer.dart';
import 'package:mapsforge_flutter_core/src/buffer/readbuffer_source.dart';

/// Stub for non-web platforms. HTTP Range reads use the browser fetch API.
class ReadbufferHttp implements ReadbufferSource {
  final String url;

  ReadbufferHttp(this.url) {
    throw UnsupportedError('ReadbufferHttp is only available on web (JS/Wasm).');
  }

  static bool isHttpUrl(String pathOrUrl) {
    final lower = pathOrUrl.trimLeft().toLowerCase();
    return lower.startsWith('https://') || lower.startsWith('http://');
  }

  static int? parseTotalFromContentRange(String? contentRange) {
    if (contentRange == null || contentRange.isEmpty) return null;
    final slash = contentRange.lastIndexOf('/');
    if (slash < 0 || slash == contentRange.length - 1) return null;
    final total = contentRange.substring(slash + 1).trim();
    if (total == '*') return null;
    return int.parse(total);
  }

  @override
  void dispose() {}

  @override
  Future<void> freeRessources() async {}

  @override
  Future<int> length() => throw UnsupportedError('ReadbufferHttp is only available on web (JS/Wasm).');

  @override
  int getPosition() => 0;

  @override
  Future<void> setPosition(int position) async {}

  @override
  Future<Readbuffer> readFromFile(int length) => throw UnsupportedError('ReadbufferHttp is only available on web (JS/Wasm).');

  @override
  Future<Readbuffer> readFromFileAt(int position, int length) => throw UnsupportedError('ReadbufferHttp is only available on web (JS/Wasm).');

  @override
  Future<Readbuffer> readFromFileAtMax(int position, int maxLength) => throw UnsupportedError('ReadbufferHttp is only available on web (JS/Wasm).');

  @override
  Stream<List<int>> get inputStream => const Stream.empty();
}
