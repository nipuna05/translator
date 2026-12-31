import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../widgets/backdrop.dart';

const repoUrl = 'https://github.com/nipuna05/translator';
const webAppUrl = 'https://nipuna05.github.io/translator/';

/// The newest release always serves these file names.
const downloadBase = '$repoUrl/releases/latest/download';

class Download {
  const Download(this.platform, this.name, this.icon, this.file, this.steps);

  final TargetPlatform platform;
  final String name;
  final IconData icon;

  /// Null when there is no file a normal user can install.
  final String? file;
  final String steps;
}

const downloads = <Download>[
  Download(
    TargetPlatform.android,
    'Android',
    Icons.android,
    'translator-android.apk',
    'Open the downloaded file and allow your browser to install apps when '
        'asked. Android may warn that the app is not from the Play Store.',
  ),
  Download(
    TargetPlatform.windows,
    'Windows',
    Icons.desktop_windows,
    'translator-windows.zip',
    'Unzip the whole folder, then run translator.exe. If Windows shows a blue '
        'warning, choose "More info" and "Run anyway".',
  ),
  Download(
    TargetPlatform.iOS,
    'iPhone / iPad',
    Icons.phone_iphone,
    null,
    'Open this page in Safari, tap Share, then "Add to Home Screen". It needs '
        'the internet to open. A real iOS app needs an Apple Developer account.',
  ),
];

/// Lets the user pick a platform; the one they are on is selected first.
class DownloadScreen extends StatefulWidget {
  const DownloadScreen({super.key});

  @override
  State<DownloadScreen> createState() => _DownloadScreenState();
}

class _DownloadScreenState extends State<DownloadScreen> {
  Download _selected = downloads.firstWhere(
    (d) => d.platform == defaultTargetPlatform,
    orElse: () => downloads.first,
  );

  Future<void> _open(String url) async {
    if (!await launchUrl(Uri.parse(url)) && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not open $url')));
    }
  }

  @override
  Widget build(BuildContext context) => Backdrop(child: Scaffold(
        appBar: AppBar(title: const Text('Download app')),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text('Choose your device',
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 12),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final d in downloads)
                      ChoiceChip(
                        avatar: Icon(d.icon, size: 18),
                        showCheckmark: false,
                        label: Text(d.name),
                        selected: d == _selected,
                        onSelected: (_) => setState(() => _selected = d),
                      ),
                  ]),
                  const SizedBox(height: 24),
                  if (_selected.file != null)
                    FilledButton.icon(
                      icon: const Icon(Icons.download),
                      label: Text('Download for ${_selected.name}'),
                      onPressed: () => _open('$downloadBase/${_selected.file}'),
                    ),
                  const SizedBox(height: 16),
                  Text(_selected.steps),
                  const SizedBox(height: 24),
                  TextButton(
                    onPressed: () => _open('$repoUrl/releases'),
                    child: const Text('All versions and files'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ));
}
