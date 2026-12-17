# online_renderer_example

A simple **Flutter** example for using online renderers (OSM / ArcGIS).

## Screenshots

![Austria offline](https://raw.githubusercontent.com/mikes222/mapsforge_flutter/master/doc/Screenshot_2021-11-30-13-30-30-638.jpeg)
![Austria Satellite](https://raw.githubusercontent.com/mikes222/mapsforge_flutter/master/doc/Screenshot_2021-11-30-13-30-50-948.jpeg)
![Indoor navigation](https://raw.githubusercontent.com/mikes222/mapsforge_flutter/master/doc/Screenshot_2021-11-30-13-31-25-355.jpeg)
![Contour](https://raw.githubusercontent.com/mikes222/mapsforge_flutter/master/doc/Screenshot_2021-11-30-13-34-11-891.jpeg)
![City](https://raw.githubusercontent.com/mikes222/mapsforge_flutter/master/doc/Screenshot_2021-11-30-13-36-05-612.jpeg)
![Hillshading](https://raw.githubusercontent.com/mikes222/mapsforge_flutter/master/doc/Screenshot_20260201_104534.png)

See [mapsforge_flutter](https://pub.dev/packages/mapsforge_flutter) for more details.

## Quick Start

```bash
cd apps/online_renderer_example
flutter pub get
flutter run -d chrome          # or: flutter run -d windows / an Android device
```

Platform folders (`android/`, `web/`, …) and `.metadata` are tracked in this repo. You normally do **not** need `flutter create .` unless you deleted those trees locally.

## Always run as Flutter — not Dart

This app (and `mapsforge_flutter`) imports Flutter widgets via `material_ui` and uses `dart:ui`. That only works when the **Flutter** toolchain targets a device platform (Chrome, Android, Windows, …).

| Do | Don't |
|----|--------|
| `flutter run` / `flutter run -d chrome` | `dart run` / `dart run lib/main.dart` |
| Android Studio / IntelliJ **Flutter** run configuration | **Dart** run configuration on `main.dart` |
| Open this folder as a Flutter project (or use the shared launch configs) | Treat the monorepo package as a pure-Dart CLI |

If you see:

```text
Error: Dart library 'dart:ui' is not available on this platform.
… label_view.dart => material_ui => flutter => dart:ui
```

you launched with the Dart VM instead of Flutter. Switch to a Flutter device run; no package change will make `dart run` work for this UI app.

`label_view.dart` importing `material_ui` is expected: Mapsforge UI widgets are Flutter widgets. `mapsforge_flutter` already declares a `flutter:` SDK dependency.

## IDE tips

- **VS Code / Cursor:** use the shared `.vscode/launch.json` (“online_renderer_example (Chrome)” etc.).
- **Android Studio:** choose a Flutter device in the toolbar, then Run. Prefer the shared `.idea/runConfigurations/flutter_main.xml` over any “Dart” configuration IntelliJ may invent for `lib/main.dart`.
