import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/lookup.dart';
import '../models/report.dart';

/// Asks what is wrong with a translation, then opens a GitHub issue or copies
/// the report to send another way. Nothing is sent without one of the two.
Future<void> showReportDialog(BuildContext context, Lookup item,
        {required bool online}) =>
    showDialog<void>(
      context: context,
      builder: (_) => _ReportDialog(item: item, online: online),
    );

class _ReportDialog extends StatefulWidget {
  const _ReportDialog({required this.item, required this.online});

  final Lookup item;
  final bool online;

  @override
  State<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<_ReportDialog> {
  final _correction = TextEditingController();
  final _comment = TextEditingController();

  @override
  void dispose() {
    _correction.dispose();
    _comment.dispose();
    super.dispose();
  }

  String get _text => reportText(widget.item,
      online: widget.online,
      correction: _correction.text,
      comment: _comment.text);

  Future<void> _copy(String message) async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    await Clipboard.setData(ClipboardData(text: _text));
    navigator.pop();
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _open() async {
    final navigator = Navigator.of(context);
    var opened = false;
    try {
      opened = await launchUrl(
        reportUri(widget.item,
            online: widget.online,
            correction: _correction.text,
            comment: _comment.text),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      // No browser to open it with.
    }
    if (!mounted) return;
    if (opened) {
      navigator.pop();
    } else {
      await _copy('Could not open GitHub. The report is copied instead.');
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Report wrong translation'),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${widget.item.source} → ${widget.item.target}',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            TextField(
              controller: _correction,
              maxLength: 100,
              decoration: const InputDecoration(
                  labelText: 'What should it be? (optional)'),
            ),
            TextField(
              controller: _comment,
              maxLength: 300,
              minLines: 1,
              maxLines: 3,
              decoration:
                  const InputDecoration(labelText: 'Comment (optional)'),
            ),
            const Text(
              'Open GitHub needs a GitHub account, and the report can be seen '
              'by anyone. Do not type personal details.',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => _copy('Report copied. Send it to the app owner.'),
            child: const Text('Copy report'),
          ),
          FilledButton(onPressed: _open, child: const Text('Open GitHub')),
        ],
      );
}
