# Web large mapfiles via OPFS

## Split of responsibilities

| Layer | Responsibility |
| --- | --- |
| **App** | Download the `.map` in Range chunks and write each chunk into OPFS as it arrives. Never buffer the whole file in memory. |
| **Library** | Random-access reads through `ReadbufferOpfs` (`ReadbufferSource`) and parsing via `Mapfile.createFromSource`. |

There is **no** library URL+Range reader on this path. The library only reads local OPFS.

## API

- `ReadbufferOpfs(fileName)` / `ReadbufferOpfs.fromHandle(handle)` — web (JS + Wasm)
- `Mapfile.createFromSource(source: …)` — any platform
- `createReadbufferSource(name)` on web → OPFS basename

## Demo app: `complete_example` (web)

On web, offline maps are downloaded with concurrent Range GETs into OPFS (serialized chunk writes; never the whole file in RAM), then opened with `Mapfile.createFromSource` + `ReadbufferOpfs`. Pick any remote map in the UI (e.g. **Austria** → `austria.map`). Main-thread `Mapfile` is used on web (no `IsolateMapfile`).

`simple_example` stays the small Monaco asset demo (`createFromContent`); it does not use OPFS.

## CORS requirements (map host) — required for Chrome

Probed 2026-12-16 (Europe/Vienna): the map URL supports `Accept-Ranges: bytes` and returns `206` for Range GETs, but **still sends no `Access-Control-*` headers**. `OPTIONS` returns **405 Not Allowed**. Chrome then fails with `TypeError: Failed to fetch` on the first cross-origin `HEAD` from `http://localhost:<port>`.

This is a **server CORS** issue, not a full-file download bug. Chunked Range downloads cannot work from the browser until CORS is fixed. Do **not** work around by buffering the whole `.map` in RAM.

### What the browser needs

For Flutter web (origin typically `http://localhost:XXXX`):

| Request | Why |
| --- | --- |
| `HEAD` / `GET` response | Must include `Access-Control-Allow-Origin` (`*` or the exact localhost origin). Otherwise even a “simple” HEAD fails with Failed to fetch. |
| `OPTIONS` preflight | Required because chunked download sets the non-safelisted `Range` request header. Must **not** be 405. |
| `Allow-Headers: Range` | So the preflight permits Range GETs. |
| `Expose-Headers` | So JS can read `Content-Length` / `Content-Range`. |

Required response headers (on the map file location, including OPTIONS):

```http
Access-Control-Allow-Origin: *
Access-Control-Allow-Methods: GET, HEAD, OPTIONS
Access-Control-Allow-Headers: Range
Access-Control-Expose-Headers: Content-Length, Content-Range, Accept-Ranges
Accept-Ranges: bytes
```

If you cannot use `*`, echo the request `Origin` (e.g. `http://localhost:xxxxx`) instead.

### nginx snippet

```nginx
location /mapsforge_examples/ {
    # existing file serving…
    add_header Accept-Ranges bytes always;
    add_header Access-Control-Allow-Origin "*" always;
    add_header Access-Control-Allow-Methods "GET, HEAD, OPTIONS" always;
    add_header Access-Control-Allow-Headers "Range" always;
    add_header Access-Control-Expose-Headers "Content-Length, Content-Range, Accept-Ranges" always;

    if ($request_method = OPTIONS) {
        add_header Access-Control-Allow-Origin "*";
        add_header Access-Control-Allow-Methods "GET, HEAD, OPTIONS";
        add_header Access-Control-Allow-Headers "Range";
        add_header Access-Control-Max-Age 86400;
        add_header Content-Length 0;
        return 204;
    }
}
```

### Apache snippet

```apache
<Location "/mapsforge_examples/">
  Header always set Access-Control-Allow-Origin "*"
  Header always set Access-Control-Allow-Methods "GET, HEAD, OPTIONS"
  Header always set Access-Control-Allow-Headers "Range"
  Header always set Access-Control-Expose-Headers "Content-Length, Content-Range, Accept-Ranges"
  Header always set Accept-Ranges "bytes"

  RewriteEngine On
  RewriteCond %{REQUEST_METHOD} OPTIONS
  RewriteRule ^(.*)$ $1 [R=204,L]
</Location>
```

### Cloudflare Transform Rule (approx.)

Modify response headers for `https://dailyflightbuddy.com/mapsforge_examples/*`:

