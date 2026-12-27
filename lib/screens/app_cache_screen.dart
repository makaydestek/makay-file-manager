import 'package:flutter/material.dart';

import '../services/platform_service.dart';
import '../utils/formats.dart';

/// Uygulama önbellekleri: boyut + son kullanıma göre temizlik listesi.
///
/// Android, üçüncü taraf uygulamaların önbelleğini doğrudan silmeye izin
/// vermez; bu yüzden "Temizle" uygulamanın Ayarlar sayfasını açar.
class AppCacheScreen extends StatefulWidget {
  const AppCacheScreen({super.key});

  @override
  State<AppCacheScreen> createState() => _AppCacheScreenState();
}

class _AppCacheScreenState extends State<AppCacheScreen>
    with WidgetsBindingObserver {
  static const _unusedAfter = Duration(days: 30);

  List<AppCacheUsage> _apps = const [];
  bool _loading = true;
  bool _hasAccess = true;
  bool _onlyUnused = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Kullanım erişimi ayarından dönünce listeyi yenile.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_hasAccess) _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final access = await PlatformService.hasUsageAccess();
    final apps = access
        ? await PlatformService.appCacheUsage()
        : const <AppCacheUsage>[];
    if (!mounted) return;
    setState(() {
      _hasAccess = access;
      _apps = apps.where((a) => !a.isSystem).toList();
      _loading = false;
    });
  }

  bool _isUnused(AppCacheUsage a) {
    final last = a.lastUsed;
    return last == null || DateTime.now().difference(last) > _unusedAfter;
  }

  String _lastUsedLabel(AppCacheUsage a) {
    final last = a.lastUsed;
    if (last == null) return 'Son kullanım bilinmiyor';
    final days = DateTime.now().difference(last).inDays;
    if (days <= 0) return 'Bugün kullanıldı';
    if (days == 1) return 'Dün kullanıldı';
    return '$days gün önce kullanıldı';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final visible =
        _onlyUnused ? _apps.where(_isUnused).toList() : _apps;
    final total = _apps.fold<int>(0, (s, a) => s + a.cacheBytes);
    final unusedTotal = _apps
        .where(_isUnused)
        .fold<int>(0, (s, a) => s + a.cacheBytes);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Uygulama önbellekleri'),
        actions: [
          IconButton(
            tooltip: 'Yenile',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loading ? null : _load,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : !_hasAccess
              ? _noAccess(theme)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(12),
                    children: [
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Toplam önbellek',
                                  style: theme.textTheme.labelLarge),
                              const SizedBox(height: 4),
                              Text(Formats.size(total),
                                  style: theme.textTheme.headlineSmall
                                      ?.copyWith(
                                          color: theme.colorScheme.primary,
                                          fontWeight: FontWeight.bold)),
                              const SizedBox(height: 4),
                              Text(
                                '30 gündür kullanılmayan uygulamalarda '
                                '${Formats.size(unusedTotal)} önbellek var.',
                                style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.outline),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: [
                          ChoiceChip(
                            label: Text('Tümü (${_apps.length})'),
                            selected: !_onlyUnused,
                            onSelected: (_) =>
                                setState(() => _onlyUnused = false),
                          ),
                          ChoiceChip(
                            label: const Text('Kullanılmayan'),
                            selected: _onlyUnused,
                            onSelected: (_) =>
                                setState(() => _onlyUnused = true),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      if (visible.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(32),
                          child: Center(
                            child: Text(
                              'Temizlenecek önbellek bulunamadı.',
                              style: TextStyle(
                                  color: theme.colorScheme.outline),
                            ),
                          ),
                        ),
                      for (final a in visible)
                        ListTile(
                          leading: CircleAvatar(
                            child: Text(a.name.isEmpty
                                ? '?'
                                : a.name[0].toUpperCase()),
                          ),
                          title: Text(a.name,
                              maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: Text(
                            '${Formats.size(a.cacheBytes)} • '
                            '${_lastUsedLabel(a)}',
                            style: _isUnused(a)
                                ? TextStyle(color: theme.colorScheme.error)
                                : null,
                          ),
                          trailing: TextButton(
                            onPressed: () => PlatformService.openPackageSettings(
                                a.packageName),
                            child: const Text('Temizle'),
                          ),
                        ),
                    ],
                  ),
                ),
    );
  }

  Widget _noAccess(ThemeData theme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.query_stats_rounded,
                size: 56, color: theme.colorScheme.primary),
            const SizedBox(height: 16),
            Text(
              'Önbellek boyutları ve son kullanım bilgisi için '
              '"Kullanım erişimi" izni gerekir.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () async {
                await PlatformService.openUsageAccessSettings();
              },
              child: const Text('İzin ver'),
            ),
          ],
        ),
      ),
    );
  }
}
