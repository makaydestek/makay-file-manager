import 'dart:io';

import 'package:flutter/material.dart';

import '../models/file_entry.dart';
import '../screens/browser_screen.dart';
import '../services/bookmark_service.dart';
import '../services/category_size_service.dart';
import '../services/platform_service.dart';
import '../services/recent_activity_store.dart';
import '../services/recycle_bin_service.dart';
import '../theme/app_theme.dart';
import '../utils/debug_log.dart';
import '../utils/file_opener.dart';
import '../utils/formats.dart';

/// Referans uygulamadaki yan çekmece (drawer) menüsü.
class AppDrawer extends StatefulWidget {
  const AppDrawer({super.key});

  @override
  State<AppDrawer> createState() => _AppDrawerState();
}

class _AppDrawerState extends State<AppDrawer> {
  int _recycleSize = 0;
  int _section = 0;

  @override
  void initState() {
    super.initState();
    _loadRecycle();
    BookmarkStore.load();
    RecentActivityStore.load();
  }

  Future<void> _loadRecycle() async {
    try {
      await RecycleBinService.instance.load();
      final total = RecycleBinService.instance.totalSize;
      if (mounted) setState(() => _recycleSize = total);
    } catch (e) {
      logSwallowed('çekmece: geri dönüşüm boyutu', e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                    child: Row(
                      children: [
                        _sectionButton(Icons.folder_rounded, 'Klasörler', 0),
                        _sectionButton(Icons.star_rounded, 'Favoriler', 1),
                        _sectionButton(Icons.history_rounded, 'Geçmiş', 2),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  if (_section == 0) ...[
                  _DrawerItem(
                    icon: Icons.home_rounded,
                    title: 'Ana Ekran',
                    onTap: () =>
                        Navigator.of(context).pushReplacementNamed('/'),
                  ),
                  _DrawerItem(
                    icon: Icons.search_rounded,
                    title: 'Ara',
                    // Cihaz geneli arama (dosya + medya + uygulama).
                    onTap: () =>
                        Navigator.of(context).pushNamed('/search'),
                  ),
                  // Ana bellek: kullanılan/toplam değerini arka planda gelir.
                  ValueListenableBuilder<Map<String, String>>(
                    valueListenable: CategorySizeService.labels,
                    builder: (context, sizes, _) => _DrawerItem(
                      icon: Icons.storage_rounded,
                      title: 'Ana bellek',
                      trailing: sizes['internal'] == null
                          ? null
                          : Text(sizes['internal']!),
                      onTap: () =>
                          Navigator.of(context).pushNamed('/browse/internal'),
                    ),
                  ),
                  const Divider(),
                  _DrawerItem(
                    icon: Icons.delete_sweep_rounded,
                    title: 'Geri Dönüşüm Kutusu',
                    trailing: Text(Formats.size(_recycleSize)),
                    onTap: () => Navigator.of(context).pushNamed('/recycle'),
                  ),
                  ValueListenableBuilder<List<Bookmark>>(
                    valueListenable: BookmarkStore.list,
                    builder: (context, bookmarks, _) {
                      if (bookmarks.isEmpty) return const SizedBox.shrink();
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Divider(),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                            child: Text(
                              'Yer imleri',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(
                                    color:
                                        Theme.of(context).colorScheme.primary,
                                    fontWeight: FontWeight.bold,
                                  ),
                            ),
                          ),
                          ReorderableListView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            buildDefaultDragHandles: false,
                            itemCount: bookmarks.length,
                            onReorderItem: BookmarkStore.reorder,
                            itemBuilder: (context, index) {
                              final b = bookmarks[index];
                              return ListTile(
                                key: ValueKey(b.path),
                                leading: ReorderableDragStartListener(
                                  index: index,
                                  child: Icon(
                                    Icons.bookmark_rounded,
                                    color:
                                        Theme.of(context).colorScheme.primary,
                                  ),
                                ),
                                title: Text(b.name),
                                trailing: IconButton(
                                  icon: const Icon(Icons.close_rounded, size: 18),
                                  tooltip: 'Kaldır',
                                  onPressed: () =>
                                      BookmarkStore.remove(b.path),
                                ),
                                onTap: () {
                                  Navigator.of(context).pop();
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => BrowserScreen(
                                        title: b.name,
                                        rootPath: b.path,
                                      ),
                                    ),
                                  );
                                },
                              );
                            },
                          ),
                        ],
                      );
                    },
                  ),
                  const Divider(),
                  _DrawerItem(
                    icon: Icons.schedule_rounded,
                    title: 'Yeni Dosyalar',
                    onTap: () => Navigator.of(context).pushNamed('/recent'),
                  ),
                  _DrawerItem(
                    icon: Icons.description_rounded,
                    title: 'Belgeler',
                    onTap: () =>
                        Navigator.of(context).pushNamed('/browse/documents'),
                  ),
                  _DrawerItem(
                    icon: Icons.video_library_rounded,
                    title: 'Videolar',
                    onTap: () => Navigator.of(context).pushNamed('/browse/videos'),
                  ),
                  _DrawerItem(
                    icon: Icons.music_note_rounded,
                    title: 'Ses',
                    onTap: () => Navigator.of(context).pushNamed('/browse/audio'),
                  ),
                  _DrawerItem(
                    icon: Icons.image_rounded,
                    title: 'Resimler',
                    onTap: () =>
                        Navigator.of(context).pushNamed('/browse/images'),
                  ),
                  _DrawerItem(
                    icon: Icons.folder_zip_rounded,
                    title: 'İndirilenler',
                    onTap: () =>
                        Navigator.of(context).pushNamed('/browse/downloads'),
                  ),
                  const Divider(),
                  // Ana ekran kartlarıyla aynı bölümler — tek listede.
                  _DrawerItem(
                    icon: Icons.pie_chart_rounded,
                    title: 'Bellek Analizi',
                    onTap: () => Navigator.of(context).pushNamed('/analysis'),
                  ),
                  _DrawerItem(
                    icon: Icons.apps_rounded,
                    title: 'Uygulamalar',
                    onTap: () => Navigator.of(context).pushNamed('/apps'),
                  ),
                  _DrawerItem(
                    icon: Icons.cleaning_services_rounded,
                    title: 'Temizlik merkezi',
                    onTap: () => Navigator.of(context).pushNamed('/clean'),
                  ),
                  _DrawerItem(
                    icon: Icons.lock_outline_rounded,
                    title: 'Kasa',
                    onTap: () => Navigator.of(context).pushNamed('/vault'),
                  ),
                  _DrawerItem(
                    icon: Icons.sd_card_rounded,
                    title: 'USB / SD Kart',
                    onTap: () => Navigator.of(context).pushNamed('/usb'),
                  ),
                  _DrawerItem(
                    icon: Icons.copy_all_rounded,
                    title: 'Mükerrer dosyalar',
                    onTap: () =>
                        Navigator.of(context).pushNamed('/duplicates'),
                  ),
                  _DrawerItem(
                    icon: Icons.privacy_tip_rounded,
                    title: 'Gizlilik',
                    onTap: () =>
                        Navigator.of(context).pushNamed('/privacy'),
                  ),
                  const Divider(),
                  _DrawerItem(
                    icon: Icons.desktop_windows_rounded,
                    title: 'Uzak',
                    onTap: () => Navigator.of(context).pushNamed('/remote'),
                  ),
                  _DrawerItem(
                    icon: Icons.devices_rounded,
                    title: 'Ağdan erişim',
                    onTap: () => Navigator.of(context).pushNamed('/network'),
                  ),
                  const Divider(),
                  _DrawerItem(
                    icon: Icons.settings_rounded,
                    title: 'Ayarlar',
                    onTap: () => Navigator.of(context).pushNamed('/settings'),
                  ),
                  ],
                  if (_section == 1)
                    ValueListenableBuilder<List<Bookmark>>(
                      valueListenable: BookmarkStore.list,
                      builder: (context, bookmarks, _) {
                        if (bookmarks.isEmpty) {
                          return const Padding(
                            padding: EdgeInsets.all(24),
                            child: Text('Henüz favori klasör yok.'),
                          );
                        }
                        return Column(
                          children: [
                            for (final bookmark in bookmarks)
                              ListTile(
                                leading: const Icon(Icons.folder_rounded),
                                title: Text(
                                  bookmark.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(
                                  bookmark.path,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                trailing: IconButton(
                                  tooltip: 'Favorilerden kaldır',
                                  icon: const Icon(Icons.star_rounded),
                                  onPressed: () =>
                                      BookmarkStore.remove(bookmark.path),
                                ),
                                onTap: () {
                                  Navigator.of(context).pop();
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => BrowserScreen(
                                        title: bookmark.name,
                                        rootPath: bookmark.path,
                                      ),
                                    ),
                                  );
                                },
                              ),
                          ],
                        );
                      },
                    ),
                  if (_section == 2)
                    ValueListenableBuilder<List<RecentActivity>>(
                      valueListenable: RecentActivityStore.list,
                      builder: (context, activities, _) {
                        if (activities.isEmpty) {
                          return const Padding(
                            padding: EdgeInsets.all(24),
                            child: Text('Henüz açılan dosya veya klasör yok.'),
                          );
                        }
                        return Column(
                          children: [
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton.icon(
                                onPressed: RecentActivityStore.clear,
                                icon: const Icon(Icons.delete_sweep_rounded),
                                label: const Text('Geçmişi temizle'),
                              ),
                            ),
                            for (final activity in activities)
                              ListTile(
                                leading: Icon(switch (activity.kind) {
                                  RecentActivityKind.folder =>
                                    Icons.folder_rounded,
                                  RecentActivityKind.app => Icons.apps_rounded,
                                  RecentActivityKind.file =>
                                    Icons.insert_drive_file_rounded,
                                }),
                                title: Text(
                                  activity.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(
                                  activity.kind == RecentActivityKind.app
                                      ? 'Uygulama'
                                      : activity.path,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                onTap: () => _openActivity(activity),
                              ),
                          ],
                        );
                      },
                    ),
                ],
              ),
            ),
            const Divider(height: 1),
            // Alt bilgi: uygulama künyesi (reklamsız, tüm özellikler ücretsiz).
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                'Makay Dosya Yöneticisi\nReklamsız • Tüm özellikler ücretsiz',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppTheme.accent,
                  height: 1.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionButton(IconData icon, String tooltip, int section) =>
      Expanded(
        child: IconButton(
          tooltip: tooltip,
          style: section == _section
              ? IconButton.styleFrom(
                  backgroundColor:
                      Theme.of(context).colorScheme.secondaryContainer,
                )
              : null,
          onPressed: () => setState(() => _section = section),
          icon: Icon(icon),
        ),
      );

  Future<void> _openActivity(RecentActivity activity) async {
    final navigator = Navigator.of(context);
    final routeContext = navigator.context;
    final messenger = ScaffoldMessenger.maybeOf(context);
    navigator.pop();
    switch (activity.kind) {
      case RecentActivityKind.folder:
        await navigator.push(
          MaterialPageRoute(
            builder: (_) => BrowserScreen(
              title: activity.name,
              rootPath: activity.path,
            ),
          ),
        );
        return;
      case RecentActivityKind.file:
        final file = File(activity.path);
        try {
          final stat = await file.stat();
          await FileOpener.openFile(
            routeContext,
            FileEntry(
              name: activity.name,
              path: activity.path,
              isDirectory: false,
              size: stat.size,
              modified: stat.modified,
            ),
          );
        } catch (_) {
          if (messenger != null) {
            messenger.showSnackBar(
              const SnackBar(content: Text('Bu dosya artık kullanılamıyor.')),
            );
          }
        }
        return;
      case RecentActivityKind.app:
        final opened = await PlatformService.launchApp(activity.packageName);
        if (!opened && messenger != null) {
          messenger.showSnackBar(
            const SnackBar(content: Text('Uygulama açılamadı.')),
          );
        }
        return;
    }
  }
}

class _DrawerItem extends StatelessWidget {
  const _DrawerItem({
    required this.icon,
    required this.title,
    required this.onTap,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final Widget? trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
      title: Text(title),
      trailing: trailing,
      onTap: onTap,
    );
  }
}
