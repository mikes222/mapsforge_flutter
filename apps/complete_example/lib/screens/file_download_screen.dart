import 'package:complete_example/models/app_models.dart';
import 'package:complete_example/screens/map_view_screen.dart';
import 'package:complete_example/services/platform_file_download_service.dart';
import 'package:complete_example/widget/download_location_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mapsforge_flutter/mapsforge.dart';

import 'file_exists.dart';

class FileDownloadScreen extends StatefulWidget {
  final AppConfiguration configuration;

  const FileDownloadScreen({super.key, required this.configuration});

  @override
  State<FileDownloadScreen> createState() => _FileDownloadScreenState();
}

//////////////////////////////////////////////////////////////////////////////

class _FileDownloadScreenState extends State<FileDownloadScreen> {
  late final PlatformFileDownloadService _downloadService;
  Future<void>? _downloadFuture;

  int percent = 0;
  String? _downloadPath;
  bool _isDownloadStarted = false;
  String? _errorMessage;
  StackTrace? _stacktrace;

  @override
  void initState() {
    super.initState();
    _downloadService = PlatformFileDownloadService();
    // Web: wait for the user to choose OPFS download vs HTTP Range streaming.
  }

  @override
  void dispose() {
    _downloadService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('File download'), backgroundColor: Theme.of(context).colorScheme.inversePrimary),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: FutureBuilder(
            future: _downloadFuture,
            builder: (BuildContext context, AsyncSnapshot snapshot) {
              if (snapshot.error != null) {
                return ErrorhelperWidget(error: snapshot.error!, stackTrace: snapshot.stackTrace);
              }
              return Column(
                children: [
                  _buildMapView(),
                  const SizedBox(height: 16),
                  if (!kIsWeb && !_isDownloadStarted)
                    DownloadLocationSelector(filename: widget.configuration.location.getLocalfilename(), onLocationSelected: _onLocationSelected),
                  const SizedBox(height: 16),
                  if (_isDownloadStarted) ...[
                    LinearProgressIndicator(value: percent / 100.0, minHeight: 16),
                    const SizedBox(height: 8),
                    Text('$percent % completed'),
                  ],
                  if (_errorMessage != null) ErrorhelperWidget(error: _errorMessage!, stackTrace: _stacktrace),
                  if (!kIsWeb && !_isDownloadStarted) _buildStartDownloadButton(),
                  if (kIsWeb && !_isDownloadStarted) ...[
                    _buildWebOptionsInfo(),
                    _buildWebOpfsDownloadButton(),
                    _buildWebHttpRangeButton(),
                  ],
                  if (_downloadPath != null) Text("$_downloadPath"),
                  if (percent == 100 && _errorMessage == null) _buildNavigateToMapButton(useHttpRange: false),
                  if (_errorMessage != null) _buildRetryButton(),
                  if (widget.configuration.renderTheme == RenderTheme.hillshadingTheme)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Text("Store the hgt-files into /data/user/0/com.example.complete_example/cache"),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  void _startDownload() {
    if (_isDownloadStarted) return;

    setState(() {
      _isDownloadStarted = true;
      _errorMessage = null;
      _stacktrace = null;
      percent = 0;
    });

    _downloadFuture = _downloadMap();
  }

  void _openHttpRangeMap() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (context) => MapViewScreen(configuration: widget.configuration, useHttpRange: true),
      ),
    );
  }

  Future<void> _downloadMap() async {
    try {
      final filename = widget.configuration.location.getLocalfilename();

      final path = await _downloadService.downloadFile(
        url: widget.configuration.location.url,
        filename: filename,
        savePath: _downloadPath,
        onProgress: showDownloadProgress,
      );

      if (!mounted) return;
      setState(() {
        _downloadPath = path;
        percent = 100;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(kIsWeb ? 'Download completed into OPFS: $path' : 'File saved to: $path'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e, stacktrace) {
      print(stacktrace);
      setState(() {
        _errorMessage = e.toString();
        _stacktrace = stacktrace;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Download failed: $e'), backgroundColor: Colors.red));
      }
    }
  }

  void _onLocationSelected(String path) {
    setState(() {
      _downloadPath = path;
      if (localFileExists(path)) {
        percent = 100;
        _isDownloadStarted = true;
      }
    });
  }

  void showDownloadProgress(int received, int total) {
    if (total != -1) {
      setState(() {
        percent = (received / total * 100).round();
      });
    }
  }

  Widget _buildMapView() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.blue.shade100, Colors.blue.shade300]),
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(height: 24),
            Icon(Icons.map, size: 120, color: Colors.blue.shade700),
            const SizedBox(height: 24),
            Text(
              kIsWeb ? 'Offline map (web)' : 'Map View Download',
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: Colors.blue.shade700, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Text(
              kIsWeb
                  ? 'Download into OPFS, or stream required chunks from the server via HTTP Range.'
                  : 'Please wait until the download is complete',
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: Colors.blue.shade600),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Widget _buildStartDownloadButton() {
    return Column(
      children: [
        Container(
          width: double.infinity,
          margin: const EdgeInsets.only(top: 16),
          child: ElevatedButton.icon(
            onPressed: _downloadPath != null ? _startDownload : null,
            icon: const Icon(Icons.download),
            label: const Text('Start Download'),
            style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 12)),
          ),
        ),
      ],
    );
  }

  Widget _buildNavigateToMapButton({required bool useHttpRange}) {
    return Column(
      children: [
        Container(
          width: double.infinity,
          margin: const EdgeInsets.only(top: 16),
          child: ElevatedButton.icon(
            onPressed: () {
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(
                  builder: (context) => MapViewScreen(
                    configuration: widget.configuration,
                    downloadPath: _downloadPath,
                    useHttpRange: useHttpRange,
                  ),
                ),
              );
            },
            icon: const Icon(Icons.map),
            label: const Text('Open Map View'),
            style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 12)),
          ),
        ),
      ],
    );
  }

  Widget _buildWebOptionsInfo() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.only(top: 16),
      decoration: BoxDecoration(
        color: Colors.blue.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.blue.shade200),
      ),
      child: Column(
        children: [
          Icon(Icons.info, color: Colors.blue.shade600),
          const SizedBox(height: 8),
          Text(
            'Web map access',
            style: TextStyle(color: Colors.blue.shade600, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            'Both options need CORS + HTTP Range on the map host '
            '(see doc/web-opfs-readbuffer.md). Neither loads the whole .map into RAM.\n\n'
            'URL: ${widget.configuration.location.url}',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.blue.shade700),
          ),
        ],
      ),
    );
  }

  Widget _buildWebOpfsDownloadButton() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 16),
      child: ElevatedButton.icon(
        onPressed: _startDownload,
        icon: const Icon(Icons.download),
        label: const Text('Download to OPFS, then open'),
        style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 12)),
      ),
    );
  }

  Widget _buildWebHttpRangeButton() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 12),
      child: OutlinedButton.icon(
        onPressed: _openHttpRangeMap,
        icon: const Icon(Icons.cloud_download_outlined),
        label: const Text('Open via HTTP Range (no download)'),
        style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 12)),
      ),
    );
  }

  Widget _buildRetryButton() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 16),
      child: ElevatedButton.icon(
        onPressed: () {
          setState(() {
            _isDownloadStarted = false;
            _errorMessage = null;
            _stacktrace = null;
            percent = 0;
          });
          _startDownload();
        },
        icon: const Icon(Icons.refresh),
        label: const Text('Retry Download'),
        style: ElevatedButton.styleFrom(backgroundColor: Colors.orange, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 12)),
      ),
    );
  }
}
