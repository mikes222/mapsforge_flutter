// Prefer js_interop (web JS/Wasm) before io so web never falls through to dart:io.
export '_io_web_factory.dart'
    if (dart.library.js_interop) '_web_factory.dart'
    if (dart.library.io) '_io_web_factory.dart';
