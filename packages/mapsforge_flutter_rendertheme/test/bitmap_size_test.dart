import 'package:mapsforge_flutter_rendertheme/renderinstruction.dart';
import 'package:test/test.dart';

/// A bitmap for which the theme sets only one of `symbol-width` and
/// `symbol-height`. How such a symbol is drawn is tested in
/// mapsforge_flutter_renderer's symbol_size_test.dart.
void main() {
  test(
    'a side derived from the image does not round to zero with symbol-percent',
    () {
      RenderinstructionSymbol symbol = RenderinstructionSymbol(0)
        ..setBitmapSrc('wide.svg')
        ..setBitmapWidth(10)
        ..setBitmapPercent(40);
      symbol.applyIntrinsicBitmapSize(100, 10);
      expect(symbol.getBitmapWidth(), 4);
      expect(symbol.getBitmapHeight(), 1);
    },
  );
}
