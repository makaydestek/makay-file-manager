import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../services/file_service.dart';
import '../services/media_service.dart';
import '../services/platform_service.dart';
import '../utils/debug_log.dart';
import '../widgets/app_drawer.dart';
import '../widgets/tv_focusable.dart';
import 'album_screen.dart';
import 'common/folder_actions.dart';

/// Kategori ekranı: albüm ızgarası (Görüntüler/Videolar) veya listesi (Ses).
///
/// Referans uygulamadaki "Görüntüler" ve "Videolar" ekranlarının karşılığı.
/// AppBar: Ara / Sırala / Izgara-Liste / ⋮ (F Dosya Yöneticisi tarzı).
class MediaCategoryScreen extends StatefulWidget {
  const MediaCategoryScreen({
    super.key,
    required this.categoryId,
    required this.title,
  });

  final String categoryId; // images / videos / audio
  final String title;

  @override
  State<MediaCategoryScreen> createState() => _MediaCategoryScreenState();
}

enum _AlbumSort {
  nameAsc('Ada göre (A → Z)'),
  nameDesc('Ada göre (Z → A)'),
  countDesc('Adet (Çok → Az)'),
  countAsc('Adet (Az → Çok)');

  const _AlbumSort(this.label);
  final String label;
}

class _MediaCategoryScreenState extends State<MediaCategoryScreen> {
  static const _service = MediaService();

  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final _searchController = TextEditingController();

  List<MediaAlbum>? _albums;
  bool _denied = false;
  bool _searchActive = false;
  String _query = '';
  _AlbumSort _sort = _AlbumSort.nameAsc;
  /// Görüntü/video varsayılanı ızgara; ses her zaman liste.
  late bool _grid = widget.categoryId != 'audio';

  /// Albüm → gerçek klasör yolu çözümleri ("Tüm Dosyalar" vb. dahil).
  ///
  /// Dosya işlemleri (taşı/kopyala/yeniden adlandır/sil/sıkıştır) ve "Klasörde
  /// aç" için gerekir; photo_manager albüm kimliğinden çözülür. Çözülemeyen
  /// (yalnız medya kütüphanesinde olan) albümlerde menü dosya işlemlerini
  /// gizler ve "Özellikler" galeri bilgilerini gösterir.
  final Map<String, Future<String?>> _albumPaths = {};

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// Özelliklerdeki içerik birimi ("görüntü", "video", "ses").
  String get _itemLabel => switch (widget.categoryId) {
        'images' => 'görüntü',
        'videos' => 'video',
        'audio' => 'ses',
        _ => 'öğe',
      };

  Future<String?> _albumPath(MediaAlbum album) =>
      _albumPaths.putIfAbsent(album.id, () async {
        final relative = await MediaService.albumRelativePath(album.id);
        if (relative == null || relative.isEmpty) return null;
        return '${MediaService.storageRoot}${Platform.pathSeparator}'
            '${relative.replaceAll('/', Platform.pathSeparator)}';
      });

