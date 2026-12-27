import 'package:flutter/material.dart';

import 'dart:io';

import '../models/remote_item.dart';
import '../services/remote_service.dart';
import '../services/remote_transfer_service.dart';
import '../services/webdav_service.dart';
import '../services/local_file_picker.dart';
import '../services/remote_text_editor.dart';
import 'remote/remote_browse_scaffold.dart';

/// WebDAV gezinme (ortak F-FM tarzı uzak tarayıcı + ağ önizleme).
class WebDavBrowseScreen extends StatefulWidget {
  const WebDavBrowseScreen({super.key, required this.location});

  final RemoteLocation location;

  @override
  State<WebDavBrowseScreen> createState() => _WebDavBrowseScreenState();
}

class _WebDavBrowseScreenState extends State<WebDavBrowseScreen> {
  static const _service = WebDavService();

  String _path = '/';
  List<RemoteItem> _items = [];
  bool _loading = true;
  String? _error;

  CloudLocation get _cloud => CloudLocation(
    name: widget.location.name,
    provider: 'WebDAV',
    url: WebDavService.normalizeUrl(widget.location.host),
    username: widget.location.username,
    password: widget.location.password,
  );

  String get _locationKey => widget.location.secretKey;

  @override
  void initState() {
    super.initState();
    _path = widget.location.startPath.isEmpty ? '/' : widget.location.startPath;
    _load();
  }

  String _join(String name) =>
      _path.endsWith('/') ? '$_path$name' : '$_path/$name';

  List<(String, String)> get _crumbs {
    final segments = _path.split('/').where((s) => s.isNotEmpty).toList();
    final out = <(String, String)>[('/', '/')];
    for (var i = 0; i < segments.length; i++) {
      out.add((segments[i], '/${segments.sublist(0, i + 1).join('/')}'));
    }
    return out;
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _items = [];
    });
    try {
      final entries = await _service.list(_cloud, path: _path);
      if (!mounted) return;
      setState(() {
        _items = [
          for (final e in entries)
            RemoteItem(
              name: e.name,
              remotePath: _join(e.name),
              isDir: e.isDir,
              size: e.size,
              modified: e.modified,
            ),
        ];
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Liste alınamadı: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _openDir(RemoteItem item) {
    setState(() => _path = item.remotePath);
    _load();
  }

  void _goUp() {
    if (_path == '/' || _path.isEmpty) return;
    final cleaned = _path.replaceAll(RegExp(r'/+$'), '');
    final idx = cleaned.lastIndexOf('/');
    setState(() => _path = idx <= 0 ? '/' : cleaned.substring(0, idx));
    _load();
  }

  Future<void> _upload() async {
    final f = await pickLocalFile(context);
    if (f == null) return;
    await _uploadFile(f);
  }

  Future<void> _uploadFile(File f) async {
    await _service.upload(_cloud, _join(f.uri.pathSegments.last), f);
    await _load();
  }

  Future<void> _editRemote(RemoteItem item) async => editRemoteText(
    context,
    item,
    download: (f) => _service.download(_cloud, item.remotePath, f),
    upload: (f) async {
      await _service.upload(_cloud, item.remotePath, f);
      await _load();
    },
  );

  Future<void> _mkdir() async {
    final n = await askRemoteName(context, 'Yeni uzak klasör');
    if (n == null || n.isEmpty) return;
    await _service.createDirectory(_cloud, _join(n));
    await _load();
  }

  Future<void> _rename(RemoteItem e) async {
    final n = await askRemoteName(context, 'Yeniden adlandır', initial: e.name);
    if (n == null || n.isEmpty || n == e.name) return;
    await _service.rename(_cloud, e.remotePath, _join(n));
    await _load();
  }

  Future<void> _delete(RemoteItem e) async {
    if (!await confirmRemoteDelete(context, e.name)) return;
    await RemoteTransferService.deleteRemoteItem(widget.location, e);
    await _load();
  }

  Future<List<RemoteItem>> _listRemote(String path) async {
    final rows = await _service.list(_cloud, path: path);
    String join(String n) => path.endsWith('/') ? '$path$n' : '$path/$n';
    return [
      for (final e in rows)
        RemoteItem(
          name: e.name,
          remotePath: join(e.name),
          isDir: e.isDir,
          size: e.size,
          modified: e.modified,
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return RemoteBrowseScaffold(
      title: '${widget.location.name} (WebDAV)',
      subtitleIcon: Icons.cloud_rounded,
      pathLabel: _path,
      crumbs: _crumbs,
      canGoUp: _path != '/' && _path.isNotEmpty,
      locationKey: _locationKey,
      location: widget.location,
      items: _items,
      loading: _loading,
      error: _error,
      onRefresh: _load,
      onOpenDir: _openDir,
      onGoUp: _goUp,
      onCrumb: (path) {
        setState(() => _path = path);
        _load();
      },
      download: (item, target) =>
          _service.download(_cloud, item.remotePath, target),
      fetchBytes: (item) => _service.downloadBytes(_cloud, item.remotePath),
      networkUrlFor: (item) =>
          item.isDir ? null : WebDavService.fileUri(_cloud, item.remotePath),
      httpHeaders: WebDavService.authHeaders(_cloud),
      onUpload: _upload,
      onUploadFile: _uploadFile,
      onCopyToPath: (item, path) =>
          _service.copy(_cloud, item.remotePath, path),
      onCreateDirectoryAt: (path) => _service.createDirectory(_cloud, path),
      onMoveToPath: (item, path) =>
          _service.rename(_cloud, item.remotePath, path),
      editFile: _editRemote,
      listDirectory: _listRemote,
      onCreateDirectory: _mkdir,
      onRename: _rename,
      onDelete: _delete,
    );
  }
}
