import 'dart:io';

import 'package:flutter/material.dart';

import '../models/remote_item.dart';
import '../screens/text_editor_screen.dart';
import 'remote_download.dart';

bool isRemoteTextFile(String name) => RegExp(
  r'\.(txt|md|csv|json|xml|yaml|yml|log|ini|conf|dart|js|html|css|sh|py)$',
  caseSensitive: false,
).hasMatch(name);

Future<void> editRemoteText(
  BuildContext context,
  RemoteItem item, {
  required Future<void> Function(File) download,
  required Future<void> Function(File) upload,
}) async {
  final temp = File(
    '${Directory.systemTemp.path}${Platform.pathSeparator}makay_remote_${DateTime.now().microsecondsSinceEpoch}_${RemoteDownload.sanitizeFileName(item.name)}',
  );
  await download(temp);
  final before = await temp.readAsBytes();
  if (!context.mounted) return;
  await Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) => TextEditorScreen(file: temp, title: item.name),
    ),
  );
  if (!context.mounted) return;
  final after = await temp.readAsBytes();
  var changed = before.length != after.length;
  if (!changed) {
    for (var i = 0; i < before.length; i++) {
      if (before[i] != after[i]) {
        changed = true;
        break;
      }
    }
  }
  if (changed) {
    await upload(temp);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${item.name} uzak sunucuya kaydedildi')),
      );
    }
  }
  try {
    await temp.delete();
  } catch (_) {}
}
