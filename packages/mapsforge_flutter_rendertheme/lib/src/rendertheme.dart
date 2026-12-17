import 'package:ecache/ecache.dart';
import 'package:mapsforge_flutter_core/model.dart';
import 'package:mapsforge_flutter_core/utils.dart';
import 'package:mapsforge_flutter_rendertheme/model.dart';
import 'package:mapsforge_flutter_rendertheme/src/renderinstruction/base_src_mixin.dart';
import 'package:mapsforge_flutter_rendertheme/src/renderinstruction/bitmap_src_mixin.dart';
import 'package:mapsforge_flutter_rendertheme/src/rendertheme_zoomlevel.dart';
import 'package:mapsforge_flutter_rendertheme/src/rule/rule.dart';

/// Main rendering theme engine that defines how map features are styled and drawn.
///
/// A RenderTheme processes styling rules to determine how ways, nodes, and other
/// map features should be rendered at different zoom levels. It manages rule
/// hierarchies, background colors, drawing levels, and zoom-dependent styling.
///
/// Key responsibilities:
/// - Rule processing and matching for map features
/// - Zoom level dependent styling management
/// - Drawing layer organization and ordering
/// - Background color and styling configuration
/// - Performance optimization through caching
class Rendertheme {
  /// Size of the matching cache for performance optimization.
  static final int MATCHING_CACHE_SIZE = 1024;

  /// Base stroke width multiplier for all line rendering.
  /// Applied as a scaling factor to all stroke widths in the theme.
  double baseStrokeWidth = 1;

  /// Base text size multiplier for all text rendering.
  /// Applied as a scaling factor to all font sizes in the theme.
  double baseTextSize = 1;

  /// Whether the theme defines a background color for areas outside the map.
  final bool? hasBackgroundOutside;

  /// Maximum number of drawing levels used by this theme.
  /// Higher levels are drawn on top of lower levels.
  final int maxLevels;

  /// Background color for the map area (ARGB format).
  final int? mapBackground;

  /// Background color for areas outside the map bounds (ARGB format).
  final int? mapBackgroundOutside;

  /// Hierarchical list of styling rules for map feature rendering.
  ///
  /// Rules are organized in a tree structure where each rule can contain
  /// sub-rules. See defaultrender.xml for example structure.
  final List<Rule> rulesList;

  final StyleMenu? styleMenu;

  Set<String>? _categories;

  /// Zoom level specific rule collections for performance optimization.
  ///
  /// Pre-computed rule sets for each zoom level to avoid repeated
  /// rule evaluation during rendering.
  final Map<int, RenderthemeZoomlevel> _renderthemeZoomlevels = {};

  /// Set by the first call of [resolveBitmapSizes].
  Future<void>? _bitmapSizesResolved;

  /// Hash string used for theme identification and caching.
  late final String forHash;

  /// LRU cache for node (POI) rendering instruction matches.
  late final Cache<ITagCollection, ZoomlevelRange> nodeMatchingCache;

  /// LRU cache for open way (linear) rendering instruction matches.
  late final Cache<ITagCollection, ZoomlevelRange> openWayMatchingCache;

  /// LRU cache for closed way (area) rendering instruction matches.
  late final Cache<ITagCollection, ZoomlevelRange> closedWayMatchingCache;

  Rendertheme({required this.maxLevels, this.mapBackground, this.mapBackgroundOutside, required this.rulesList, this.hasBackgroundOutside, this.styleMenu}) {
    nodeMatchingCache = LfuCache(capacity: 5000, name: "Node-MatchingCache");
    openWayMatchingCache = LfuCache(capacity: 10000, name: "OpenWay-MatchingCache");
    closedWayMatchingCache = LfuCache(capacity: 5000, name: "ClosedWay-MatchingCache");
  }

  /// Returns the number of distinct drawing levels required by this theme.
  ///
  /// Drawing levels determine the rendering order, with higher levels
  /// drawn on top of lower levels.
  int getLevels() {
    return maxLevels;
  }

