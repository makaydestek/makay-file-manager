import 'dart:io';

import 'package:flutter/material.dart';

import '../../services/archive_service.dart';
import '../../services/bookmark_service.dart';
import '../../services/file_service.dart';
import '../../services/local_file_picker.dart';
import '../../services/platform_service.dart';
import '../../utils/formats.dart';
import '../../widgets/tv_focusable.dart';

/// F Dosya Yöneticisi tarzı **klasör işlem menüsü**.
///
/// Resimler / Videolar / Ses kategorilerinde bir klasör (albüm) karta veya
/// satıra **basılı tutulduğunda** ekranın altında bu seçenekler açılır:
/// Quick Share, Yer İmi Ekle, Özellikler, Ayarlar.
///
/// Klasörün yolu (ör. `/storage/emulated/0/DCIM/Camera`) her zaman
/// MediaStore'dan çözülebiliyorsa gerçek dosya işlemleri de gösterilir:
/// Taşı, Kopyala, Yeniden adlandır, Sil, Ana ekrana ekle, Buraya sıkıştır.
/// "Özellikler" diyaloğu, galeri gibi yalnız medya tarayan albümler için de
/// çalışır (ad, öğe sayısı, boyut, izinler, tarih, yol + kapak görseli).
///
/// Menünün tek kaynağı burasıdır: medya kategori ekranı (Resimler / Videolar /
/// Ses) ve dosya tarayıcısı bu bileşeni kullanır, yani aynı klasöre basılı
/// tutulduğunda iki yerde farklı seçenekler çıkmaz.
class FolderActionsSheet extends StatefulWidget {
  const FolderActionsSheet({
    super.key,
    required this.title,
    this.path,
    this.itemLabel = 'öğe',
    this.itemCount,
    this.totalBytes,
    this.coverBuilder,
    this.rename,
    this.move,
    this.copy,
    this.delete,
    this.pinShortcut,
    this.compress,
    this.onOpen,
  });

  /// Görünen klasör adı ("Tüm Dosyalar", "Camera", "clio 4"…).
  final String title;

  /// Klasörün gerçek dosya yolu; yoksa dosya işlemleri gizlenir ve paylaşım
  /// yalnız bağlantı (yol) metni olarak yapılır.
  final String? path;

  /// Özelliklerde "152 görüntü" gibi birim adı.
  final String itemLabel;

  /// Medya albümündeki öğe sayısı (yalnız özelliklerde gösterilir).
  final int? itemCount;

  /// Albüm bayt boyutu; biliniyorsa özelliklerde gösterilir.
  final int? totalBytes;

  /// Özellikler için kapak görseli (galeri albümlerinde gerçek kapak).
  final WidgetBuilder? coverBuilder;

  /// Yeniden adlandır: menü yeni adı sorup bunu çağırır (ad boş/aynı ise
  /// çağrılmaz).
  final Future<void> Function(BuildContext context, String name)? rename;

  /// Seçilen hedef klasöre taşı (çağıran taraf hedefi seçtirir).
  final Future<void> Function(BuildContext context, String targetDir)? move;

  /// Seçilen hedef klasöre kopyala (çağıran taraf hedefi seçtirir).
  final Future<void> Function(BuildContext context, String targetDir)? copy;

  /// Sil (uygulama onayı çağıran tarafta sorulur).
  final Future<void> Function()? delete;

  /// Cihaz ana ekranına klasör kısayolu ekle.
  final bool Function()? pinShortcut;

  /// Hedef sorup ZIP arşivi oluştur (kaynak yol [path]).
  final Future<void> Function()? compress;

  /// Klasörü aç.
  final VoidCallback? onOpen;

  @override
  State<FolderActionsSheet> createState() => _FolderActionsSheetState();
}

class _FolderActionsSheetState extends State<FolderActionsSheet> {
  /// Yer imi durumu (menü açılırken prefs'ten tazelenir).
  bool _bookmarked = false;

  /// Özelliklerde gösterilecek klasör boyutu (arka planda çözülür).
  ///
  /// Açık "Özellikler" diyaloğu bu değeri dinler; hesap diyalog açıkken
  /// bitse bile boyut satırı kendini yeniler.
  final ValueNotifier<int?> _folderBytes = ValueNotifier<int?>(null);

  /// Klasörün yolu; galeri albümünde yol yoksa boş dizedir.
  String get _savedPath => widget.path ?? '';

  @override
  void initState() {
    super.initState();
    _bookmarked = _savedPath.isNotEmpty && BookmarkStore.contains(_savedPath);
    _folderBytes.value = widget.totalBytes;
    _prepare();
  }

  @override
  void dispose() {
    _folderBytes.dispose();
    super.dispose();
  }

