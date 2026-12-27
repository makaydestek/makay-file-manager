import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/remote_item.dart';
import '../../services/clipboard_manager.dart';
import '../../services/file_service.dart';
import '../../services/remote_service.dart';
import '../../services/remote_transfer_service.dart';
import '../../services/transfer.dart';
import '../../services/remote_browse_prefs.dart';
import '../../services/remote_download.dart' show RemoteDownload;
import '../../services/remote_preview.dart';
import '../../services/remote_text_editor.dart';
import '../../utils/formats.dart';
import '../../widgets/remote_thumb.dart';
import '../../widgets/transfer_progress_dialog.dart';
import '../../utils/tv_ui.dart';
import '../../widgets/tv_focusable.dart';

/// Protokol ekranlarının bağladığı ortak uzak gezinme yüzeyi.
///
/// F Dosya Yöneticisi tarzı: sıralama, liste/ızgara, arama, önizleme,
/// indirme menüsü, breadcrumb, üst klasör.
class RemoteBrowseScaffold extends StatefulWidget {
  const RemoteBrowseScaffold({
    super.key,
    required this.title,
    required this.subtitleIcon,
    required this.pathLabel,
    required this.crumbs,
    required this.canGoUp,
    required this.locationKey,
    required this.location,
    required this.items,
    required this.loading,
    required this.error,
    required this.onRefresh,
    required this.onOpenDir,
    required this.onGoUp,
    required this.onCrumb,
    required this.download,
    this.fetchBytes,
    this.networkUrlFor,
    this.httpHeaders,
    this.extraActions = const [],
    this.extraMenuItems,
    this.onUpload,
    this.onCreateDirectory,
    this.onRename,
    this.onDelete,
    this.listDirectory,
    this.onUploadFile,
    this.onCopyToPath,
    this.onCreateDirectoryAt,
    this.onMoveToPath,
    this.editFile,
    this.openMediaDirectly,
    this.openVideoDirectly,
  });

  final String title;
  final IconData subtitleIcon;

  /// AppBar altındaki kısa yol metni (SMB UNC vb.).
  final String pathLabel;

  /// Breadcrumb parçaları: (etiket, mutlak yol).
  final List<(String label, String path)> crumbs;

  final bool canGoUp;
  final String locationKey;
  final RemoteLocation location;
  final List<RemoteItem> items;
  final bool loading;
  final String? error;
  final Future<void> Function() onRefresh;
  final void Function(RemoteItem item) onOpenDir;
  final VoidCallback onGoUp;
  final void Function(String path) onCrumb;

  /// Dosyayı yerel hedefe indirir.
  final Future<void> Function(RemoteItem item, File target) download;

  /// Küçük resim / önizleme için bayt indirme (isteğe bağlı).
  final Future<Uint8List> Function(RemoteItem item)? fetchBytes;

  /// WebDAV gibi doğrudan ağ URL'si (önizleme için).
  final Uri? Function(RemoteItem item)? networkUrlFor;
  final Map<String, String>? httpHeaders;

  /// AppBar ekstra aksiyonları (SMB yükle/yeni klasör).
  final List<Widget> extraActions;

  /// Satır menüsüne protokole özel ek öğeler (yeniden adlandır / sil).
  final List<Widget> Function(
    BuildContext context,
    RemoteItem item,
    void Function() close,
  )?
  extraMenuItems;
  final Future<void> Function()? onUpload;
  final Future<void> Function()? onCreateDirectory;
  final Future<void> Function(RemoteItem item)? onRename;
  final Future<void> Function(RemoteItem item)? onDelete;
  final Future<List<RemoteItem>> Function(String path)? listDirectory;
  final Future<void> Function(File file)? onUploadFile;
  final Future<void> Function(RemoteItem item, String remotePath)? onCopyToPath;
  final Future<void> Function(String remotePath)? onCreateDirectoryAt;
  final Future<void> Function(RemoteItem item, String remotePath)? onMoveToPath;
  final Future<void> Function(RemoteItem item)? editFile;

  /// Protokolün desteklediği durumlarda medyayı yerel kopya oluşturmadan açar.
  final Future<void> Function(RemoteItem item)? openMediaDirectly;
  /// Video/sesi uzak bayt aralıklarıyla doğrudan açar.
  final Future<void> Function(RemoteItem item)? openVideoDirectly;

  @override
  State<RemoteBrowseScaffold> createState() => _RemoteBrowseScaffoldState();
}

class _RemoteBrowseScaffoldState extends State<RemoteBrowseScaffold> {
  final _prefs = RemoteBrowsePrefs();
  final _searchController = TextEditingController();
  bool _prefsReady = false;
  bool _searchActive = false;
  bool _operationBusy = false;
  bool _selectionMode = false;
  final Set<String> _selected = {};
  bool _hasPastedCopy = false;
  String? _lastSourcePath;
  List<String> _bookmarks = [];
  List<String> _recentPaths = [];
  List<RemoteItem> _recentItems = [];
  Directory _localDirectory = Directory('/storage/emulated/0/Download');
  final Set<String> _localSelected = {};
  String _query = '';

  bool get _clipboardIsCut => ClipboardManager.instance.isCut;
  int get _clipboardCount =>
      ClipboardManager.instance.remoteItems.length +
      ClipboardManager.instance.entries.length;

  void _onClipboardChanged() {
    if (mounted) setState(() => _hasPastedCopy = false);
  }

  @override
  void initState() {
    super.initState();
    ClipboardManager.instance.addListener(_onClipboardChanged);
    _prefs.load().then((_) {
      if (mounted) setState(() => _prefsReady = true);
    });
    _loadPaths();
  }

