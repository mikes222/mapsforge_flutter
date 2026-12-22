import 'dart:io';

import 'package:mapsforge_flutter_core/model.dart';
import 'package:mapsforge_flutter_rendertheme/rendertheme.dart';
import 'package:logging/logging.dart';
import 'package:test/test.dart';

void main() {
  late Rendertheme renderTheme;

  setUpAll(() async {
    _initLogging();
    renderTheme = await RenderThemeBuilder.createFromFile("test/defaultrender.xml");
  });

  test('should load defaultrender.xml and create RenderTheme', () {
    // Verify that the RenderTheme was created successfully
    expect(renderTheme, isNotNull);

    // Verify that rules were loaded
    expect(renderTheme.rulesList, isNotEmpty);

    // Verify some basic properties from the default render theme
    expect(renderTheme.baseStrokeWidth, 1.0);
    expect(renderTheme.baseTextSize, 1.0);

    // Verify that the theme has multiple levels (zoom levels)
    expect(renderTheme.maxLevels, greaterThan(0));
  });

  test('should contain expected rules', () {
    // Find some specific rules that should be present in the default render theme
    final ruleTypes = renderTheme.rulesList.map((r) => r.runtimeType.toString()).toSet();

    // Verify that we have rules for different element types
    expect(ruleTypes, contains('PositiveRule'));
    expect(ruleTypes, contains('NegativeRule'));

    // Verify that we have rules for different zoom levels by checking the zoomlevelRange
    final zoomLevelRanges = renderTheme.rulesList.map((r) => r.zoomlevelRange).toSet();
    expect(zoomLevelRanges.length, greaterThan(1));
  });

  test('should handle invalid file path', () async {
    expect(() => RenderThemeBuilder.createFromFile("nonexistent.xml"), throwsA(isA<FileSystemException>()));
  });

  test('should accept a category on hillshading', () {
    // Java mapsforge reads `cat` on <hillshading>; themes such as Elevate set it.
    final xml = '''<?xml version="1.0" encoding="UTF-8"?>
<rendertheme xmlns="http://mapsforge.org/renderTheme" version="6">
  <rule e="way" k="natural" v="sea"><area fill="#ffffff" /></rule>
  <rule e="way" k="*" v="*">
    <hillshading cat="nocity" zoom-min="9" zoom-max="17" />
  </rule>
  <hillshading cat="nocity" zoom-min="9" zoom-max="17" />
</rendertheme>
''';

    expect(RenderThemeBuilder.createFromString(xml), isNotNull);
  });

  test('should ignore, and log, attributes it does not know', () {
    // Themes written for other apps carry attributes this renderer does
    // not read; one of them must not make the whole theme unreadable.
    final xml = '''<?xml version="1.0" encoding="UTF-8"?>
<rendertheme xmlns="http://mapsforge.org/renderTheme" version="6" future-root="1">
  <rule e="way" k="natural" v="sea"><area fill="#ffffff" future-area="x" /></rule>
  <rule e="node" k="place" v="*"><caption k="name" font-size="12" future-caption="y" /></rule>
  <rule e="way" k="highway" v="*"><line stroke="#000000" stroke-width="1" future-line="z" /></rule>
  <hillshading future-hillshading="1" />
</rendertheme>
''';
    final warnings = _captureWarnings();

    final theme = RenderThemeBuilder.createFromString(xml);
    for (final element in ['<rendertheme>', '<area>', '<caption>', '<line>', '<hillshading>']) {
      expect(warnings.where((m) => m.contains(element)), hasLength(1), reason: element);
    }
    // the instruction with the unknown attribute is kept
    expect(theme.prepareZoomlevel(14).matchOpenWay(_tile, _way('highway', 'path')), hasLength(1));
  });

  test('should keep the instructions of a nested rule with an attribute it does not know', () {
    // A nested rule that fails to parse is dropped with only a log entry,
    // so the line below would silently disappear from the map.
    final xml = '''<?xml version="1.0" encoding="UTF-8"?>
<rendertheme xmlns="http://mapsforge.org/renderTheme" version="6">
  <rule e="way" k="highway" v="*">
    <rule e="way" k="highway" v="path"><line stroke="#000000" stroke-width="1" future-line="z" /></rule>
  </rule>
</rendertheme>
''';
    final warnings = _captureWarnings();

    final theme = RenderThemeBuilder.createFromString(xml);
    expect(theme.prepareZoomlevel(14).matchOpenWay(_tile, _way('highway', 'path')), hasLength(1));
    expect(warnings.where((m) => m.contains('future-line')), hasLength(1));
  });

  test('should still refuse a malformed value of a known attribute', () {
    final xml = '''<?xml version="1.0" encoding="UTF-8"?>
<rendertheme xmlns="http://mapsforge.org/renderTheme" version="6">
  <rule e="way" k="highway" v="*"><line stroke="#000000" stroke-width="-1" /></rule>
</rendertheme>
''';
    expect(() => RenderThemeBuilder.createFromString(xml), throwsException);
  });

  test('should still refuse an unknown attribute on a rule', () {
    // A rule attribute decides what matches; ignoring one would draw
    // features the theme meant to leave out.
    final xml = '''<?xml version="1.0" encoding="UTF-8"?>
<rendertheme xmlns="http://mapsforge.org/renderTheme" version="6">
  <rule e="way" k="highway" v="*" future-filter="1"><line stroke="#000000" /></rule>
</rendertheme>
''';
    expect(() => RenderThemeBuilder.createFromString(xml), throwsException);
  });

  test('should parse stylemenu', () {
    final xml = '''<?xml version="1.0" encoding="UTF-8"?>
<rendertheme xmlns="http://mapsforge.org/renderTheme" version="6">
  <stylemenu id="menu" defaultvalue="main" defaultlang="en">
    <layer id="overlay1" enabled="true">
      <name lang="en" value="Overlay" />
      <cat id="c1" />
      <cat id="c2" />
    </layer>
    <layer id="main" parent="base" visible="true">
      <name lang="en" value="Main" />
      <overlay id="overlay1" />
    </layer>
  </stylemenu>
  <rule e="way" k="natural" v="sea"><area fill="#ffffff" /></rule>
</rendertheme>
''';

    final theme = RenderThemeBuilder.createFromString(xml);
    expect(theme.styleMenu, isNotNull);
    expect(theme.styleMenu!.id, 'menu');
    expect(theme.styleMenu!.defaultValue, 'main');
    expect(theme.styleMenu!.defaultLang, 'en');

    final overlay = theme.styleMenu!.layerById('overlay1');
    expect(overlay, isNotNull);
    expect(overlay!.enabled, isTrue);
    expect(overlay.categories, containsAll(['c1', 'c2']));
    expect(overlay.nameForLang('en'), 'Overlay');

    final main = theme.styleMenu!.layerById('main');
    expect(main, isNotNull);
    expect(main!.visible, isTrue);
    expect(main.parent, 'base');
    expect(main.overlays, ['overlay1']);
  });

  test('stylemenu overlays are off unless enabled="true"', () {
    final xml = '''<?xml version="1.0" encoding="UTF-8"?>
<rendertheme xmlns="http://mapsforge.org/renderTheme" version="6">
  <stylemenu id="menu" defaultvalue="main" defaultlang="en">
    <layer id="base" visible="false">
      <name lang="en" value="Base" />
      <cat id="base_cat" />
    </layer>
    <layer id="on" enabled="true">
      <name lang="en" value="On" />
      <cat id="on_cat" />
    </layer>
    <layer id="off" enabled="false">
      <name lang="en" value="Off" />
      <cat id="off_cat" />
    </layer>
    <layer id="unset">
      <name lang="en" value="Unset" />
      <cat id="unset_cat" />
    </layer>
    <layer id="main" parent="base" visible="true">
      <name lang="en" value="Main" />
      <cat id="main_cat" />
      <overlay id="on" />
      <overlay id="off" />
      <overlay id="unset" />
    </layer>
  </stylemenu>
  <rule e="way" k="natural" v="sea" cat="main_cat"><area fill="#ffffff" /></rule>
  <rule e="way" k="natural" v="land" cat="base_cat"><area fill="#ffffff" /></rule>
  <rule e="way" k="natural" v="wood" cat="on_cat"><area fill="#ffffff" /></rule>
  <rule e="way" k="natural" v="scrub" cat="off_cat"><area fill="#ffffff" /></rule>
  <rule e="way" k="natural" v="heath" cat="unset_cat"><area fill="#ffffff" /></rule>
  <rule e="way" k="natural" v="water"><area fill="#ffffff" /></rule>
</rendertheme>
''';

    final theme = RenderThemeBuilder.createFromString(xml);
    // The default style: its own categories, the parent's, and only the
    // overlays the theme switches on (mapsforge Rendertheme.md, stylemenus).
    expect(theme.styleMenu!.categoriesForLayerId('main'), {'main_cat', 'base_cat', 'on_cat'});
    expect(_drawn(theme), {'sea', 'land', 'wood', 'water'});

    // An app can still show an overlay its user switches on.
    theme.setCategories({...theme.styleMenu!.categoriesForLayerId('main'), ...theme.styleMenu!.categoriesForLayerId('off')});
    expect(_drawn(theme), {'sea', 'land', 'wood', 'scrub', 'water'});
  });

  test('a style whose only overlay is off draws only the rules without a category', () {
    final xml = '''<?xml version="1.0" encoding="UTF-8"?>
<rendertheme xmlns="http://mapsforge.org/renderTheme" version="6">
  <stylemenu id="menu" defaultvalue="main" defaultlang="en">
    <layer id="off" enabled="false">
      <name lang="en" value="Off" />
      <cat id="off_cat" />
    </layer>
    <layer id="other">
      <name lang="en" value="Other" />
      <cat id="other_cat" />
    </layer>
    <layer id="main" visible="true">
      <name lang="en" value="Main" />
      <overlay id="off" />
    </layer>
  </stylemenu>
  <rule e="way" k="natural" v="scrub" cat="off_cat"><area fill="#ffffff" /></rule>
  <rule e="way" k="natural" v="heath" cat="other_cat"><area fill="#ffffff" /></rule>
  <rule e="way" k="natural" v="water"><area fill="#ffffff" /></rule>
</rendertheme>
''';

    final theme = RenderThemeBuilder.createFromString(xml);
    expect(theme.styleMenu!.categoriesForLayerId('main'), isEmpty);
    expect(_drawn(theme), {'water'});

    // null still switches the category filter off
    theme.setCategories(null);
    expect(_drawn(theme), {'scrub', 'heath', 'water'});

    // a defaultvalue naming no layer selects nothing, so nothing is filtered
    final missing = RenderThemeBuilder.createFromString(xml.replaceFirst('defaultvalue="main"', 'defaultvalue="missing"'));
    expect(_drawn(missing), {'scrub', 'heath', 'water'});

    // ... even when another layer is enabled
    final missingWithEnabled = RenderThemeBuilder.createFromString(
      xml.replaceFirst('defaultvalue="main"', 'defaultvalue="missing"').replaceFirst('<layer id="other">', '<layer id="other" enabled="true">'),
    );
    expect(_drawn(missingWithEnabled), {'scrub', 'heath', 'water'});
  });
}