  Future<void> _prepare() async {
    // Yer imleri prefs'ten tek sefer yüklenir; menü "Yer İmi Ekle" yerine
    // doğru durumu gösterir (eklenmiş klasörde "Yer İminden Çıkar").
    if (_savedPath.isEmpty) return;
    // Açılışta menü önce gösterilir; prefs/disk okuması ana iş parçacığında
    // menünün gecikmeden (ve testlerde de tutarlı) çizilmesi için beklenir.
    try {
      await BookmarkStore.load();
    } catch (_) {
      // Prefs erişilemezse yer imi kapalı sayılır.
    }
    if (mounted) {
      setState(() => _bookmarked = BookmarkStore.contains(_savedPath));
    }
    if (widget.totalBytes == null) {
      final bytes = await const FileService().directorySize(_savedPath);
      if (mounted) _folderBytes.value = bytes;
    }
  }

  // -------------------------------------------------------------------------
  // İşlemler
  // -------------------------------------------------------------------------

  void _close() {
    if (mounted) Navigator.of(context).pop();
  }

  String get _folderName {
    if (widget.path == null) return widget.title;
    final p = widget.path!;
    final i = p.lastIndexOf(Platform.pathSeparator);
    return i >= 0 && i < p.length - 1 ? p.substring(i + 1) : widget.title;
  }

  /// Ana ekranın bildirim kanalı: menü kapandıktan sonra da bildirim
  /// görünür (menü kendi Scaffold'u olmadığı için yalnız buraya yazılır).
  ScaffoldMessengerState? get _messenger =>
      ScaffoldMessenger.maybeOf(context);

