# complete_example

# Mapsforge Flutter Complete Example

A comprehensive Flutter application showcasing the mapsforge_flutter library with all performance optimizations and a complete configuration system.

## Screenshots

![Austria offline](https://raw.githubusercontent.com/mikes222/mapsforge_flutter/master/doc/Screenshot_2021-11-30-13-30-30-638.jpeg)
![Austria Satellite](https://raw.githubusercontent.com/mikes222/mapsforge_flutter/master/doc/Screenshot_2021-11-30-13-30-50-948.jpeg)
![Indoor navigation](https://raw.githubusercontent.com/mikes222/mapsforge_flutter/master/doc/Screenshot_2021-11-30-13-31-25-355.jpeg)
![Contour](https://raw.githubusercontent.com/mikes222/mapsforge_flutter/master/doc/Screenshot_2021-11-30-13-34-11-891.jpeg)
![City](https://raw.githubusercontent.com/mikes222/mapsforge_flutter/master/doc/Screenshot_2021-11-30-13-36-05-612.jpeg)
![Hillshading](https://raw.githubusercontent.com/mikes222/mapsforge_flutter/master/doc/Screenshot_20260201_104534.png)

See [mapsforge_flutter](https://pub.dev/packages/mapsforge_flutter) for more details.

----

## Quick Start

### 1. Clone and Setup

```bash
# Navigate to the simple_example directory
cd apps/simple_example

# Get dependencies
flutter pub get
```

### 2. Run the Application

```bash
cd apps/complete_example
flutter pub get
# Always Flutter — not `dart run` (that fails with dart:ui unavailable)
flutter run -d chrome
```

Platform folders and `.metadata` are tracked. In Android Studio / VS Code, use a **Flutter** run configuration, not a Dart-only one on `main.dart`.

### Web offline maps

For large remote `.map` files (e.g. Austria), the download screen offers:

- **Download to OPFS, then open** — Range chunks written into OPFS (`ReadbufferOpfs`)
- **Open via HTTP Range (no download)** — on-demand Range GETs (`ReadbufferHttp`)

Both need CORS + `Accept-Ranges` on the map host — see `doc/web-opfs-readbuffer.md`.


## Features

### 🎯 **Renderer Selection**
- **Offline Renderer**: Uses local map files with customizable render themes
- **Online Renderers**: OpenStreetMap, Mapbox, Google Maps support
- **Conditional UI**: Render theme selection only available for offline rendering

### 🗺️ **Location Management**
- **Predefined Locations**: Monaco, Berlin, Paris, London, Tokyo, New York
- **Map File Association**: Each location corresponds to a specific .map file
- **Geographic Details**: Center coordinates, default zoom levels, country information

### 🎨 **Render Themes** (Offline Only)
- **Default Theme**: Standard mapsforge rendering
- **Elevation Hillshade**: Terrain visualization with elevation data
- **Osmarender**: OpenStreetMap-style rendering
- **OpenAndroMaps**: Specialized theme for outdoor activities

### ⚡ **Performance Optimizations**
- **Spatial Indexing**: O(log n) collision detection for tiles
- **Douglas-Peucker Algorithm**: Optimized line simplification
- **Isolate Processing**: CPU-intensive calculations in separate isolates
- **Enhanced Task Queue**: Priority-based task scheduling
- **Adaptive Memory Management**: Dynamic cache sizing based on memory pressure
- **Real-time Monitoring**: Performance profiling and metrics

## Development

### Adding New Locations
```dart
// In MapLocations.availableLocations
MapLocation(
  name: 'Your City',
  description: 'Description of the area',
  mapFileName: 'yourcity.map',
  centerLatitude: 40.7128,
  centerLongitude: -74.0060,
  defaultZoomLevel: 12,
  country: 'Your Country',
)
```

### Adding New Render Themes
```dart
// In RenderTheme enum
newTheme('Display Name', 'theme_file.xml')
```

### Custom Renderers
```dart
// In RendererType enum
customRenderer('Custom Renderer Name')
```

## Testing

### Performance Testing
The app includes built-in performance tests accessible via the floating action button in map view:
- Line simplification benchmarks
- Concurrent task processing
- Memory management validation
- Profiler statistics

### Manual Testing
1. Test all renderer types
2. Verify theme selection for offline only
3. Check location switching
4. Monitor performance metrics
5. Validate configuration persistence

## License

This example app demonstrates the mapsforge_flutter library capabilities and is provided for educational and development purposes.

