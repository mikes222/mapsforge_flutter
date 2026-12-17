import 'package:mapsforge_flutter_core/model.dart';

/// Non-web stub: OPFS / browser HTTP Range map storage is browser-only.
Future<String> downloadMapToOpfs({
  required String url,
  required String fileName,
  void Function(int received, int total)? onProgress,
}) {
  throw UnsupportedError('OPFS map download is only available on web.');
}

Future<Datastore> openMapfileFromOpfs(String fileName) {
  throw UnsupportedError('OPFS map open is only available on web.');
}

Future<Datastore> openMapfileFromHttpRange(String url) {
  throw UnsupportedError('HTTP Range map open is only available on web.');
}
