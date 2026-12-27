import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

/// Small in-app picker used for remote uploads; keeps file selection inside
/// storage locations the app can already read without a platform picker.
///
/// [initialDirectory] ile başka bir klasörden (örn. "Farklı kaydet" hedefi)
/// başlanır; yoksa/erişilemiyorsa İndirilenler → uygulama klasörüne düşülür.
Future<File?> pickLocalFile(
  BuildContext context, {
  String? initialDirectory,
}) async {
  var current = Directory(
    (initialDirectory == null || initialDirectory.isEmpty)
        ? '/storage/emulated/0/Download'
        : initialDirectory,
  );
  if (!await current.exists()) {
    current = Directory('/storage/emulated/0/Download');
  }
  if (!await current.exists()) {
    current = await getApplicationDocumentsDirectory();
  }
  if (!context.mounted) return null;
  return showDialog<File>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, refresh) {
        List<FileSystemEntity> entries = [];
        try {
          entries = current.listSync(followLinks: false)
            ..sort(
              (a, b) => a.path.toLowerCase().compareTo(b.path.toLowerCase()),
            );
        } catch (_) {}
        return AlertDialog(
          title: Text(
            current.path.split(Platform.pathSeparator).last.isEmpty
                ? current.path
                : current.path.split(Platform.pathSeparator).last,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          content: SizedBox(
            width: 480,
            height: 420,
            child: Column(
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: current.parent.path == current.path
                        ? null
                        : () {
                            current = current.parent;
                            refresh(() {});
                          },
                    icon: const Icon(Icons.arrow_upward),
                    label: const Text('Üst klasör'),
                  ),
                ),
                Expanded(
                  child: ListView(
                    children: [
                      for (final entry in entries)
                        if (entry is Directory)
                          ListTile(
                            dense: true,
                            leading: const Icon(Icons.folder),
                            title: Text(
                              entry.path.split(Platform.pathSeparator).last,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            onTap: () {
                              current = entry;
                              refresh(() {});
                            },
                          )
                        else if (entry is File)
                          ListTile(
                            dense: true,
                            leading: const Icon(
                              Icons.insert_drive_file_outlined,
                            ),
                            title: Text(
                              entry.path.split(Platform.pathSeparator).last,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            onTap: () => Navigator.pop(ctx, entry),
                          ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Vazgeç'),
            ),
          ],
        );
      },
    ),
  );
}

/// Klasör seçici: "Bu klasör" onayıyla seçili dizini döndürür.
///
/// Taşıma/kopyalama hedefi (klasör menüsü → "Taşı…") ve "Farklı kaydet"
/// için kullanılır; yalnız uygulamanın okuyabildiği konumlarda gezinilir.
Future<Directory?> pickDirectory(
  BuildContext context, {
  String? initialDirectory,
  String title = 'Klasör seç',
  String confirmLabel = 'Bu klasöre',
}) async {
  var current = Directory(
    (initialDirectory == null || initialDirectory.isEmpty)
        ? '/storage/emulated/0'
        : initialDirectory,
  );
  if (!await current.exists()) {
    current = Directory('/storage/emulated/0');
  }
  if (!await current.exists()) {
    current = await getApplicationDocumentsDirectory();
  }
  if (!context.mounted) return null;
  return showDialog<Directory>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, refresh) {
        List<Directory> folders = [];
        try {
          folders = current
              .listSync(followLinks: false)
              .whereType<Directory>()
              .where((d) {
                final name = d.path.split(Platform.pathSeparator).last;
                return !name.startsWith('.');
              })
              .toList()
            ..sort(
              (a, b) => a.path.toLowerCase().compareTo(b.path.toLowerCase()),
            );
        } catch (_) {}
        return AlertDialog(
          title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
          content: SizedBox(
            width: 520,
            height: 440,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Üst klasör',
                      onPressed: current.parent.path == current.path
                          ? null
                          : () {
                              current = current.parent;
                              refresh(() {});
                            },
                      icon: const Icon(Icons.arrow_upward_rounded),
                    ),
                    Expanded(
                      child: Text(
                        current.path,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(ctx).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
                const Divider(height: 1),
                Expanded(
                  child: folders.isEmpty
                      ? const Center(child: Text('Alt klasör yok'))
                      : ListView.builder(
                          itemCount: folders.length,
                          itemBuilder: (_, i) {
                            final dir = folders[i];
                            return ListTile(
                              leading: const Icon(Icons.folder_rounded),
                              title: Text(
                                dir.path.split(Platform.pathSeparator).last,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              onTap: () {
                                current = dir;
                                refresh(() {});
                              },
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, current),
              child: Text(confirmLabel),
            ),
          ],
        );
      },
    ),
  );
}

Future<String?> askRemoteName(
  BuildContext context,
  String title, {
  String? initial,
}) async {
  final c = TextEditingController(text: initial);
  final value = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: c,
        autofocus: true,
        decoration: const InputDecoration(labelText: 'Ad'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, c.text.trim()),
          child: const Text('Kaydet'),
        ),
      ],
    ),
  );
  c.dispose();
  return value;
}

Future<bool> confirmRemoteDelete(BuildContext context, String name) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Uzak öğeyi sil'),
        content: Text('"$name" sunucudan kalıcı olarak silinsin mi?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    ) ==
    true;