/// Which natural=* areas the theme draws at zoom 12 with its current categories.
Set<String> _drawn(Rendertheme theme) {
  final zoomlevel = theme.prepareZoomlevel(12);
  final tile = Tile(0, 0, 12, 0);
  return {
    for (final value in ['sea', 'land', 'wood', 'scrub', 'heath', 'water'])
      if (zoomlevel
          .matchClosedWay(
            tile,
            Way(
              0,
              [Tag('natural', value)],
              [
                [const LatLong(0, 0), const LatLong(0, 0.01), const LatLong(0.01, 0.01), const LatLong(0, 0)],
              ],
              null,
            ),
          )
          .isNotEmpty)
        value,
  };
}

void _initLogging() {
  Logger.root.level = Level.INFO;
  Logger.root.onRecord.listen((record) {
    print('${record.level.name}: ${record.time}: ${record.message}');
  });
}

final Tile _tile = Tile(0, 0, 14, 0);

Way _way(String key, String value) => Way(
  0,
  [Tag(key, value)],
  [
    [const LatLong(0.001, 0.001), const LatLong(0.002, 0.002)],
  ],
  null,
);

/// Collects the messages of warnings logged until the end of the test.
List<String> _captureWarnings() {
  final previousLevel = Logger.root.level;
  Logger.root.level = Level.ALL;
  final warnings = <String>[];
  final sub = Logger.root.onRecord.where((r) => r.level == Level.WARNING).listen((r) => warnings.add(r.message));
  addTearDown(() async {
    await sub.cancel();
    Logger.root.level = previousLevel;
  });
  return warnings;
}
