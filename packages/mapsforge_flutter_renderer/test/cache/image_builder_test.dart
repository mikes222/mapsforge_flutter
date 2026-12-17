import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mapsforge_flutter_renderer/src/cache/image_builder.dart';
import 'package:mapsforge_flutter_renderer/src/ui/symbol_image.dart';

/// Left half opaque black, right half empty, in a [viewBox]-unit square
/// declared the way `s_trailhead.svg` of the Rudy map theme does it.
Uint8List _halfSvg(int viewBox) => Uint8List.fromList(
  utf8.encode(
    '<svg width="100%" height="100%" viewBox="0 0 $viewBox $viewBox" '
    'xmlns="http://www.w3.org/2000/svg">'
    '<rect x="0" y="0" width="${viewBox / 2}" height="$viewBox" fill="#000000"/>'
    '</svg>',
  ),
);

/// Top-left quarter opaque black, the rest empty: its edges show the scale
/// on each axis.
Uint8List _quarterSvg(int viewBox) => Uint8List.fromList(
  utf8.encode(
    '<svg width="100%" height="100%" viewBox="0 0 $viewBox $viewBox" '
    'xmlns="http://www.w3.org/2000/svg">'
    '<rect x="0" y="0" width="${viewBox / 2}" height="${viewBox / 2}" fill="#000000"/>'
    '</svg>',
  ),
);

Future<List<int>> _alphaColumn(SymbolImage symbol, int x) async {
  final ui.Image image = symbol.expose();
  final ByteData data = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
  return [for (int y = 0; y < image.height; y++) data.getUint8((y * image.width + x) * 4 + 3)];
}

