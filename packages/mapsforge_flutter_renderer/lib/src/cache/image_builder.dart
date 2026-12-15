import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_svg/flutter_svg.dart';
import 'package:mapsforge_flutter_core/model.dart';
import 'package:mapsforge_flutter_renderer/src/ui/symbol_image.dart';

/// A utility class for creating `SymbolImage` objects from raw byte data.
///
/// This class handles the decoding and resizing of PNG and SVG images.
class ImageBuilder {
  const ImageBuilder();

  /// Creates a `SymbolImage` from PNG data.
  ///
  /// If [width] and [height] are specified, the image is resized to the given
  /// dimensions.
  ///
  /// When using this in tests, ensure it runs in a real async zone, for example
  /// by wrapping it with `tester.runAsync()`.
  Future<SymbolImage> createPngSymbol(Uint8List bytes, int width, int height) async {
    if (width != 0 && height != 0) {
      var codec = await ui.instantiateImageCodec(bytes, targetHeight: height, targetWidth: width);
      // add additional checking for number of frames etc here
      var frame = await codec.getNextFrame();
      ui.Image img = frame.image;

      SymbolImage result = SymbolImage(img);
      return result;
    } else {
      var codec = await ui.instantiateImageCodec(bytes);
      // add additional checking for number of frames etc here
      var frame = await codec.getNextFrame();
      ui.Image img = frame.image;

      SymbolImage result = SymbolImage(img);
      return result;
    }
  }

  /// Returns the intrinsic size of PNG data without decoding its pixels.
  Future<MapSize> getPngSize(Uint8List bytes) async {
    ui.ImmutableBuffer buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    try {
      ui.ImageDescriptor descriptor = await ui.ImageDescriptor.encoded(buffer);
      try {
        return MapSize(width: descriptor.width.toDouble(), height: descriptor.height.toDouble());
      } finally {
        descriptor.dispose();
      }
    } finally {
      buffer.dispose();
    }
  }

  /// Returns the intrinsic size of SVG data: the size [createSvgSymbol] draws
  /// it at when no target size is given.
  ///
  /// Read from the root element, as flutter_svg sizes it: its `viewBox`, or
  /// without one its `width` and `height` if they are plain pixel lengths;
  /// otherwise the SVG is parsed. Reading the root element is much cheaper,
  /// which matters because a theme such as Elevate has hundreds of SVG
  /// symbols to measure before its first tile.
  Future<MapSize> getSvgSize(Uint8List bytes) async {
    MapSize? size = _svgRootSize(bytes);
    if (size != null) return size;
    PictureInfo pictureInfo = await vg.loadPicture(SvgBytesLoader(bytes), null);
    try {
      return MapSize(width: pictureInfo.size.width, height: pictureInfo.size.height);
    } finally {
      pictureInfo.picture.dispose();
    }
  }

  static final RegExp _attributeToken = RegExp(r'''\s+([A-Za-z_:][-A-Za-z0-9_.:]*)\s*=\s*(?:"([^"]*)"|'([^']*)')''');
  // a document type declaration without an internal subset, which could
  // declare entities
  static final RegExp _doctype = RegExp(r'''<!DOCTYPE\s(?:[^>\["']|"[^"]*"|'[^']*')*>''');
  static final RegExp _number = RegExp(r'^[0-9]*\.?[0-9]+(?:[eE][-+]?[0-9]+)?$');
  static final RegExp _signedNumber = RegExp(r'^-?[0-9]*\.?[0-9]+(?:[eE][-+]?[0-9]+)?$');

  static bool _isSpace(int c) => c == 0x20 || c == 0x09 || c == 0x0A || c == 0x0D;