  /// Returns the background color for the map area.
  ///
  /// Returns null if no background color is defined.
  /// Color is in ARGB format.
  int? getMapBackground() {
    return mapBackground;
  }

  /// Returns the background color for areas outside the map bounds.
  ///
  /// Returns null if no outside background color is defined.
  /// Color is in ARGB format.
  int? getMapBackgroundOutside() {
    return mapBackgroundOutside;
  }

  /// Returns true if a background color is defined for areas outside the map.
  bool? hasMapBackgroundOutside() {
    return hasBackgroundOutside;
  }

  /// Sets the categories used for rendering. Rules can have a category parameter. When a list of categories is set with this method
  /// rules which do not match the categories will not be rendered. An empty set renders only the rules without a category, as in
  /// mapsforge (e.g. a style whose overlays are all off); null renders every rule.
  /// See also https://github.com/mapsforge/mapsforge/blob/master/docs/Rendertheme.md#stylemenus
  void setCategories(Set<String>? categories) {
    _categories = categories;
    for (var element in _renderthemeZoomlevels.values) {
      element.dispose();
    }
    _renderthemeZoomlevels.clear();
  }

  /// Prepares and caches zoom level specific rendering rules.
  ///
  /// Creates an optimized rule set for the specified zoom level by filtering
  /// and processing the theme's rules. Results are cached for performance.
  ///
  /// [zoomlevel] The zoom level to prepare rules for
  /// Returns the prepared zoom level rule set
  RenderthemeZoomlevel prepareZoomlevel(int zoomlevel) {
    if (_renderthemeZoomlevels.containsKey(zoomlevel)) return _renderthemeZoomlevels[zoomlevel]!;
    var session = PerformanceProfiler().startSession(category: "Rendertheme.prepareZoomlevel");
    int maxLevels = -1;
    List<Rule> rules = [];
    for (Rule rule in rulesList) {
      Rule? r = rule.forZoomlevel(zoomlevel, _categories, () {
        return ++maxLevels;
      });
      if (r != null) {
        rules.add(r);
        r.parent = null;
      }
    }
    RenderthemeZoomlevel renderthemeLevel = RenderthemeZoomlevel(rulesList: rules, maxLevels: maxLevels, zoomlevel: zoomlevel);
    for (Rule rule in rules) {
      rule.secondPass();
    }
    _renderthemeZoomlevels[zoomlevel] = renderthemeLevel;
    session.complete();
    return renderthemeLevel;
  }

  void dispose() {
    rulesList.clear();
    for (var element in _renderthemeZoomlevels.values) {
      element.dispose();
    }
    _renderthemeZoomlevels.clear();
    nodeMatchingCache.dispose();
    openWayMatchingCache.dispose();
    closedWayMatchingCache.dispose();
  }

  /// Completes theme initialization by finalizing all rules.
  ///
  /// Called after theme loading to perform final processing and optimization
  /// of all rules in the theme hierarchy.
  void complete() {
    //    this.rulesList.trimToSize();
    //    this.hillShadings.trimToSize();
    for (var element in rulesList) {
      element.onComplete();
    }
  }

  /// Gives every bitmap for which the theme sets only `symbol-width` or only
  /// `symbol-height` its other side from the bitmap's own proportions, as
  /// mapsforge does. Without this the other side stays
  /// [BitmapSrcMixin.DEFAULT_SIZE] (20 px) and the bitmap is stretched: an
  /// image with `symbol-height="8"` is drawn 20×8 whatever its shape.
  ///
  /// [intrinsicSize] returns the size of the image at a `src`, or null if it
  /// cannot be read; such a bitmap keeps [BitmapSrcMixin.DEFAULT_SIZE] for
  /// the missing side, as before. Only the proportions of the returned size
  /// are used.
  ///
  /// Runs once per theme; later calls return the first call's future. It has
  /// to complete before zoom levels are prepared, since they copy the sizes;
  /// `DatastoreRenderer` awaits it before its first job.
  Future<void> resolveBitmapSizes(Future<MapSize?> Function(String src) intrinsicSize) {
    return _bitmapSizesResolved ??= _resolveBitmapSizes(intrinsicSize);
  }

