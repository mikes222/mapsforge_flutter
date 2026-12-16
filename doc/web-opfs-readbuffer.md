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

## `simple_example` (web)

Downloads `https://dailyflightbuddy.com/mapsforge_examples/austria.map` into OPFS (`austria.map`) with concurrent Range GETs and serialized OPFS writes, then opens it with `Mapfile.createFromSource`. Non-web builds still load `assets/monaco.map` via `createFromContent`.

Main-thread `Mapfile` is used on web (no `IsolateMapfile`).

## CORS requirements (map host)

Michael controls CORS on `dailyflightbuddy.com`. For Chrome (JS and Wasm) the host must allow the Flutter web origin to:

1. **HEAD** and/or **GET** with `Range`
2. Respond to **OPTIONS** preflight when `Range` is requested (non-safelisted header)
3. Send ACAO (and credentials policy as needed), e.g.:

```http
Access-Control-Allow-Origin: <flutter-web-origin>   # or *
Access-Control-Allow-Methods: GET, HEAD, OPTIONS
Access-Control-Allow-Headers: Range
Access-Control-Expose-Headers: Content-Length, Content-Range, Accept-Ranges
Accept-Ranges: bytes
```

Without this, `OpfsMapDownloader` cannot fetch chunks from the browser.

## Factory note

`readbuffer_factory.dart` selects:

- `dart.library.io` → filesystem `ReadbufferFile`
- `dart.library.js_interop` → OPFS `ReadbufferOpfs` (JS and Wasm)

Legacy `dart:html` URL/File readers remain in-tree but are not wired by the factory.