- Set `Access-Control-Allow-Origin` = `*`
- Set `Access-Control-Allow-Methods` = `GET, HEAD, OPTIONS`
- Set `Access-Control-Allow-Headers` = `Range`
- Set `Access-Control-Expose-Headers` = `Content-Length, Content-Range, Accept-Ranges`

Plus a separate rule or Worker so `OPTIONS` returns **204** (not origin 405).

### Quick verify (from any machine)

```bash
curl -sI -H "Origin: http://localhost:8080" \
  https://dailyflightbuddy.com/mapsforge_examples/austria.map
# expect Access-Control-Allow-Origin

curl -sD - -o NUL -X OPTIONS \
  -H "Origin: http://localhost:8080" \
  -H "Access-Control-Request-Method: GET" \
  -H "Access-Control-Request-Headers: range" \
  https://dailyflightbuddy.com/mapsforge_examples/austria.map
# expect 204 (or 200), not 405, with Allow-Headers: Range
```

## Android compileSdk note (unrelated to web Color errors)

Web `'Color' isn't a type` cascades are a **Dart/Flutter analyzer/compiler** issue, **not** Android AAPT/Gradle. Raising `compileSdk` cannot fix them.

`complete_example` no longer depends on `system_info2` (that package broke web JS compile via large integer literals — first error is usually `0x7fffffffffffffff can't be represented exactly in JavaScript` in `memory_windows.dart`, not a Color storm). `MemoryMgr` is a no-op reporter on all platforms.

**About `'Color' isn't a type` storms:** that cascade means `dart:ui` failed to resolve (first error is often `Target of URI doesn't exist: 'dart:ui'`). It shows up when analyzing Flutter/`material_ui` sources without a Flutter package config. It is **not** fixed by raising Android `compileSdk`. On Flutter 3.50.2, `flutter build web` / `flutter run -d chrome` for `complete_example` succeed after a clean `flutter pub get` from the monorepo root.

**About `dart:ui is not available on this platform` at compile/run:** that is the same root cause with a clearer first error. Reproduced for `online_renderer_example` with `dart run lib/main.dart` (import path: `label_view.dart` → `material_ui` → `flutter` → `dart:ui`). `flutter run -d chrome` succeeds. This is **not** a missing Flutter dependency on `mapsforge_flutter` (it already depends on the Flutter SDK); it means the process was started as pure Dart (CLI / Dart run config) instead of a Flutter device target. Always run the example apps as Flutter apps.

App modules in this checkout already use `compileSdk = 37`.

If Android **plugin subprojects** fail AAR metadata checks, add this to the example’s root `android/build.gradle.kts` (Kotlin DSL; sets modern `compileSdk`, not `compileSdkVersion`). Guard `afterEvaluate` because Flutter’s `evaluationDependsOn(":app")` may already have evaluated `:app`:

```kotlin
val minCompileSdk = 37
fun Project.liftCompileSdkIfNeeded() {
    val android = extensions.findByName("android") ?: return
    try {
        val getCompileSdk = android.javaClass.methods.firstOrNull {
            it.name == "getCompileSdk" && it.parameterCount == 0
        } ?: return
        val setCompileSdk = android.javaClass.methods.firstOrNull {
            it.name == "setCompileSdk" &&
                it.parameterCount == 1 &&
                (it.parameterTypes[0] == Int::class.javaPrimitiveType ||
                    it.parameterTypes[0] == Integer::class.java)
        } ?: return
        val current = getCompileSdk.invoke(android) as? Int ?: return
        if (current in 1 until minCompileSdk) {
            setCompileSdk.invoke(android, minCompileSdk)
        }
    } catch (_: Exception) {
    }
}
subprojects {
    if (state.executed) {
        liftCompileSdkIfNeeded()
    } else {
        afterEvaluate { liftCompileSdkIfNeeded() }
    }
}
```

Note: root `.gitignore` contains `android/`, so platform Gradle files are **not** in git for these examples; apply locally (or change gitignore if you want them tracked).

## Factory note

`readbuffer_factory.dart` selects:

- `dart.library.io` → filesystem `ReadbufferFile`
- `dart.library.js_interop` → OPFS `ReadbufferOpfs` (JS and Wasm)

Legacy `dart:html` URL/File readers remain in-tree but are not wired by the factory.