  void _toast(String message) {
    if (!mounted) return;
    _messenger?.hideCurrentSnackBar();
    _messenger?.showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _quickShare() async {
    _close();
    final p = widget.path;
    final ok = await PlatformService.openWith(path: p);
    if (!ok) {
      // Dosya yöneticisi olmayan cihazlarda paylaşım hedefi bulunamadı;
      // klasörün bağlantısı (yolu) paylaşılır.
      _toast('Bu klasör paylaşmak için açılamadı — konum: ${p ?? widget.title}');
    }
  }

  Future<void> _toggleBookmark() async {
    final name = _folderName.isEmpty ? widget.title : _folderName;
    final added = await BookmarkStore.toggle(path: _savedPath, name: name);
    if (!mounted) return;
    setState(() => _bookmarked = added);
    _toast(
      added
          ? '"$name" yer imlerine eklendi'
          : '"$name" yer iminden çıkarıldı',
    );
  }

  void _showProperties() {
    final p = widget.path;
    showDialog<void>(
      context: context,
      builder: (ctx) => ValueListenableBuilder<int?>(
        valueListenable: _folderBytes,
        builder: (ctx, bytes, _) => AlertDialog(
          title: Row(
            children: [
              Expanded(
                child: Text(
                  widget.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                tooltip: 'Kapat',
                onPressed: () => Navigator.pop(ctx),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.coverBuilder != null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child:
                        SizedBox(height: 120, child: widget.coverBuilder!(ctx)),
                  )
                else
                  const Icon(Icons.folder_rounded, size: 64),
                const SizedBox(height: 12),
                _InfoRow(label: 'Ad', value: widget.title),
                _InfoRow(
                  label: 'Tür',
                  value: p == null ? 'Medya klasörü (galeri albümü)' : 'Klasör',
                ),
                if (widget.itemCount != null)
                  _InfoRow(
                    label: 'İçerik',
                    value: '${widget.itemCount} ${widget.itemLabel}',
                  ),
                // Boş klasörde "0 B" de bilgidir; hesap sürerken "…".
                if (bytes != null)
                  _InfoRow(label: 'Boyut', value: Formats.size(bytes))
                else if (p != null)
                  _InfoRow(label: 'Boyut', value: '…'),
                if (p != null)
                  _InfoRow(
                    label: 'İzinler',
                    value: _permissions(p) ?? 'Bilinmiyor',
                  ),
                if (p != null)
                  _InfoRow(
                    label: 'Değiştirilme',
                    value: _formatDate(_modifiedAt(p)),
                  ),
                _InfoRow(
                  label: 'Yol',
                  value: p ?? 'Yalnız medya kütüphanesi',
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Tamam'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openSettings() async {
    _close();
    await Navigator.of(context).pushNamed('/settings');
  }

  Future<void> _rename() async {
    final op = widget.rename;
    if (op == null) return;
    // Diyalog menü kapanmadan açılır: "İptal" seçilirse menüye dönülür.
    final controller = TextEditingController(text: _folderName);
    String? name;
    try {
      name = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Yeniden adlandır'),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Yeni ad'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('İptal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, controller.text.trim()),
              child: const Text('Tamam'),
            ),
          ],
        ),
      );
    } finally {
      controller.dispose();
    }
    if (name == null || name.isEmpty || name == _folderName) return;
    await _runWithContext(op, name);
  }

  Future<void> _moveOrCopy({required bool move}) async {
    final p = widget.path;
    final op = move ? widget.move : widget.copy;
    if (p == null || op == null) return;
    final target = await pickDirectory(
      context,
      initialDirectory: Directory(p).parent.path,
      title: move ? 'Taşınacak klasör seç' : 'Kopyalanacak klasör seç',
      confirmLabel: move ? 'Buraya taşı' : 'Buraya kopyala',
    );
    if (target == null) return;
    await _runWithContext(op, target.path);
  }

  /// Menüyü kapatıp işlemi çalıştırır.
  ///
  /// Geri çağrı, ana ekranın bildirim ve varyant bileşenleri için menünün
  /// Navigator'ından (menü açılmadan önceki) alınmış bir bağlamla çağrılır:
  /// menü kapanıp öğesiz kalsın diye `context` yerine bu kullanılır.
  Future<void> _runWithContext(
    Future<void> Function(BuildContext context, String value) op,
    String value,
  ) async {
    final navigator = Navigator.of(context);
    final ctx = navigator.context;
    _close();
    await op(ctx, value);
  }

  Future<void> _delete() async {
    final op = widget.delete;
    if (op == null) return;
    _close();
    await op();
  }

  Future<void> _pin() async {
    final pin = widget.pinShortcut;
    final p = widget.path;
    if (pin == null || p == null) return;
    _close();
    final ok = pin();
    _toast(ok ? 'Kısayol isteği gönderildi' : 'Kısayol eklenemedi');
  }

  Future<void> _compress() async {
    final op = widget.compress;
    if (op == null) return;
    _close();
    await op();
  }

  // -------------------------------------------------------------------------
  // Görünüm
  // -------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Gerçek klasör yolu çözülebilmişse dosya işlemleri de sunulur (yol
    // bilinmiyorsa yalnız Quick Share / Yer imi / Özellikler / Ayarlar).
    // İşlevsiz satır gösterilmez: geri çağrısı verilmemiş işlem gizlenir.
    final hasFileOps = _savedPath.isNotEmpty &&
        (widget.rename != null ||
            widget.move != null ||
            widget.copy != null ||
            widget.delete != null);
    final rows = <Widget>[
      _ActionRow(
        icon: Icons.share_rounded,
        label: 'Quick Share',
        onTap: _quickShare,
      ),
      if (_savedPath.isNotEmpty)
        _ActionRow(
          icon: _bookmarked
              ? Icons.bookmark_rounded
              : Icons.bookmark_border_rounded,
          label: _bookmarked ? 'Yer İminden Çıkar' : 'Yer İmi Ekle',
          onTap: _toggleBookmark,
        ),
      _ActionRow(
        icon: Icons.info_outline_rounded,
        label: 'Özellikler',
        onTap: _showProperties,
      ),
      if (hasFileOps && widget.onOpen != null)
        _ActionRow(
          icon: Icons.folder_open_rounded,
          label: 'Klasörde aç',
          onTap: () {
            _close();
            widget.onOpen!();
          },
        ),
      if (hasFileOps && widget.move != null)
        _ActionRow(
          icon: Icons.drive_file_move_rounded,
          label: 'Taşı…',
          onTap: () => _moveOrCopy(move: true),
        ),
      if (hasFileOps && widget.copy != null)
        _ActionRow(
          icon: Icons.copy_rounded,
          label: 'Kopyala…',
          onTap: () => _moveOrCopy(move: false),
        ),
      if (hasFileOps && widget.rename != null)
        _ActionRow(
          icon: Icons.drive_file_rename_outline_rounded,
          label: 'Yeniden adlandır',
          onTap: _rename,
        ),
      if (hasFileOps && widget.delete != null)
        _ActionRow(
          icon: Icons.delete_outline_rounded,
          label: 'Sil',
          danger: true,
          onTap: _delete,
        ),
      if (hasFileOps && widget.pinShortcut != null)
        _ActionRow(
          icon: Icons.add_to_home_screen_rounded,
          label: 'Ana ekrana ekle',
          onTap: _pin,
        ),
      if (hasFileOps && widget.compress != null)
        _ActionRow(
          icon: Icons.archive_outlined,
          label: 'Buraya sıkıştır',
          onTap: _compress,
        ),
      _ActionRow(
        icon: Icons.settings_rounded,
        label: 'Ayarlar',
        onTap: _openSettings,
      ),
    ];

    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
            child: Row(
              children: [
                Icon(Icons.folder_rounded, size: 20, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall,
                  ),
                ),
              ],
            ),
          ),
          ...rows,
          const SizedBox(height: 4),
        ],
      ),
    );
  }

  static String _formatDate(DateTime? d) {
    if (d == null) return 'Bilinmiyor';
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(d.day)}.${two(d.month)}.${d.year} ${two(d.hour)}:${two(d.minute)}';
  }

  static DateTime? _modifiedAt(String path) {
    try {
      return File(path).statSync().modified;
    } catch (_) {
      try {
        return Directory(path).statSync().modified;
      } catch (_) {
        return null;
      }
    }
  }

  static String? _permissions(String path) {
    try {
      final mode = File(path).statSync().mode & 0x1FF;
      String symbol(int v) => (mode & v) != 0 ? 'r' : '-';
      return '${(mode & 0x1C0) != 0 ? 'd' : '-'}'
          '${symbol(0x100)}${symbol(0x80)}${(mode & 0x40) != 0 ? 'x' : '-'}'
          '${symbol(0x20)}${symbol(0x10)}${(mode & 0x08) != 0 ? 'x' : '-'}'
          '${symbol(0x04)}${symbol(0x02)}${(mode & 0x01) != 0 ? 'x' : '-'}';
    } catch (_) {
      return null;
    }
  }
}

