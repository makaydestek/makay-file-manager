import 'dart:io';

import 'package:flutter/material.dart';

import '../models/remote_item.dart';
import '../services/remote_service.dart';
import '../services/remote_transfer_service.dart';
import '../services/smb_client.dart';
import '../services/smb_media_stream.dart';
import '../services/local_file_picker.dart';
import '../services/remote_text_editor.dart';
import 'remote/remote_browse_scaffold.dart';

/// SMB paylaşımında gezinme (ortak F-FM tarzı uzak tarayıcı).
class SmbBrowseScreen extends StatefulWidget {
  const SmbBrowseScreen({super.key, required this.location});

  final RemoteLocation location;

  @override
  State<SmbBrowseScreen> createState() => _SmbBrowseScreenState();
}

class _SmbBrowseScreenState extends State<SmbBrowseScreen> {
  SmbClient? _client;
  String _path = '';
  List<RemoteItem> _items = [];
  bool _loading = true;
  bool _busy = false;
  String? _error;

  String get _locationKey => widget.location.secretKey;

  String get _displayPath =>
      '\\\\${widget.location.host}\\'
      '${widget.location.share.isEmpty ? 'C\$' : widget.location.share}'
      '${_path.isEmpty ? '' : '\\$_path'}';

  List<(String, String)> get _crumbs {
    final share = widget.location.share.isEmpty ? 'C\$' : widget.location.share;
    final out = <(String, String)>[(share, '')];
    if (_path.isEmpty) return out;
    final segments = _path.split(r'\').where((s) => s.isNotEmpty).toList();
    for (var i = 0; i < segments.length; i++) {
      out.add((segments[i], segments.sublist(0, i + 1).join(r'\')));
    }
    return out;
  }

  @override
  void initState() {
    super.initState();
    _path = widget.location.startPath;
    _connect();
  }

  @override
  void dispose() {
    _client?.close();
    super.dispose();
  }

  String _join(String name) => _path.isEmpty ? name : '$_path\\$name';

  Future<void> _connect() async {
    setState(() {
      _loading = true;
      _error = null;
      _items = [];
    });
    try {
      _client ??= await SmbClient.connect(widget.location);
      final entries = await _client!.list(_path);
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
    } on SmbException catch (e) {
      // Oturum koptuysa bir kez yeniden bağlan (photo gibi büyük klasörler).
      try {
        _client?.destroy();
        _client = await SmbClient.connect(widget.location);
        final entries = await _client!.list(_path);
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
      } catch (_) {
        if (!mounted) return;
        setState(() => _error = e.message);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Bağlantı/liste hatası: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _openDir(RemoteItem item) {
    setState(() => _path = item.remotePath);
    _connect();
  }

  void _goUp() {
    if (_path.isEmpty) return;
    final idx = _path.lastIndexOf(r'\');
    setState(() => _path = idx < 0 ? '' : _path.substring(0, idx));
    _connect();
  }

  Future<void> _mkdir() async {
    final name = await _askText('Yeni klasör', 'Klasör adı');
    if (name == null || name.trim().isEmpty || _client == null) return;
    final remote = _join(name.trim());
    setState(() => _busy = true);
    try {
      await _client!.mkdir(remote);
      if (mounted) await _connect();
    } on SmbException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _upload() async {
    final picked = await pickLocalFile(context);
    if (picked == null || _client == null) return;
    await _uploadFile(picked);
  }

  Future<void> _uploadFile(File picked) async {
    _client ??= await SmbClient.connect(widget.location);
    final name = picked.path.split(Platform.pathSeparator).last;
    final remote = _join(name);
    setState(() => _busy = true);
    try {
      await _client!.upload(remote, picked);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Yüklendi: $name')));
      await _connect();
    } on SmbException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Yükleme hatası: $e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editRemote(RemoteItem item) async => editRemoteText(
    context,
    item,
    download: (f) => _client!.download(item.remotePath, f),
    upload: (f) async {
      await _client!.upload(item.remotePath, f);
      await _connect();
    },
  );

  Future<void> _rename(RemoteItem item) async {
    final neu = await _askText(
      'Yeniden adlandır',
      'Yeni ad',
      initial: item.name,
    );
    if (neu == null || neu.trim().isEmpty || neu.trim() == item.name) return;
    final to = _path.isEmpty ? neu.trim() : '$_path\\${neu.trim()}';
    setState(() => _busy = true);
    try {
      await _client!.rename(item.remotePath, to);
      if (mounted) await _connect();
    } on SmbException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(RemoteItem item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sil'),
        content: Text('"${item.name}" kalıcı olarak silinsin mi?'),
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
    );
    if (ok != true || _client == null) return;
    setState(() => _busy = true);
    try {
      await RemoteTransferService.deleteRemoteItem(widget.location, item);
      if (mounted) await _connect();
    } on SmbException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<List<RemoteItem>> _listRemote(String path) async {
    _client ??= await SmbClient.connect(widget.location);
    final rows = await _client!.list(path);
    String join(String n) => path.isEmpty ? n : '$path\\$n';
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

  Future<String?> _askText(String title, String label, {String? initial}) {
    final c = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: c,
          autofocus: true,
          decoration: InputDecoration(
            labelText: label,
            border: const OutlineInputBorder(),
          ),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, c.text),
            child: const Text('Tamam'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        RemoteBrowseScaffold(
          title: '${widget.location.name} (SMB)',
          subtitleIcon: Icons.folder_shared_rounded,
          pathLabel: _displayPath,
          crumbs: _crumbs,
          canGoUp: _path.isNotEmpty,
          locationKey: _locationKey,
          location: widget.location,
          items: _items,
          loading: _loading,
          error: _error,
          onRefresh: _connect,
          onOpenDir: _openDir,
          onGoUp: _goUp,
          onCrumb: (path) {
            setState(() => _path = path);
            _connect();
          },
          download: (item, target) =>
              _client!.download(item.remotePath, target),
          fetchBytes: (item) => _client!.downloadBytes(item.remotePath),
          openVideoDirectly: (item) async {
            _client ??= await SmbClient.connect(widget.location);
            await SmbMediaStream.open(
              context,
              client: _client!,
              item: item,
            );
          },
          onUpload: _upload,
          onUploadFile: _uploadFile,
          onCopyToPath: (item, path) async {
            _client ??= await SmbClient.connect(widget.location);
            await _client!.copyRemote(item.remotePath, path);
          },
          onCreateDirectoryAt: (path) async {
            _client ??= await SmbClient.connect(widget.location);
            await _client!.mkdir(path);
          },
          onMoveToPath: (item, path) async {
            _client ??= await SmbClient.connect(widget.location);
            await _client!.rename(item.remotePath, path);
          },
          editFile: _editRemote,
          listDirectory: _listRemote,
          onCreateDirectory: _mkdir,
          onRename: _rename,
          onDelete: _delete,
        ),
        if (_busy)
          const ModalBarrier(dismissible: false, color: Color(0x33000000)),
        if (_busy) const Center(child: CircularProgressIndicator()),
      ],
    );
  }
}