Future<List<int>> _alphaRow(SymbolImage symbol, int y) async {
  final ui.Image image = symbol.expose();
  final ByteData data = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
  return [for (int x = 0; x < image.width; x++) data.getUint8((y * image.width + x) * 4 + 3)];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const ImageBuilder builder = ImageBuilder();

  testWidgets('a small SVG is rasterised at the target size, not upscaled: the edge stays sharp', (tester) async {
    await tester.runAsync(() async {
      final SymbolImage symbol = await builder.createSvgSymbol(_halfSvg(10), 44, 44);
      expect(symbol.getWidth(), 44);
      expect(symbol.getHeight(), 44);
      final List<int> alpha = await _alphaRow(symbol, 22);
      // Drawn at 10×10 and resized, the edge at x = 22 smears over several
      // columns of partial alpha; drawn at 44×44 it is one pixel boundary.
      expect(alpha.sublist(0, 22), everyElement(255));
      expect(alpha.sublist(22), everyElement(0));
      symbol.dispose();
    });
  });

  testWidgets('a non-uniform target stretches each axis to its own size, still sharp', (tester) async {
    await tester.runAsync(() async {
      final SymbolImage symbol = await builder.createSvgSymbol(_quarterSvg(10), 44, 20);
      expect(symbol.getWidth(), 44);
      expect(symbol.getHeight(), 20);
      // The quarter is 22 px wide and 10 px tall: each axis has its own scale.
      final List<int> row = await _alphaRow(symbol, 5);
      expect(row.sublist(0, 22), everyElement(255));
      expect(row.sublist(22), everyElement(0));
      final List<int> column = await _alphaColumn(symbol, 11);
      expect(column.sublist(0, 10), everyElement(255));
      expect(column.sublist(10), everyElement(0));
      symbol.dispose();
    });
  });

  testWidgets('a large SVG is drawn straight at the target size too', (tester) async {
    await tester.runAsync(() async {
      final SymbolImage symbol = await builder.createSvgSymbol(_halfSvg(580), 40, 40);
      expect(symbol.getWidth(), 40);
      expect(symbol.getHeight(), 40);
      final List<int> alpha = await _alphaRow(symbol, 20);
      expect(alpha.sublist(0, 20), everyElement(255));
      expect(alpha.sublist(20), everyElement(0));
      symbol.dispose();
    });
  });

  testWidgets('without a size the intrinsic size is kept', (tester) async {
    await tester.runAsync(() async {
      final SymbolImage symbol = await builder.createSvgSymbol(_halfSvg(24), 0, 0);
      expect(symbol.getWidth(), 24);
      expect(symbol.getHeight(), 24);
      symbol.dispose();
    });
  });

  testWidgets('getSvgSize gives the size flutter_svg gives an SVG', (tester) async {
    await tester.runAsync(() async {
      const builder = ImageBuilder();
      const ns = 'xmlns="http://www.w3.org/2000/svg"';
      const svgs = {
        'px lengths': '<svg $ns width="40" height="10"><rect width="40" height="10"/></svg>',
        'px suffix, single quotes': "<svg $ns width='12px' height='30px'><rect width='12' height='30'/></svg>",
        'viewBox only': '<svg $ns viewBox="0 0 290 145"><rect width="290" height="145"/></svg>',
        'viewBox with commas and a negative origin': '<svg $ns viewBox="-5,-5,30,10"><rect width="30" height="10"/></svg>',
        'lengths and a different viewBox': '<svg $ns width="24" height="12" viewBox="0 0 580 290"><rect width="580" height="290"/></svg>',
        'percentages and a viewBox': '<svg $ns width="100%" height="100%" viewBox="0 0 20 10"><rect width="20" height="10"/></svg>',
        'a size that is not exact in float32': '<svg $ns viewBox="0 0 4.1 4"><rect width="4.1" height="4"/></svg>',
        'a > in an attribute': '<svg $ns width="24" height="24" aria-label="A > B" viewBox="0 0 40 10"><rect width="40" height="10"/></svg>',
        'width in another attribute': '<svg $ns aria-label="example width=\'99\'" width="40" height="10"><rect width="40" height="10"/></svg>',
        'a style': '<svg $ns width="40" height="10" style="width:20px"><rect width="20" height="10"/></svg>',
        'a namespaced viewBox': '<svg $ns xmlns:n="urn:n" width="40" height="10" n:viewBox="0 0 20 10"><rect width="20" height="10"/></svg>',
        'declaration and comment before the root': '<?xml version="1.0"?>\n<!-- <svg width="1" height="1"> -->\n<svg $ns width="16" height="8"><rect width="16" height="8"/></svg>',
        'a document type declaration': '<?xml version="1.0" encoding="iso-8859-1"?>\n<!DOCTYPE svg PUBLIC "-//W3C//DTD SVG 1.1//EN" "http://www.w3.org/Graphics/SVG/1.1/DTD/svg11.dtd">\n<svg $ns width="24" height="24" viewBox="0 0 48 12"><rect width="48" height="12"/></svg>',
        'a non-ASCII space before an attribute': '<svg $ns width="40" height="10" \u2003viewBox="0 0 20 5"><rect width="20" height="5"/></svg>',
        'an invisible first root': '<svg $ns display="none" width="40" height="10"/><svg $ns width="20" height="5"><rect width="20" height="5"/></svg>',
        'a processing instruction before the root': '<?example <svg width="1" height="1"> ?><svg $ns width="40" height="10"><rect width="40" height="10"/></svg>',
      };
      for (final entry in svgs.entries) {
        final bytes = Uint8List.fromList(utf8.encode(entry.value));
        final size = await builder.getSvgSize(bytes);
        final PictureInfo info = await vg.loadPicture(SvgBytesLoader(bytes), null);
        expect([size.width, size.height], [info.size.width, info.size.height], reason: entry.key);
        info.picture.dispose();
        final symbol = await builder.createSvgSymbol(bytes, 0, 0);
        expect([size.width.round(), size.height.round()], [symbol.getWidth(), symbol.getHeight()], reason: entry.key);
        symbol.dispose();
      }
      // flutter_svg ignores mm lengths: without a viewBox such an SVG has no
      // size, and a symbol given one side of it keeps the other side as it was.
      final mm = await builder.getSvgSize(Uint8List.fromList(utf8.encode('<svg $ns width="10mm" height="5mm"><rect width="10" height="5"/></svg>')));
      expect(mm.width.isFinite && mm.height.isFinite, isFalse);
    });
  });
}
