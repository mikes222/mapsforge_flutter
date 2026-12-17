import 'package:mapsforge_flutter_core/buffer.dart';
import 'package:test/test.dart';

void main() {
  group('ReadbufferHttp helpers', () {
    test('isHttpUrl detects absolute http(s) URLs', () {
      expect(ReadbufferHttp.isHttpUrl('https://example.com/a.map'), isTrue);
      expect(ReadbufferHttp.isHttpUrl('http://localhost:8080/a.map'), isTrue);
      expect(ReadbufferHttp.isHttpUrl('  HTTPS://EXAMPLE.COM/a.map'), isTrue);
      expect(ReadbufferHttp.isHttpUrl('austria.map'), isFalse);
      expect(ReadbufferHttp.isHttpUrl('/data/austria.map'), isFalse);
      expect(ReadbufferHttp.isHttpUrl('file:///tmp/a.map'), isFalse);
    });

    test('parseTotalFromContentRange', () {
      expect(ReadbufferHttp.parseTotalFromContentRange('bytes 0-0/12345'), 12345);
      expect(ReadbufferHttp.parseTotalFromContentRange('bytes 100-199/1000'), 1000);
      expect(ReadbufferHttp.parseTotalFromContentRange('bytes 0-0/*'), isNull);
      expect(ReadbufferHttp.parseTotalFromContentRange(null), isNull);
      expect(ReadbufferHttp.parseTotalFromContentRange(''), isNull);
    });
  });
}