/// Menü satırı: solda ikon, sağda etiket (F Dosya tarzı).
class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = danger ? scheme.error : scheme.onSurface;
    return TvFocusable(
      onActivate: onTap,
      borderRadius: 8,
      scale: 1.0,
      child: ListTile(
        dense: true,
        leading: Icon(icon, color: color),
        title: Text(label, style: TextStyle(color: color)),
        onTap: onTap,
      ),
    );
  }
}

/// Özellikler diyaloğu satırı (etiket + değer).
class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 104,
            child: Text(
              label,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.outline),
            ),
          ),
          Expanded(
            child: SelectableText(
              value,
              style: theme.textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}

/// Klasörü dosya tarayıcısında açar (galeri albümü → gerçek klasör).
///
/// [path], albümün MediaStore yolundan (`/storage/emulated/0/...`) çözülmüş
/// olarak gelir; yol bulunamayan albümlerde bu satır menüde gösterilmez.
Future<void> openFolderInBrowser(
  BuildContext context,
  String path, {
  String? title,
}) async {
  final name = path.split(Platform.pathSeparator).last;
  await Navigator.of(context).pushNamed(
    '/folder',
    arguments: {'path': path, 'title': title ?? (name.isEmpty ? path : name)},
  );
}

/// Klasörü ZIP olarak yazar; hedef önce sorulur ve önerilen arşiv adı
/// klasör adından üretilir.
Future<String?> createFolderZip(
  BuildContext context,
  String sourcePath, {
  void Function(String outPath)? onCreated,
}) async {
  if (!await Directory(sourcePath).exists()) {
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Klasör bulunamadı — sıkıştırılamadı')),
      );
    }
    return null;
  }
  if (!context.mounted) return null;
  final target = await pickDirectory(
    context,
    initialDirectory: Directory(sourcePath).parent.path,
    title: 'Arşiv (ZIP) nereye kaydedilsin?',
    confirmLabel: 'Bu klasöre',
  );
  if (target == null) return null;
  final name = sourcePath.split(Platform.pathSeparator).last;
  final outPath = ArchiveService.suggestedZipPath(target.path, name);
  try {
    final count = await ArchiveService().createZip(
      sourcePaths: [sourcePath],
      outPath: outPath,
    );
    final fileName = outPath.split(Platform.pathSeparator).last;
    onCreated?.call(outPath);
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text('Arşiv oluşturuldu: $fileName ($count dosya)'),
        ),
      );
    }
    return outPath;
  } catch (err) {
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text('Arşiv oluşturulamadı: $err')));
    }
    return null;
  }
}

/// Klasör işlem menüsünü açar.
///
/// İçerik yüksekliğe göre küçülür; dosya işlemleri de görününce sığmazsa
/// kaydırılabilir. Üstte tutamaçla (drag handle) aşağı sürükleyerek kapanır;
/// [showDragHandle] false ise (ekranın kendi başlığı olan yerlerde) tutamaç
/// gizlenir.
Future<void> showFolderMenu(
  BuildContext context,
  WidgetBuilder builder, {
  bool showDragHandle = true,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: showDragHandle,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * 0.85,
    ),
    builder: (sheetContext) => SingleChildScrollView(
      child: builder(sheetContext),
    ),
  );
}