  /// Klasör kartı/satırına **basılı tutuldu**: F Dosya Yöneticisi tarzındaki
  /// alt menü (Quick Share, Yer İmi Ekle, Özellikler, Ayarlar + dosya
  /// işlemleri) açılır.
  Future<void> _showAlbumMenu(MediaAlbum album) async {
    final path = await _albumPath(album);
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final canTouch = path != null && await Directory(path).exists();
    if (!mounted) return;
    await showFolderMenu(
      context,
      (sheetContext) => FolderActionsSheet(
        title: album.name,
        path: canTouch ? path : null,
        itemLabel: _itemLabel,
        itemCount: album.count,
        coverBuilder: (ctx) => FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: 300,
            height: 300,
            child: _AlbumThumb(
              album: album,
              categoryId: widget.categoryId,
              size: 300,
            ),
          ),
        ),
        onOpen: canTouch ? () => _openFolder(path, album.name) : null,
        move: canTouch
            ? (ctx, target) => _runFolderOp(
                ctx,
                source: path,
                targetDir: target,
                move: true,
                verb: 'taşındı',
                name: album.name,
              )
            : null,
        copy: canTouch
            ? (ctx, target) => _runFolderOp(
                ctx,
                source: path,
                targetDir: target,
                move: false,
                verb: 'kopyalandı',
                name: album.name,
              )
            : null,
        rename: canTouch
            ? (ctx, name) async {
                try {
                  await const FileService().rename(path, name);
                  messenger.showSnackBar(
                    SnackBar(content: Text('"$name" olarak adlandırıldı')),
                  );
                } catch (e) {
                  messenger.showSnackBar(
                    SnackBar(content: Text('Yeniden adlandırılamadı: $e')),
                  );
                }
                if (mounted) _load(fresh: true);
              }
            : null,
        delete: canTouch
            ? () async {
                final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Klasörü sil'),
                        content: Text(
                          '"${album.name}" klasörü ve içindeki '
                          '${album.count} öğe kalıcı olarak silinecek. '
                          'Bu işlem geri alınamaz.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: const Text('İptal'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text('Sil'),
                          ),
                        ],
                      ),
                    ) ??
                    false;
                if (!confirmed) return;
                try {
                  await const FileService()
                      .deleteEntry(path, useRecycleBin: false);
                  messenger.showSnackBar(
                    SnackBar(content: Text('"${album.name}" silindi')),
                  );
                  MediaService.clearCache();
                } catch (e) {
                  messenger.showSnackBar(
                    SnackBar(content: Text('Silinemedi: $e')),
                  );
                }
                if (mounted) _load(fresh: true);
              }
            : null,
        // Kısayol isteği arka planda gönderilir; menü kapanırken beklemeyiz.
        pinShortcut: canTouch
            ? () {
                unawaited(
                  PlatformService.pinShortcut(path: path, label: album.name),
                );
                return true;
              }
            : null,
        compress: canTouch
            ? () => createFolderZip(context, (path)).then((_) {
                  if (mounted) _load(fresh: true);
                })
            : null,
      ),
    );
  }

  /// "Taşı… / Kopyala…" işlemi: aktarım çalışır, sonuç bildirilir ve albüm
  /// listesi (adetler, kapaklar) tazelenir.
  Future<void> _runFolderOp(
    BuildContext hostContext, {
    required String source,
    required String targetDir,
    required bool move,
    required String verb,
    required String name,
  }) async {
    final messenger = ScaffoldMessenger.of(hostContext);
    try {
      final result = move
          ? await const FileService().movePath(source, targetDir)
          : await const FileService().copyPath(source, targetDir);
      messenger.showSnackBar(SnackBar(
        content: Text(
          '"$name" klasörü $verb (${result.files} dosya)',
        ),
      ));
    } catch (e) {
      logSwallowed('kategori: klasör aktarımı', e);
      messenger.showSnackBar(SnackBar(content: Text('İşlem başarısız: $e')));
    }
    if (mounted) _load(fresh: true);
  }

  Future<void> _openFolder(String path, String title) =>
      openFolderInBrowser(context, path, title: title);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool fresh = false}) async {
    final allowed = await _service.ensurePermission();
    if (!allowed) {
      if (mounted) setState(() => _denied = true);
      return;
    }
    // Aşağı kaydırmada önbellekler tazelenir: MediaStore'a sonradan eklenen
    // dosyalar, değişen adetler ve "Tüm Dosyalar" adı böylece yansır.
    // Albümden dönüldüğünde önbellek korunur (silme işleminde servis kendi
    // kayıtlarını zaten temizler) — liste taraması tekrarlanmaz.
    if (fresh) MediaService.clearCache();
    final albums = await _service.albums(widget.categoryId);
    if (!mounted) return;
    setState(() => _albums = albums);
  }

  List<MediaAlbum> get _visible {
    var list = List<MediaAlbum>.of(_albums ?? const []);
    final q = _query.trim().toLowerCase();
    if (q.isNotEmpty) {
      list = list.where((a) => a.name.toLowerCase().contains(q)).toList();
    }
    switch (_sort) {
      case _AlbumSort.nameAsc:
        list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      case _AlbumSort.nameDesc:
        list.sort((a, b) => b.name.toLowerCase().compareTo(a.name.toLowerCase()));
      case _AlbumSort.countDesc:
        list.sort((a, b) => b.count.compareTo(a.count));
      case _AlbumSort.countAsc:
        list.sort((a, b) => a.count.compareTo(b.count));
    }
    return list;
  }

  void _pickSort() {
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final mode in _AlbumSort.values)
              ListTile(
                title: Text(mode.label),
                trailing: _sort == mode
                    ? Icon(Icons.check_rounded,
                        color: Theme.of(context).colorScheme.primary)
                    : null,
                onTap: () {
                  Navigator.pop(context);
                  setState(() => _sort = mode);
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final albums = _albums;
    return Scaffold(
      key: _scaffoldKey,
      drawer: const AppDrawer(),
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.menu_rounded),
          tooltip: 'Menü',
          onPressed: () => _scaffoldKey.currentState?.openDrawer(),
        ),
        title: _searchActive
            ? TextField(
                controller: _searchController,
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Albüm ara…',
                  border: InputBorder.none,
                ),
                onChanged: (v) => setState(() => _query = v),
              )
            : Text(widget.title),
        actions: [
          IconButton(
            icon: Icon(_searchActive ? Icons.close_rounded : Icons.search),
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
            tooltip: 'Sırala',
            onPressed: _pickSort,
          ),
          if (widget.categoryId != 'audio')
            IconButton(
              icon: Icon(
                _grid ? Icons.view_list_rounded : Icons.grid_view_rounded,
              ),
              tooltip: _grid ? 'Liste görünümü' : 'Izgara görünümü',
              onPressed: () => setState(() => _grid = !_grid),
            ),
          PopupMenuButton<String>(
            tooltip: 'Diğer',
            onSelected: (value) {
              switch (value) {
                case 'refresh':
                  _load(fresh: true);
                case 'settings':
                  Navigator.of(context).pushNamed('/settings');
                case 'home':
                  Navigator.of(context).popUntil((r) => r.isFirst);
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'refresh', child: Text('Yenile')),
              PopupMenuItem(value: 'settings', child: Text('Ayarlar')),
              PopupMenuItem(value: 'home', child: Text('Ana ekran')),
            ],
          ),
        ],
      ),
      body: _denied
          ? _PermissionBody(onRetry: () {
              setState(() => _denied = false);
              _load();
            })
          : albums == null
              ? const Center(child: CircularProgressIndicator())
              : albums.isEmpty
                  ? const Center(child: Text('Öğe bulunamadı'))
                  : RefreshIndicator(
                      // Aşağı kaydırma: önbelleklerle birlikte tam yenileme.
                      onRefresh: () => _load(fresh: true),
                      child: _visible.isEmpty
                          ? ListView(
                              children: const [
                                SizedBox(height: 120),
                                Center(child: Text('Eşleşen albüm yok')),
                              ],
                            )
                          : _grid
                              ? _albumGrid()
                              : _audioList(),
                    ),
    );
  }

  /// Liste görünümü (ses varsayılanı; görüntü/videoda da kullanılabilir).
  Widget _audioList() {
    final albums = _visible;
    return ListView.builder(
      itemCount: albums.length,
      itemBuilder: (context, index) {
        final album = albums[index];
        return TvFocusable(
          autofocus: index == 0,
          onActivate: () => _openAlbum(album),
          scale: 1.02,
          child: ListTile(
            leading: _AlbumThumb(
              album: album,
              categoryId: widget.categoryId,
              size: 56,
              rounded: 4,
            ),
            title: Text(album.name),
            subtitle: Text(
              '${album.count} $_itemLabel',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.outline,
                  ),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('(${album.count})'),
                // Basılı tut/tıklamayı keşfedilebilir kıl (listede uzun
                // basış alanın tamamında çalışır).
                IconButton(
                  tooltip: 'Seçenekler',
                  icon: const Icon(Icons.more_vert_rounded, size: 20),
                  onPressed: () => _showAlbumMenu(album),
                ),
              ],
            ),
            onTap: () => _openAlbum(album),
            // Basılı tut: F Dosya tarzı alt menü (Quick Share / Yer imi /
            // Özellikler / Ayarlar + dosya işlemleri).
            onLongPress: () => _showAlbumMenu(album),
          ),
        );
      },
    );
  }

  /// Görüntüler/Videolar: kare ızgara — referans "Görüntüler" ekranı.
  Widget _albumGrid() {
    final albums = _visible;
    return GridView.builder(
      padding: const EdgeInsets.all(8),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 0.78,
      ),
      itemCount: albums.length,
      itemBuilder: (context, index) {
        final album = albums[index];
        return TvFocusable(
          autofocus: index == 0,
          onActivate: () => _openAlbum(album),
          borderRadius: 8,
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => _openAlbum(album),
            // Basılı tut: F Dosya tarzı alt menü (Quick Share / Yer imi /
            // Özellikler / Ayarlar + dosya işlemleri). Uzun basış karta
            // yayılır; uzun basışta `onTap` tetiklenmez, albüm açılmaz.
            onLongPress: () => _showAlbumMenu(album),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        _AlbumThumb(
                          album: album,
                          categoryId: widget.categoryId,
                          size: 300,
                        ),
                        if (widget.categoryId == 'videos')
                          const Center(
                            child: Icon(Icons.play_circle_fill_rounded,
                                color: Colors.white70, size: 42),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${album.name} (${album.count})',
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _openAlbum(MediaAlbum album) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AlbumScreen(
          albumId: album.id,
          title: album.name,
          categoryId: widget.categoryId,
          isVideo: widget.categoryId == 'videos',
        ),
      ),
    );
    // Albümde silme/kopyalama yapılmış olabilir: adetler ve kapaklar
    // tazelensin (üstelik "Tüm Dosyalar" adı da yeniden adlandırılır).
    if (mounted) _load();
  }
}

