import 'package:flutter/foundation.dart';

import '../models/file_entry.dart';
import '../models/remote_item.dart';
import 'remote_service.dart';

/// Kopyala/taşı işlemleri için uygulama genelinde tek örnek pano.
class ClipboardManager extends ChangeNotifier {
  ClipboardManager._();

  static final ClipboardManager instance = ClipboardManager._();

  List<FileEntry> _entries = [];
  RemoteLocation? _remoteLocation;
  List<RemoteItem> _remoteItems = [];
  bool _isCut = false;

  List<FileEntry> get entries => List.unmodifiable(_entries);
  RemoteLocation? get remoteLocation => _remoteLocation;
  List<RemoteItem> get remoteItems => List.unmodifiable(_remoteItems);
  bool get hasLocalItems => _entries.isNotEmpty;
  bool get hasRemoteItems => _remoteItems.isNotEmpty && _remoteLocation != null;
  bool get isCut => _isCut;
  bool get isEmpty => _entries.isEmpty && _remoteItems.isEmpty;

  void copy(List<FileEntry> entries) {
    _entries = List.of(entries);
    _remoteItems = [];
    _remoteLocation = null;
    _isCut = false;
    notifyListeners();
  }

  void cut(List<FileEntry> entries) {
    _entries = List.of(entries);
    _remoteItems = [];
    _remoteLocation = null;
    _isCut = true;
    notifyListeners();
  }

  void copyRemote(RemoteLocation location, List<RemoteItem> items) {
    _entries = [];
    _remoteLocation = location;
    _remoteItems = List.of(items);
    _isCut = false;
    notifyListeners();
  }

  void cutRemote(RemoteLocation location, List<RemoteItem> items) {
    _entries = [];
    _remoteLocation = location;
    _remoteItems = List.of(items);
    _isCut = true;
    notifyListeners();
  }

  void clear() {
    _entries = [];
    _remoteItems = [];
    _remoteLocation = null;
    _isCut = false;
    notifyListeners();
  }
}