  /// The size given by the root element, or null if it is not given plainly.
  ///
  /// Only the simple cases are read: the root element must come first, after
  /// at most a BOM, an XML declaration, a document type declaration without
  /// an internal subset, comments and white space. Its
  /// `viewBox` must be four plain numbers, or without a viewBox its `width`
  /// and `height` plain numbers with an optional `px`. A `style`, `display`
  /// or `visibility` attribute, a namespaced width, height or viewBox, or
  /// anything but ASCII in the start tag outside attribute values leave it to
  /// the parser.
  static MapSize? _svgRootSize(Uint8List bytes) {
    // only ASCII matters here, so bytes are read as Latin-1
    String text = String.fromCharCodes(bytes.length > 4096 ? bytes.sublist(0, 4096) : bytes);
    int i = text.startsWith('\u00EF\u00BB\u00BF') ? 3 : 0;
    // the XML declaration, only at the very start
    if (text.startsWith('<?xml', i) && i + 5 < text.length && _isSpace(text.codeUnitAt(i + 5))) {
      int end = text.indexOf('?>', i);
      if (end < 0) return null;
      i = end + 2;
    }
    bool doctype = false;
    while (true) {
      while (i < text.length && _isSpace(text.codeUnitAt(i))) {
        i++;
      }
      if (text.startsWith('<!--', i)) {
        int end = text.indexOf('-->', i + 4);
        if (end < 0) return null;
        i = end + 3;
      } else if (!doctype && text.startsWith('<!DOCTYPE', i)) {
        Match? match = _doctype.matchAsPrefix(text, i);
        if (match == null) return null;
        i = match.end;
        doctype = true;
      } else {
        break;
      }
    }
    if (!text.startsWith('<svg', i) || i + 4 >= text.length) return null;
    i += 4;
    int next = text.codeUnitAt(i);
    if (!_isSpace(next) && next != 0x3E && next != 0x2F) return null;
    Map<String, String> attributes = {};
    while (true) {
      Match? match = _attributeToken.matchAsPrefix(text, i);
      if (match == null) break;
      String name = match.group(1)!;
      int colon = name.indexOf(':');
      String local = colon < 0 ? name : name.substring(colon + 1);
      // flutter_svg skips an invisible root
      if (local == 'style' || local == 'display' || local == 'visibility') return null;
      if (colon >= 0 && (local == 'width' || local == 'height' || local == 'viewBox')) return null;
      if (attributes.containsKey(name)) return null;
      attributes[name] = (match.group(2) ?? match.group(3))!.trim();
      i = match.end;
    }
    while (i < text.length && _isSpace(text.codeUnitAt(i))) {
      i++;
    }
    if (!text.startsWith('>', i) && !text.startsWith('/>', i)) return null;

    // like flutter_svg: the viewBox if there is one, else width and height
    double width, height;
    String viewBox = attributes['viewBox'] ?? '';
    if (viewBox.isNotEmpty) {
      List<String> parts = viewBox.split(RegExp(r'[ ,]+'));
      if (parts.length != 4 || !parts.every(_signedNumber.hasMatch)) return null;
      width = double.parse(parts[2]);
      height = double.parse(parts[3]);
    } else {
      double? w = _px(attributes['width']), h = _px(attributes['height']);
      if (w == null || h == null) return null;
      width = w;
      height = h;
    }
    if (!width.isFinite || !height.isFinite || width <= 0 || height <= 0) return null;
    // flutter_svg passes the size on as float32
    Float32List size = Float32List.fromList([width, height]);
    return MapSize(width: size[0], height: size[1]);
  }

  static double? _px(String? value) {
    if (value == null) return null;
    if (value.endsWith('px')) value = value.substring(0, value.length - 2);
    return _number.hasMatch(value) ? double.parse(value) : null;
  }

  /// Creates a `SymbolImage` from SVG data.
  ///
  /// When [width] and [height] are specified, the SVG is rasterised once,
  /// directly at that size. Drawing it at its intrinsic size first and
  /// resizing the bitmap afterwards blurs every SVG whose intrinsic size is
  /// smaller than the target — e.g. a `viewBox="0 0 10 10"` symbol shown
  /// 16 px wide on a 2.75× screen is upscaled more than fourfold. Without a
  /// size, the SVG is drawn at its intrinsic size.
  ///
  /// When using this in tests, ensure it runs in a real async zone, for example
  /// by wrapping it with `tester.runAsync()`.
  Future<SymbolImage> createSvgSymbol(Uint8List bytes, int width, int height) async {
    PictureInfo pictureInfo = await vg.loadPicture(SvgBytesLoader(bytes), null);
    try {
      final ui.Size size = pictureInfo.size;
      if (width == 0 || height == 0) {
        return SymbolImage(await pictureInfo.picture.toImage(size.width.round(), size.height.round()));
      }
      final ui.PictureRecorder recorder = ui.PictureRecorder();
      final ui.Canvas canvas = ui.Canvas(recorder);
      if (!size.isEmpty) canvas.scale(width / size.width, height / size.height);
      canvas.drawPicture(pictureInfo.picture);
      final ui.Picture scaled = recorder.endRecording();
      try {
        return SymbolImage(await scaled.toImage(width, height));
      } finally {
        scaled.dispose();
      }
    } finally {
      pictureInfo.picture.dispose();
    }
  }
}