/// Albüm küçük resmi; alınamazsa tür ikonu gösterir.
class _AlbumThumb extends StatelessWidget {
  const _AlbumThumb({
    required this.album,
    required this.categoryId,
    required this.size,
    this.rounded = 8,
  });

  final MediaAlbum album;

  /// Küçük resmin ait olduğu kategori (karışık albümlerde kapak da süzülür).
  final String categoryId;
  final double size;
  final double rounded;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List?>(
      future: _thumbFuture(album, categoryId),
      builder: (context, snapshot) {
        final data = snapshot.data;
        if (data != null) {
          return ClipRRect(
            borderRadius: BorderRadius.circular(rounded),
            child: Image.memory(data, fit: BoxFit.cover),
          );
        }
        final fallback = switch (categoryId) {
          'videos' => Icons.videocam_rounded,
          'audio' => Icons.audiotrack_rounded,
          _ => Icons.photo_rounded,
        };
        return Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(rounded),
          ),
          child: Icon(fallback, size: 28),
        );
      },
    );
  }

  static Future<Uint8List?> _thumbFuture(MediaAlbum album, String categoryId) {
    final cacheKey = '$categoryId|${album.id}';
    final cached = MediaService.cachedThumb(cacheKey);
    if (cached != null) return Future.value(cached);
    return () async {
      final allowed = await const MediaService().ensurePermission();
      if (!allowed) return null;
      final assets = await const MediaService()
          .assets(album.id, categoryId: categoryId, size: 1);
      if (assets.isEmpty) return null;
      final data = await const MediaService().thumbnail(assets.first);
      MediaService.cacheThumb(cacheKey, data);
      return data;
    }();
  }
}

class _PermissionBody extends StatelessWidget {
  const _PermissionBody({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.perm_media_rounded, size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            const Text(
              'Medya dosyalarına erişim izni gerekli.\n'
              'Görüntüler, videolar ve ses dosyalarını göstermek için '
              'izin verin.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: const Text('İzin ver')),
          ],
        ),
      ),
    );
  }
}
