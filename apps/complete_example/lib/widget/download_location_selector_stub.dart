import 'package:material_ui/material_ui.dart';

/// Web stub — download location is chosen by the browser / OPFS, not the app.
class DownloadLocationSelector extends StatelessWidget {
  final String filename;
  final Function(String path) onLocationSelected;
  final String? initialPath;

  const DownloadLocationSelector({
    super.key,
    required this.filename,
    required this.onLocationSelected,
    this.initialPath,
  });

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