  String get _pathKey => 'remote.paths.${widget.locationKey}';
  Future<void> _loadPaths() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _bookmarks = p.getStringList('$_pathKey.bookmarks') ?? [];
      _recentPaths = p.getStringList('$_pathKey.recent') ?? [];
      _recentItems = _decodeRecentItems(
        p.getStringList('$_pathKey.recent_items') ?? const [],
      );
    });
  }

  List<RemoteItem> _decodeRecentItems(List<String> rawItems) {
    final items = <RemoteItem>[];
    for (final raw in rawItems) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is! Map) continue;
        items.add(RemoteItem(
          name: decoded['name'] as String? ?? '',
          remotePath: decoded['remotePath'] as String? ?? '',
          isDir: decoded['isDir'] as bool? ?? false,
          size: (decoded['size'] as num?)?.toInt() ?? 0,
          modified: DateTime.tryParse(decoded['modified'] as String? ?? ''),
        ));
      } catch (_) {}
    }
    return items;
  }

  Future<void> _recordRemoteItem(RemoteItem item) async {
    final prefs = await SharedPreferences.getInstance();
    _recentItems = [
      item,
      ..._recentItems.where((recent) => recent.remotePath != item.remotePath),
    ].take(30).toList(growable: false);
    await prefs.setStringList(
      '$_pathKey.recent_items',
      [
        for (final recent in _recentItems)
          jsonEncode({
            'name': recent.name,
            'remotePath': recent.remotePath,
            'isDir': recent.isDir,
            'size': recent.size,
            'modified': recent.modified?.toIso8601String(),
          }),
      ],
    );
    if (mounted) setState(() {});
  }

  Future<void> _clearRemoteRecentItems() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('$_pathKey.recent_items');
    if (mounted) setState(() => _recentItems = []);
  }

  Future<void> _rememberPath() async {
    final p = await SharedPreferences.getInstance();
    final path = widget.crumbs.isEmpty
        ? widget.pathLabel
        : widget.crumbs.last.$2;
    _recentPaths = [
      path,
      ..._recentPaths.where((e) => e != path),
    ].take(12).toList();
    await p.setStringList('$_pathKey.recent', _recentPaths);
  }

  Future<void> _showPaths() async {
    final path = widget.crumbs.isEmpty
        ? widget.pathLabel
        : widget.crumbs.last.$2;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              leading: const Icon(Icons.bookmark_add_outlined),
              title: const Text('Bu klasörü yer imlerine ekle'),
              onTap: () async {
                final p = await SharedPreferences.getInstance();
                _bookmarks = [path, ..._bookmarks.where((e) => e != path)];
                await p.setStringList('$_pathKey.bookmarks', _bookmarks);
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) setState(() {});
              },
            ),
            if (_bookmarks.isNotEmpty)
              const ListTile(title: Text('Yer imleri')),
            for (final b in _bookmarks)
              ListTile(
                leading: const Icon(Icons.bookmark),
                title: Text(b.isEmpty ? '/' : b),
                onTap: () {
                  Navigator.pop(ctx);
                  widget.onCrumb(b);
                },
                trailing: IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () async {
                    _bookmarks.remove(b);
                    final p = await SharedPreferences.getInstance();
                    await p.setStringList('$_pathKey.bookmarks', _bookmarks);
                    if (mounted) setState(() {});
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                ),
              ),
            if (_recentPaths.isNotEmpty)
              const ListTile(title: Text('Son klasörler')),
            for (final b in _recentPaths)
              ListTile(
                leading: const Icon(Icons.history),
                title: Text(b.isEmpty ? '/' : b),
                onTap: () {
                  Navigator.pop(ctx);
                  widget.onCrumb(b);
                },
              ),
            if (_recentItems.isNotEmpty)
              ListTile(
                title: const Text('Son açılan dosyalar'),
                trailing: IconButton(
                  tooltip: 'Geçmişi temizle',
                  icon: const Icon(Icons.delete_sweep_rounded),
                  onPressed: () async {
                    await _clearRemoteRecentItems();
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                ),
              ),
            for (final item in _recentItems)
              ListTile(
                leading: Icon(item.isImage
                    ? Icons.image_rounded
                    : item.isVideo
                        ? Icons.video_file_rounded
                        : item.isAudio
                            ? Icons.audio_file_rounded
                            : Icons.insert_drive_file_rounded),
                title: Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text(item.remotePath, maxLines: 1, overflow: TextOverflow.ellipsis),
                onTap: () {
                  Navigator.pop(ctx);
                  if (item.isDir) {
                    widget.onOpenDir(item);
                  } else {
                    unawaited(_preview(item));
                  }
                },
              ),
          ],
        ),
      ),
    );
  }

  /// Klasörü favorilere ekler ya da çıkarır (yer imleriyle aynı liste).
  Future<void> _toggleFavorite(String path) async {
    final p = await SharedPreferences.getInstance();
    final added = !_bookmarks.contains(path);
    _bookmarks = added
        ? [path, ..._bookmarks]
        : _bookmarks.where((entry) => entry != path).toList();
    await p.setStringList('$_pathKey.bookmarks', _bookmarks);
    if (mounted) {
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(added
              ? 'Klasör favorilere eklendi'
              : 'Klasör favorilerden çıkarıldı'),
        ),
      );
    }
  }

  Future<void> _addCurrentPathBookmark() async {
    final p = await SharedPreferences.getInstance();
    final path = widget.crumbs.isEmpty
        ? widget.pathLabel
        : widget.crumbs.last.$2;
    _bookmarks = [path, ..._bookmarks.where((entry) => entry != path)];
    await p.setStringList('$_pathKey.bookmarks', _bookmarks);
    if (mounted) {
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Uzak klasör favorilere eklendi')),
      );
    }
  }

  Future<void> _perform(Future<void> Function() action) async {
    if (_operationBusy) return;
    if (mounted) setState(() => _operationBusy = true);
    try {
      await action();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('İşlem başarısız: $e')));
      }
    } finally {
      if (mounted) setState(() => _operationBusy = false);
    }
  }

  @override
  void dispose() {
    ClipboardManager.instance.removeListener(_onClipboardChanged);
    _searchController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant RemoteBrowseScaffold oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldPath = oldWidget.crumbs.isEmpty
        ? oldWidget.pathLabel
        : oldWidget.crumbs.last.$2;
    final newPath = widget.crumbs.isEmpty
        ? widget.pathLabel
        : widget.crumbs.last.$2;
    if (oldPath != newPath) _rememberPath();
  }

  List<RemoteItem> get _visible {
    final sorted = _prefsReady ? _prefs.sort(widget.items) : widget.items;
    return _prefs.filter(sorted, _query);
  }

  bool get _allVisibleSelected =>
      _visible.isNotEmpty &&
      _visible.every((item) => _selected.contains(item.remotePath));

  Future<void> _preview(RemoteItem item) async {
    unawaited(_recordRemoteItem(item));
    if (widget.openVideoDirectly != null && (item.isVideo || item.isAudio)) {
      await _perform(() => widget.openVideoDirectly!(item));
      return;
    }
    if (widget.openMediaDirectly != null &&
        (item.isImage || item.isVideo || item.isAudio)) {
      await _perform(() => widget.openMediaDirectly!(item));
      return;
    }
    await RemotePreview.open(
      context,
      fileName: item.name,
      locationKey: widget.locationKey,
      remotePath: item.remotePath,
      transfer: (target) => widget.download(item, target),
      transferBytes: widget.fetchBytes != null && item.isImage
          ? () => widget.fetchBytes!(item)
          : null,
      networkUrl: widget.networkUrlFor?.call(item),
      httpHeaders: widget.httpHeaders,
    );
  }

  Future<void> _download(RemoteItem item) async {
    await RemoteDownload.run(
      context,
      fileName: item.name,
      transfer: (target, token) => widget.download(item, target),
    );
  }

  Future<void> _downloadSelected() async {
    final files = widget.items
        .where((e) => _selected.contains(e.remotePath) && !e.isDir)
        .toList();
    for (final item in files) {
      await RemoteDownload.run(
        context,
        fileName: item.name,
        transfer: (target, token) => widget.download(item, target),
      );
      if (!mounted) return;
    }
    if (mounted) {
      setState(() {
        _selected.clear();
        _selectionMode = false;
      });
    }
  }

  Future<void> _deleteSelected() async {
    final selected = widget.items
        .where((e) => _selected.contains(e.remotePath))
        .toList();
    for (final item in selected) {
      if (widget.onDelete == null) break;
      await _perform(() => widget.onDelete!(item));
      if (!mounted) return;
    }
    if (mounted) {
      setState(() {
        _selected.clear();
        _selectionMode = false;
      });
    }
  }

  String _joinRemotePath(String parent, String name) {
    final separator = parent.contains('\\') && !parent.contains('/')
        ? '\\'
        : '/';
    if (parent.isEmpty) return name;
    if (parent.endsWith(separator)) return '$parent$name';
    return '$parent$separator$name';
  }

  String _parentRemotePath(String path) {
    final separator = path.contains('\\') && !path.contains('/') ? '\\' : '/';
    final trimmed = path.endsWith(separator) && path.length > 1
        ? path.substring(0, path.length - 1)
        : path;
    final index = trimmed.lastIndexOf(separator);
    if (index < 0) return '';
    if (index == 0) return separator;
    return trimmed.substring(0, index);
  }

  void _queueRemoteItems(Iterable<RemoteItem> items, {required bool cut}) {
    final files = List<RemoteItem>.of(items);
    if (files.isEmpty) return;
    if (cut) {
      ClipboardManager.instance.cutRemote(widget.location, files);
    } else {
      ClipboardManager.instance.copyRemote(widget.location, files);
    }
    setState(() {
      _hasPastedCopy = false;
      _lastSourcePath = _parentRemotePath(files.first.remotePath);
      _selected.clear();
      _selectionMode = false;
    });
  }

  void _queueSelectedRemoteItems({required bool cut}) => _queueRemoteItems(
    widget.items.where((e) => _selected.contains(e.remotePath)),
    cut: cut,
  );

  Future<String> _availableRemotePath(String parent, String name) async {
    final rows = await widget.listDirectory!(parent);
    final used = rows.map((e) => e.name.toLowerCase()).toSet();
    if (!used.contains(name.toLowerCase())) {
      return _joinRemotePath(parent, name);
    }
    final dot = name.lastIndexOf('.');
    final stem = dot > 0 ? name.substring(0, dot) : name;
    final extension = dot > 0 ? name.substring(dot) : '';
    for (var i = 1; i < 10000; i++) {
      final candidate = '$stem (kopya $i)$extension';
      if (!used.contains(candidate.toLowerCase())) {
        return _joinRemotePath(parent, candidate);
      }
    }
    throw StateError('Uzak hedefte benzersiz dosya adı üretilemedi.');
  }

  Future<void> _pasteRemoteItems() async {
    final clipboard = ClipboardManager.instance;
    if (clipboard.isEmpty) return;
    final targetFolder = widget.crumbs.isNotEmpty
        ? widget.crumbs.last.$2
        : widget.pathLabel;
    final items = List<RemoteItem>.of(clipboard.remoteItems);
    final localItems = List.of(clipboard.entries);
    final wasCut = clipboard.isCut;
    final sourceLocation = clipboard.remoteLocation;
    if (items.isNotEmpty) {
      _lastSourcePath = _parentRemotePath(items.first.remotePath);
    }
    var totalFiles = 0;
    var totalBytes = 0;
    for (final entry in localItems) {
      final size = await const FileService().estimate([entry.path]);
      totalFiles += size.files;
      totalBytes += size.bytes;
    }
    if (sourceLocation != null) {
      for (final item in items) {
        final size = await RemoteTransferService.measureRemote(
          sourceLocation,
          item,
        );
        totalFiles += size.files;
        totalBytes += size.bytes;
      }
    }
    if (!mounted) return;
    late final TransferResult result;
    try {
      result = await showTransferProgress(
        context,
        title: wasCut ? 'Taşınıyor' : 'Kopyalanıyor',
        action: (onProgress, token) async {
          var filesDone = 0;
          var bytesDone = 0;
          var completed = 0;
          for (final entry in localItems) {
            final destinationPath = await _availableRemotePath(
              targetFolder,
              entry.name,
            );
            final copied = await RemoteTransferService.copyLocalToRemote(
              sourcePath: entry.path,
              destination: widget.location,
              destinationPath: destinationPath,
              move: wasCut,
              cancelToken: token,
              onProgress: (p) => onProgress(
                TransferProgress(
                  phase: p.phase,
                  doneFiles: filesDone + p.doneFiles,
                  totalFiles: totalFiles,
                  doneBytes: bytesDone + p.doneBytes,
                  totalBytes: totalBytes,
                  currentPath: p.currentPath,
                ),
              ),
            );
            filesDone += copied.files;
            bytesDone += copied.bytes;
            completed++;
          }
          for (final item in items) {
            final sourceParent = _parentRemotePath(item.remotePath);
            final normalizedSourceParent = sourceParent
                .replaceAll('\\', '/')
                .toLowerCase();
            final normalizedTarget = targetFolder
                .replaceAll('\\', '/')
                .toLowerCase();
            if (normalizedSourceParent == normalizedTarget) continue;
            final sourcePath = item.remotePath
                .replaceAll('\\', '/')
                .toLowerCase();
            if (item.isDir &&
                (normalizedTarget == sourcePath ||
                    normalizedTarget.startsWith('$sourcePath/'))) {
              throw StateError(
                'Klasör kendi içine kopyalanamaz veya taşınamaz.',
              );
            }
            final destinationPath = await _availableRemotePath(
              targetFolder,
              item.name,
            );
            final copied = await RemoteTransferService.copyRemoteToRemote(
              source: sourceLocation!,
              item: item,
              destination: widget.location,
              destinationPath: destinationPath,
              move: wasCut,
              cancelToken: token,
              onProgress: (p) => onProgress(
                TransferProgress(
                  phase: p.phase,
                  doneFiles: filesDone + p.doneFiles,
                  totalFiles: totalFiles,
                  doneBytes: bytesDone + p.doneBytes,
                  totalBytes: totalBytes,
                  currentPath: p.currentPath,
                ),
              ),
            );
            filesDone += copied.files;
            bytesDone += copied.bytes;
            completed++;
          }
          return TransferResult(
            files: completed,
            bytes: bytesDone,
            cancelled: false,
          );
        },
      );
    } on TransferCancelled {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('İşlem iptal edildi.')));
      }
      await widget.onRefresh();
      return;
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Yapıştırılamadı: $error')));
      }
      await widget.onRefresh();
      return;
    }
    await widget.onRefresh();
    if (!mounted) return;
    setState(() {
      if (wasCut) {
        clipboard.clear();
      } else {
        _hasPastedCopy = true;
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${result.files} öğe ${wasCut ? 'taşındı' : 'kopyalandı'}.',
        ),
        action: _lastSourcePath == null
            ? null
            : SnackBarAction(
                label: 'Kaynağa dön',
                onPressed: () => widget.onCrumb(_lastSourcePath!),
              ),
      ),
    );
  }

  Future<void> _downloadFolder(RemoteItem folder) async {
    final root = Directory(
      '${RemoteDownload.targetDir().path}${Platform.pathSeparator}${RemoteDownload.sanitizeFileName(folder.name)}',
    );
    try {
      await root.create(recursive: true);
      var count = 0;
      Future<void> copy(RemoteItem dir, Directory target, int depth) async {
        if (depth > 32) throw StateError('Klasör derinliği sınırı aşıldı');
        final children = await widget.listDirectory!(dir.remotePath);
        for (final child in children) {
          final safe = RemoteDownload.sanitizeFileName(child.name);
          if (child.isDir) {
            final sub = Directory(
              '${target.path}${Platform.pathSeparator}$safe',
            );
            await sub.create(recursive: true);
            await copy(child, sub, depth + 1);
          } else {
            await widget.download(
              child,
              RemoteDownload.uniqueTarget(target, safe),
            );
            count++;
          }
        }
      }

      await copy(folder, root, 0);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$count dosya indirildi: ${root.path}')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Klasör indirilemedi: $e')));
      }
    }
  }

  Widget _selectionActionBar(ThemeData theme) => Material(
    color: theme.colorScheme.surfaceContainer,
    elevation: 8,
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${_selected.length} öğe seçildi',
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                TextButton.icon(
                  onPressed: () => setState(() {
                    final visiblePaths = _visible.map((e) => e.remotePath);
                    if (_allVisibleSelected) {
                      _selected.removeAll(visiblePaths);
                    } else {
                      _selected.addAll(visiblePaths);
                    }
                  }),
                  icon: Icon(
                    _allVisibleSelected
                        ? Icons.deselect_rounded
                        : Icons.select_all_rounded,
                  ),
                  label: Text(
                    _allVisibleSelected ? 'Seçimi kaldır' : 'Tümünü seç',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  if (widget.onCopyToPath != null)
                    TextButton.icon(
                      onPressed: () => _queueSelectedRemoteItems(cut: false),
                      icon: const Icon(Icons.copy_rounded),
                      label: const Text('Kopyala'),
                    ),
                  if (widget.onMoveToPath != null)
                    TextButton.icon(
                      onPressed: () => _queueSelectedRemoteItems(cut: true),
                      icon: const Icon(Icons.drive_file_move_rounded),
                      label: const Text('Taşı'),
                    ),
                  TextButton.icon(
                    onPressed: _downloadSelected,
                    icon: const Icon(Icons.download_rounded),
                    label: const Text('İndir'),
                  ),
                  if (widget.onDelete != null)
                    TextButton.icon(
                      onPressed: _deleteSelected,
                      icon: const Icon(Icons.delete_outline_rounded),
                      label: const Text('Sil'),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _clipboardActionBar(ThemeData theme) => Material(
    color: theme.colorScheme.secondaryContainer,
    elevation: 8,
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
        child: Row(
          children: [
            Icon(
              _clipboardIsCut
                  ? Icons.drive_file_move_rounded
                  : Icons.copy_rounded,
              color: theme.colorScheme.onSecondaryContainer,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _hasPastedCopy && !_clipboardIsCut
                    ? '$_clipboardCount öğe kopyalandı'
                    : '$_clipboardCount öğe ${_clipboardIsCut ? 'taşınmaya' : 'kopyalanmaya'} hazır',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSecondaryContainer,
                ),
              ),
            ),
            FilledButton.icon(
              onPressed: _operationBusy
                  ? null
                  : () => _perform(_pasteRemoteItems),
              icon: const Icon(Icons.content_paste_rounded),
              label: Text(
                _hasPastedCopy && !_clipboardIsCut
                    ? 'Tekrar yapıştır'
                    : 'Yapıştır',
              ),
            ),
            IconButton(
              tooltip: 'Panoyu temizle',
              onPressed: () => setState(() {
                ClipboardManager.instance.clear();
                _hasPastedCopy = false;
              }),
              icon: const Icon(Icons.close_rounded),
            ),
          ],
        ),
      ),
    ),
  );

  List<FileSystemEntity> get _localEntries {
    try {
      return _localDirectory.listSync(followLinks: false)..sort((a, b) {
        if (a is Directory && b is! Directory) return -1;
        if (a is! Directory && b is Directory) return 1;
        return a.path.toLowerCase().compareTo(b.path.toLowerCase());
      });
    } catch (_) {
      return [];
    }
  }

  Widget _localPane(ThemeData theme) => Column(
    children: [
      ListTile(
        leading: const Icon(Icons.phone_android),
        title: const Text('Bu cihaz'),
        subtitle: Text(
          _localDirectory.path,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: IconButton(
          tooltip: 'Yenile',
          icon: const Icon(Icons.refresh),
          onPressed: () => setState(() {}),
        ),
      ),
      if (_localDirectory.parent.path != _localDirectory.path)
        ListTile(
          dense: true,
          leading: const Icon(Icons.arrow_upward),
          title: const Text('Üst klasör'),
          onTap: () {
            setState(() => _localDirectory = _localDirectory.parent);
          },
        ),
      Expanded(
        child: ListView(
          children: [
            for (final entry in _localEntries)
              if (entry is Directory)
                ListTile(
                  leading: const Icon(Icons.folder_outlined),
                  title: Text(
                    entry.path.split(Platform.pathSeparator).last,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () {
                    setState(() => _localDirectory = entry);
                  },
                )
              else if (entry is File)
                CheckboxListTile(
                  value: _localSelected.contains(entry.path),
                  secondary: const Icon(Icons.insert_drive_file_outlined),
                  title: Text(
                    entry.path.split(Platform.pathSeparator).last,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onChanged: (v) => setState(
                    () => v == true
                        ? _localSelected.add(entry.path)
                        : _localSelected.remove(entry.path),
                  ),
                ),
          ],
        ),
      ),
      if (_localSelected.isNotEmpty)
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: FilledButton.icon(
              onPressed: widget.onUploadFile == null
                  ? null
                  : () async {
                      for (final path in _localSelected.toList()) {
                        await _perform(() => widget.onUploadFile!(File(path)));
                      }
                      if (mounted) setState(() => _localSelected.clear());
                    },
              icon: const Icon(Icons.upload),
              label: Text(
                '${_localSelected.length} dosyayı uzak klasöre yükle',
              ),
            ),
          ),
        ),
    ],
  );

  void _open(RemoteItem item) {
    if (item.isDir) {
      widget.onOpenDir(item);
      return;
    }
    if (RemotePreview.isPreviewable(item.name)) {
      _preview(item);
    } else {
      _download(item);
    }
  }

  Future<void> _showInfo(RemoteItem item) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(item.isDir ? 'Tür: Klasör' : 'Tür: Dosya'),
            if (!item.isDir) Text('Boyut: ${Formats.size(item.size)}'),
            if (item.modified != null)
              Text('Değiştirilme: ${Formats.date(item.modified!)}'),
            const SizedBox(height: 8),
            SelectableText(
              item.remotePath,
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Yer imleri ve son klasörler',
            onPressed: _showPaths,
            icon: const Icon(Icons.bookmarks_outlined),
          ),
          if (_selectionMode && _selected.isNotEmpty)
            IconButton(
              tooltip: 'Seçilenleri indir',
              onPressed: _downloadSelected,
              icon: const Icon(Icons.download_for_offline_rounded),
            ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Tamam'),
          ),
        ],
      ),
    );
  }

  Future<void> _entryMenu(RemoteItem item) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        void close() => Navigator.pop(ctx);
        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: RemoteThumb(
                    item: item,
                    locationKey: widget.locationKey,
                    fetchBytes: widget.fetchBytes != null && item.isImage
                        ? () => widget.fetchBytes!(item)
                        : null,
                  ),
                  title: Text(
                    item.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    item.isDir
                        ? 'Klasör'
                        : '${Formats.size(item.size)}'
                              '${item.modified != null ? ' • ${Formats.date(item.modified!)}' : ''}',
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.copy_rounded),
                  title: const Text('Kopyala'),
                  onTap: () {
                    close();
                    _queueRemoteItems([item], cut: false);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.drive_file_move_rounded),
                  title: const Text('Taşı'),
                  onTap: () {
                    close();
                    _queueRemoteItems([item], cut: true);
                  },
                ),
                if (item.isDir)
                  ListTile(
                    leading: Icon(
                      _bookmarks.contains(item.remotePath)
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                    ),
                    title: Text(
                      _bookmarks.contains(item.remotePath)
                          ? 'Favorilerden kaldır'
                          : 'Favorilere ekle',
                    ),
                    onTap: () {
                      close();
                      _toggleFavorite(item.remotePath);
                    },
                  ),
                if (item.isDir)
                  ListTile(
                    leading: const Icon(Icons.folder_open_rounded),
                    title: const Text('Aç'),
                    onTap: () {
                      close();
                      widget.onOpenDir(item);
                    },
                  ),
                if (item.isDir && widget.listDirectory != null)
                  ListTile(
                    leading: const Icon(Icons.folder_zip_outlined),
                    title: const Text('Klasörü İndirilenler’e indir'),
                    onTap: () {
                      close();
                      _downloadFolder(item);
                    },
                  ),
                if (!item.isDir && RemotePreview.isPreviewable(item.name))
                  ListTile(
                    leading: Icon(
                      item.isImage
                          ? Icons.image_rounded
                          : item.isVideo
                          ? Icons.play_circle_outline_rounded
                          : Icons.audiotrack_rounded,
                    ),
                    title: const Text('Önizle / Oynat'),
                    onTap: () {
                      close();
                      _preview(item);
                    },
                  ),
                if (!item.isDir &&
                    widget.editFile != null &&
                    isRemoteTextFile(item.name))
                  ListTile(
                    leading: const Icon(Icons.edit_note_rounded),
                    title: const Text('Metni düzenle'),
                    onTap: () {
                      close();
                      _perform(() => widget.editFile!(item));
                    },
                  ),
                if (!item.isDir)
                  ListTile(
                    leading: const Icon(Icons.download_rounded),
                    title: const Text('İndirilenler\'e indir'),
                    onTap: () {
                      close();
                      _download(item);
                    },
                  ),
                ListTile(
                  leading: const Icon(Icons.info_outline_rounded),
                  title: const Text('Bilgi'),
                  onTap: () {
                    close();
                    _showInfo(item);
                  },
                ),
                if (widget.onRename != null)
                  ListTile(
                    leading: const Icon(Icons.drive_file_rename_outline),
                    title: const Text('Yeniden adlandır'),
                    onTap: () {
                      close();
                      _perform(() => widget.onRename!(item));
                    },
                  ),
                if (widget.onDelete != null)
                  ListTile(
                    leading: const Icon(Icons.delete_outline),
                    title: const Text('Sil'),
                    onTap: () {
                      close();
                      _perform(() => widget.onDelete!(item));
                    },
                  ),
                if (widget.extraMenuItems != null)
                  ...widget.extraMenuItems!(ctx, item, close),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _pickSort() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheet) {
            Future<void> apply({
              RemoteSortBy? by,
              bool? desc,
              bool? foldersFirst,
              String? viewMode,
            }) async {
              setSheet(() {
                if (by != null) _prefs.sortBy = by;
                if (desc != null) _prefs.sortDesc = desc;
                if (foldersFirst != null) _prefs.foldersFirst = foldersFirst;
                if (viewMode != null) _prefs.viewMode = viewMode;
              });
              setState(() {});
              await _prefs.save();
            }

            Widget sortTile(RemoteSortBy by, String label, IconData icon) {
              final selected = _prefs.sortBy == by;
              return ListTile(
                leading: Icon(icon),
                title: Text(label),
                trailing: selected
                    ? Icon(
                        _prefs.sortDesc
                            ? Icons.arrow_downward_rounded
                            : Icons.arrow_upward_rounded,
                        color: Theme.of(context).colorScheme.primary,
                      )
                    : null,
                selected: selected,
                onTap: () {
                  if (selected) {
                    apply(desc: !_prefs.sortDesc);
                  } else {
                    apply(by: by, desc: false);
                  }
                },
              );
            }

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                      child: Text(
                        'Sıralama ve görünüm',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    sortTile(
                      RemoteSortBy.name,
                      'Ada göre',
                      Icons.sort_by_alpha_rounded,
                    ),
                    sortTile(
                      RemoteSortBy.date,
                      'Değiştirilme tarihine göre',
                      Icons.schedule_rounded,
                    ),
                    sortTile(
                      RemoteSortBy.size,
                      'Boyuta göre',
                      Icons.data_usage_rounded,
                    ),
                    sortTile(
                      RemoteSortBy.type,
                      'Türe göre',
                      Icons.category_rounded,
                    ),
                    const Divider(),
                    SwitchListTile(
                      secondary: const Icon(Icons.folder_rounded),
                      title: const Text('Klasörler önce'),
                      value: _prefs.foldersFirst,
                      onChanged: (v) => apply(foldersFirst: v),
                    ),
                    SwitchListTile(
                      secondary: Icon(
                        _prefs.sortDesc
                            ? Icons.arrow_downward_rounded
                            : Icons.arrow_upward_rounded,
                      ),
                      title: Text(_prefs.sortDesc ? 'Azalan' : 'Artan'),
                      value: _prefs.sortDesc,
                      onChanged: (v) => apply(desc: v),
                    ),
                    const Divider(),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                      child: Text(
                        'Görünüm',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(
                            value: 'list',
                            icon: Icon(Icons.view_list_rounded),
                            label: Text('Liste'),
                          ),
                          ButtonSegment(
                            value: 'grid',
                            icon: Icon(Icons.grid_view_rounded),
                            label: Text('Izgara'),
                          ),
                        ],
                        selected: {_prefs.viewMode},
                        onSelectionChanged: (s) => apply(viewMode: s.first),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tv = TvUi.enabled(context);
    final visible = _visible;

    return PopScope<Object?>(
      canPop: !widget.canGoUp,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && widget.canGoUp) widget.onGoUp();
      },
      child: Scaffold(
        appBar: AppBar(
          title: _selectionMode && _selected.isNotEmpty
              ? Text('${_selected.length} seçildi')
              : _searchActive
              ? TextField(
                  controller: _searchController,
                  autofocus: true,
                  decoration: const InputDecoration(
                    hintText: 'Bu klasörde ara…',
                    border: InputBorder.none,
                  ),
                  onChanged: (v) => setState(() => _query = v),
                )
              : Text(widget.title),
          actions: [
            if (!_selectionMode) ...[
              if (widget.onCreateDirectory != null)
                IconButton(
                  tooltip: 'Yeni klasör',
                  onPressed: () => _perform(widget.onCreateDirectory!),
                  icon: const Icon(Icons.create_new_folder_outlined),
                ),
              if (widget.onUpload != null)
                IconButton(
                  tooltip: 'Dosya yükle',
                  onPressed: () => _perform(widget.onUpload!),
                  icon: const Icon(Icons.upload_file_rounded),
                ),
              IconButton(
                icon: Icon(
                  _searchActive ? Icons.close_rounded : Icons.search_rounded,
                ),
                tooltip: _searchActive ? 'Aramayı kapat' : 'Ara',
                onPressed: () {
                  setState(() {
                    _searchActive = !_searchActive;
                    if (!_searchActive) {
                      _searchController.clear();
                      _query = '';
                    }
                  });
                },
              ),
              IconButton(
                icon: const Icon(Icons.sort_rounded),
                tooltip: 'Sırala / Görünüm',
                onPressed: _pickSort,
              ),
              IconButton(
                icon: Icon(
                  _prefs.isGrid
                      ? Icons.view_list_rounded
                      : Icons.grid_view_rounded,
                ),
                tooltip: _prefs.isGrid ? 'Liste görünümü' : 'Izgara görünümü',
                onPressed: () async {
                  setState(() => _prefs.toggleViewMode());
                  await _prefs.save();
                },
              ),
              ...widget.extraActions,
              IconButton(
                icon: const Icon(Icons.refresh_rounded),
                tooltip: 'Yenile',
                onPressed: widget.loading ? null : widget.onRefresh,
              ),
            ],
            IconButton(
              tooltip: _selectionMode ? 'Seçimi kapat' : 'Seç',
              icon: Icon(
                _selectionMode ? Icons.close : Icons.checklist_rounded,
              ),
              onPressed: () => setState(() {
                _selectionMode = !_selectionMode;
                _selected.clear();
              }),
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(36),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Row(
                children: [
                  Icon(widget.subtitleIcon, size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: widget.crumbs.isEmpty
                        ? Text(
                            widget.pathLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall,
                          )
                        : SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                for (var i = 0; i < widget.crumbs.length; i++)
                                  _crumb(
                                    theme,
                                    widget.crumbs[i].$1,
                                    widget.crumbs[i].$2,
                                    isRoot: i == 0,
                                  ),
                              ],
                            ),
                          ),
                  ),
                  if (!_selectionMode) ...[
                    GestureDetector(
                      onLongPress: _addCurrentPathBookmark,
                      child: IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Favoriler (basılı tut: bu klasörü ekle)',
                        onPressed: _showPaths,
                        icon: const Icon(Icons.star_border_rounded, size: 20),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Son klasörler',
                      onPressed: _showPaths,
                      icon: const Icon(Icons.history_rounded, size: 20),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        body: LayoutBuilder(
          builder: (context, constraints) {
            final remoteContent = widget.loading && widget.items.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : widget.error != null && widget.items.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.error_outline_rounded,
                            size: 48,
                            color: Colors.redAccent,
                          ),
                          const SizedBox(height: 12),
                          Text(widget.error!, textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed: widget.onRefresh,
                            child: const Text('Tekrar dene'),
                          ),
                          if (widget.canGoUp) ...[
                            const SizedBox(height: 8),
                            TextButton(
                              onPressed: widget.onGoUp,
                              child: const Text('Üst klasöre dön'),
                            ),
                          ],
                        ],
                      ),
                    ),
                  )
                : Stack(
                    children: [
                      RefreshIndicator(
                        onRefresh: widget.onRefresh,
                        child: visible.isEmpty
                            ? ListView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                children: [
                                  if (widget.canGoUp)
                                    ListTile(
                                      leading: const Icon(
                                        Icons.drive_folder_upload_rounded,
                                      ),
                                      title: const Text('Üst klasör'),
                                      onTap: widget.onGoUp,
                                    ),
                                  const SizedBox(height: 80),
                                  Center(
                                    child: Text(
                                      _query.isEmpty
                                          ? 'Bu dizin boş'
                                          : 'Sonuç bulunamadı',
                                    ),
                                  ),
                                ],
                              )
                            : _prefs.isGrid && !tv
                            ? _buildGrid(theme, visible)
                            : _buildList(theme, visible),
                      ),
                      if ((widget.loading || _operationBusy) &&
                          widget.items.isNotEmpty)
                        const Positioned(
                          top: 0,
                          left: 0,
                          right: 0,
                          child: LinearProgressIndicator(minHeight: 2),
                        ),
                    ],
                  );
            // TV kumandasında F tarzı tek, tam genişlikli liste daha kolay taranır.
            if (tv || constraints.maxWidth < 900) return remoteContent;
            return Row(
              children: [
                SizedBox(
                  width: constraints.maxWidth * 0.34,
                  child: _localPane(theme),
                ),
                const VerticalDivider(width: 1),
                Expanded(child: remoteContent),
              ],
            );
          },
        ),
        bottomNavigationBar: _selectionMode && _selected.isNotEmpty
            ? _selectionActionBar(theme)
            : !ClipboardManager.instance.isEmpty && !_selectionMode
            ? _clipboardActionBar(theme)
            : null,
      ),
    );
  }

  Widget _crumb(
    ThemeData theme,
    String label,
    String path, {
    bool isRoot = false,
  }) {
    final isLast = widget.crumbs.isNotEmpty && widget.crumbs.last.$2 == path;
    return InkWell(
      onTap: () => widget.onCrumb(path),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Text(
          isRoot && (label.isEmpty || label == '/') ? '/' : label,
          style: TextStyle(
            fontWeight: isLast ? FontWeight.bold : FontWeight.normal,
            color: isLast
                ? theme.colorScheme.primary
                : theme.colorScheme.outline,
          ),
        ),
      ),
    );
  }

  Widget _buildList(ThemeData theme, List<RemoteItem> visible) {
    final tv = TvUi.enabled(context);
    final showUp = widget.canGoUp;
    return ListView.builder(
      itemCount: visible.length + (showUp ? 1 : 0),
      itemBuilder: (context, index) {
        if (showUp && index == 0) {
          return TvFocusable(
            autofocus: tv && visible.isEmpty,
            onActivate: widget.onGoUp,
            child: ListTile(
              leading: const Icon(Icons.drive_folder_upload_rounded),
              title: const Text('Üst klasör'),
              onTap: widget.onGoUp,
            ),
          );
        }
        final e = visible[showUp ? index - 1 : index];
        return TvFocusable(
          autofocus: tv && index == (showUp ? 1 : 0) && !_selectionMode,
          scale: 1.015,
          onActivate: () => _selectionMode
              ? setState(() {
                  _selected.contains(e.remotePath)
                      ? _selected.remove(e.remotePath)
                      : _selected.add(e.remotePath);
                })
              : _open(e),
          child: ListTile(
            minTileHeight: tv ? 78 : null,
            contentPadding: EdgeInsets.symmetric(
              horizontal: tv ? 22 : 16,
              vertical: tv ? 6 : 0,
            ),
            leading: _selectionMode
                ? Checkbox(
                    value: _selected.contains(e.remotePath),
                    onChanged: (v) => setState(() {
                      v == true
                          ? _selected.add(e.remotePath)
                          : _selected.remove(e.remotePath);
                    }),
                  )
                : RemoteThumb(
                    item: e,
                    locationKey: widget.locationKey,
                    fetchBytes: widget.fetchBytes != null && e.isImage
                        ? () => widget.fetchBytes!(e)
                        : null,
                  ),
            title: Text(
              e.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: tv ? theme.textTheme.titleMedium : null,
            ),
            subtitle: Text(
              e.isDir ? 'Klasör' : Formats.size(e.size),
              style: tv ? theme.textTheme.bodyMedium : null,
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (e.modified != null)
                  Text(
                    Formats.date(e.modified!),
                    style: theme.textTheme.bodySmall,
                  ),
                IconButton(
                  icon: const Icon(Icons.more_vert_rounded),
                  onPressed: () => _entryMenu(e),
                ),
              ],
            ),
            onTap: () => _selectionMode
                ? setState(() {
                    _selected.contains(e.remotePath)
                        ? _selected.remove(e.remotePath)
                        : _selected.add(e.remotePath);
                  })
                : _open(e),
            onLongPress: () => e.isDir && !_selectionMode
                ? _entryMenu(e)
                : setState(() {
                    _selectionMode = true;
                    _selected.add(e.remotePath);
                  }),
          ),
        );
      },
    );
  }

  Widget _buildGrid(ThemeData theme, List<RemoteItem> visible) {
    final showUp = widget.canGoUp;
    return GridView.builder(
      padding: const EdgeInsets.all(12),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 0.78,
      ),
      itemCount: visible.length + (showUp ? 1 : 0),
      itemBuilder: (context, index) {
        if (showUp && index == 0) {
          return InkWell(
            onTap: widget.onGoUp,
            borderRadius: BorderRadius.circular(12),
            child: Column(
              children: [
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Center(
                      child: Icon(Icons.drive_folder_upload_rounded, size: 40),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Üst klasör',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          );
        }
        final e = visible[showUp ? index - 1 : index];
        return InkWell(
          onTap: () => _selectionMode
              ? setState(() {
                  _selected.contains(e.remotePath)
                      ? _selected.remove(e.remotePath)
                      : _selected.add(e.remotePath);
                })
              : _open(e),
          onLongPress: () => e.isDir && !_selectionMode
              ? _entryMenu(e)
              : setState(() {
                  _selectionMode = true;
                  _selected.add(e.remotePath);
                }),
          borderRadius: BorderRadius.circular(12),
          child: Column(
            children: [
              Expanded(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: RemoteThumb(
                        item: e,
                        locationKey: widget.locationKey,
                        fill: true,
                        fetchBytes: widget.fetchBytes != null && e.isImage
                            ? () => widget.fetchBytes!(e)
                            : null,
                      ),
                    ),
                    if (_selectionMode)
                      Positioned(
                        top: 4,
                        right: 4,
                        child: Icon(
                          _selected.contains(e.remotePath)
                              ? Icons.check_circle
                              : Icons.radio_button_unchecked,
                          color: _selected.contains(e.remotePath)
                              ? theme.colorScheme.primary
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Text(
                e.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        );
      },
    );
  }
}
