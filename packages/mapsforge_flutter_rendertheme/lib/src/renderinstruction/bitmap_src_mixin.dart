import 'dart:math';

import 'package:mapsforge_flutter_core/utils.dart';

mixin BitmapSrcMixin {
  /// Default size is 20x20px (400px) at baseline mdpi (160dpi).
  static final int DEFAULT_SIZE = 20;

  String? bitmapSrc;

  int _bitmapWidth = DEFAULT_SIZE;

  int _bitmapHeight = DEFAULT_SIZE;

  /// Whether the width and the height were set (from `symbol-width` and
  /// `symbol-height` in the theme, or by code) rather than left at
  /// [DEFAULT_SIZE].
  bool _bitmapWidthSet = false;

  bool _bitmapHeightSet = false;

  int _bitmapPercent = 100;

  /// stroke will be drawn thicker at or above this zoomlevel
  int _bitmapMinZoomLevel = MapsforgeSettingsMgr().strokeMinZoomlevel;

  int _color = 0xff000000;

  void bitmapSrcMixinClone(BitmapSrcMixin base) {
    bitmapSrc = base.bitmapSrc;
    _bitmapWidth = base._bitmapWidth;
    _bitmapHeight = base._bitmapHeight;
    _bitmapWidthSet = base._bitmapWidthSet;
    _bitmapHeightSet = base._bitmapHeightSet;
    _bitmapPercent = base._bitmapPercent;
    _bitmapMinZoomLevel = base._bitmapMinZoomLevel;
    _color = base._color;
  }

  void bitmapSrcMixinScale(BitmapSrcMixin base, int zoomlevel) {
    bitmapSrcMixinClone(base);
    if (zoomlevel >= _bitmapMinZoomLevel) {
      double scaleFactor = MapsforgeSettingsMgr().calculateScaleFactor(zoomlevel, _bitmapMinZoomLevel);
      _bitmapWidth = (_bitmapWidth * scaleFactor).round();
      _bitmapHeight = (_bitmapHeight * scaleFactor).round();
    }
  }

  int getBitmapHeight() {
    if (_bitmapPercent > 0 && _bitmapPercent != 100) {
      int height = (_bitmapHeight * _bitmapPercent / 100.0).round();
      // a side derived from the image's proportions stays visible (0 would draw the image at its intrinsic size)
      return _bitmapWidthSet && !_bitmapHeightSet ? max(1, height) : height;
    }
    return _bitmapHeight;
  }

  int getBitmapWidth() {
    if (_bitmapPercent > 0 && _bitmapPercent != 100) {
      int width = (_bitmapWidth * _bitmapPercent / 100.0).round();
      return _bitmapHeightSet && !_bitmapWidthSet ? max(1, width) : width;
    }
    return _bitmapWidth;
  }

  void setBitmapSrc(String bitmapSrc) {
    this.bitmapSrc = bitmapSrc;
  }

  void setBitmapPercent(int bitmapPercent) {
    _bitmapPercent = bitmapPercent * MapsforgeSettingsMgr().getFontScaleFactor().round();
  }

  void setBitmapWidth(int bitmapWidth) {
    _bitmapWidth = bitmapWidth;
    _bitmapWidthSet = true;
  }

  void setBitmapHeight(int bitmapHeight) {
    _bitmapHeight = bitmapHeight;
    _bitmapHeightSet = true;
  }

  /// True if a bitmap is set and only one of its width and height is: the
  /// other side is [DEFAULT_SIZE] until [applyIntrinsicBitmapSize] derives it
  /// from the bitmap's own proportions.
  bool get bitmapSizeOneSided => bitmapSrc != null && _bitmapWidthSet != _bitmapHeightSet;

  /// Derives the side the theme did not give from the side it gave and the
  /// bitmap's intrinsic [width] and [height], so that the bitmap keeps its
  /// proportions, as mapsforge does: `symbol-height="16"` on a 32×16 image
  /// draws it 32×16 rather than 20×16.
  ///
  /// Does nothing unless [bitmapSizeOneSided], or if the intrinsic size is not
  /// a positive finite size. The result is at least 1 px.
  void applyIntrinsicBitmapSize(double width, double height) {
    if (!bitmapSizeOneSided) return;
    if (!width.isFinite || !height.isFinite || width <= 0 || height <= 0) return;
    if (_bitmapHeightSet) {
      _bitmapWidth = max(1, (_bitmapHeight * width / height).round());
    } else {
      _bitmapHeight = max(1, (_bitmapWidth * height / width).round());
    }
  }

  void setBitmapColorFromNumber(int color) {
    _color = color;
  }

  void setBitmapMinZoomLevel(int bitmapMinZoomLevel) {
    _bitmapMinZoomLevel = bitmapMinZoomLevel;
  }

  int getBitmapColor() => _color;

  String bitmapSrcMixinToString() {
    return 'BitmapSrcMixin{bitmapSrc: $bitmapSrc, _bitmapWidth: $_bitmapWidth, _bitmapHeight: $_bitmapHeight, _bitmapPercent: $_bitmapPercent, _bitmapMinZoomLevel: $_bitmapMinZoomLevel, color: 0x${_color.toRadixString(16)}}';
  }
}