  Future<void> _resolveBitmapSizes(Future<MapSize?> Function(String src) intrinsicSize) async {
    _OneSidedBitmapCollector collector = _OneSidedBitmapCollector();
    traverseRules(collector);
    if (collector.bitmaps.isEmpty) return;
    Map<String, MapSize?> sizes = {};
    for (BitmapSrcMixin bitmap in collector.bitmaps) {
      String src = bitmap.bitmapSrc!;
      if (!sizes.containsKey(src)) {
        try {
          sizes[src] = await intrinsicSize(src);
        } catch (_) {
          sizes[src] = null;
        }
      }
      MapSize? size = sizes[src];
      if (size == null) continue;
      bitmap.applyIntrinsicBitmapSize(size.width, size.height);
      if (bitmap is BaseSrcMixin) (bitmap as BaseSrcMixin).boundary = null;
    }
  }

  /// Traverses all rules in the theme using the visitor pattern.
  ///
  /// Applies the given visitor to all rules in the theme hierarchy,
  /// enabling operations like analysis, modification, or extraction.
  ///
  /// [visitor] The visitor to apply to each rule
  void traverseRules(RuleVisitor visitor) {
    for (var rule in rulesList) {
      rule.apply(visitor);
    }
  }

  /// Returns the widest possible zoomrange which may accept the given argument.
  /// Returns null if the argument is never accepted.
  ZoomlevelRange? getZoomlevelRangeNode(ITagCollection tags) {
    ZoomlevelRange? result = nodeMatchingCache[tags];
    if (result != null) {
      if (result == const ZoomlevelRange.none()) return null;
      return result;
    }

    //    ZoomlevelRange? result;
    for (var rule in rulesList) {
      ZoomlevelRange? range = rule.getZoomlevelRangeNode(tags);
      if (range != null) {
        result = result?.widenTo(range) ?? range;
      }
    }
    nodeMatchingCache[tags] = result ?? const ZoomlevelRange.none();
    return result;
  }

  /// Returns the widest possible zoomrange which may accept the given argument.
  /// Returns null if if the argument will never accepted.
  ZoomlevelRange? getZoomlevelRangeWay(Waypath waypath, ITagCollection tags) {
    bool isClosedWay = waypath.isClosedWay();
    ZoomlevelRange? result = isClosedWay ? closedWayMatchingCache[tags] : openWayMatchingCache[tags];
    if (result != null) {
      if (result == const ZoomlevelRange.none()) return null;
      return result;
    }
    //    ZoomlevelRange? result;
    for (var rule in rulesList) {
      ZoomlevelRange? range = isClosedWay ? rule.getZoomlevelRangeClosedWay(tags) : rule.getZoomlevelRangeOpenWay(tags);
      if (range != null) {
        result = result?.widenTo(range) ?? range;
      }
    }
    if (isClosedWay) {
      closedWayMatchingCache[tags] = result ?? const ZoomlevelRange.none();
    } else {
      openWayMatchingCache[tags] = result ?? const ZoomlevelRange.none();
    }
    return result;
  }
}

/// Collects the render instructions of all rules whose bitmap has only one
/// side set (see [BitmapSrcMixin.bitmapSizeOneSided]).
class _OneSidedBitmapCollector extends RuleVisitor {
  final Set<BitmapSrcMixin> bitmaps = {};

  @override
  void apply(Rule r) {
    for (Object instruction in [...r.renderinstructionNodes, ...r.renderinstructionOpenWays, ...r.renderinstructionClosedWays]) {
      if (instruction is BitmapSrcMixin && instruction.bitmapSizeOneSided) bitmaps.add(instruction);
    }
    super.apply(r);
  }
}
