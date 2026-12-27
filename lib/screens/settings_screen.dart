import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/home_category.dart';
import '../providers/settings_provider.dart';
import '../screens/home_categories_screen.dart';
import '../screens/permissions_screen.dart';
import '../services/platform_service.dart';
import '../utils/formats.dart';
import '../utils/tv_ui.dart';
import '../widgets/app_drawer.dart';
import '../widgets/tv_focusable.dart';
import 'settings_sections.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final theme = Theme.of(context);
    final tv = TvUi.enabled(context);
    return Scaffold(
      drawer: const AppDrawer(),
      appBar: AppBar(title: Text(AppLocalizations.of(context).settingsTitle)),
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.only(bottom: tv ? 72 : 24),
          children: [
            _sectionHeader(context, 'Genel Ayarlar'),
            _tvItem(
              onActivate: () => pickTheme(context, settings),
              child: ListTile(
                title: const Text('Tema'),
                subtitle: Text(switch (settings.themeMode) {
                  ThemeMode.system => 'Sistem',
                  ThemeMode.light => 'Açık',
                  ThemeMode.dark => 'Koyu',
                }),
                leading: const Icon(Icons.palette_rounded),
                onTap: () => pickTheme(context, settings),
              ),
            ),
            _tvItem(
              onActivate: () => pickAppearance(context, settings),
              child: ListTile(
                title: const Text('Görünüm'),
                subtitle: Text(
                  '${settings.appearance.label} — ${settings.appearance.description}',
                ),
                leading: const Icon(Icons.style_rounded),
                onTap: () => pickAppearance(context, settings),
              ),
            ),
            _tvItem(
              onActivate: () => pickLocale(context, settings),
              child: ListTile(
                title: const Text('Uygulama dili'),
                subtitle: Text(switch (settings.localeCode) {
                  'tr' => 'Türkçe',
                  'en' => 'English',
                  _ => 'Cihaz dili (otomatik)',
                }),
                leading: const Icon(Icons.translate_rounded),
                onTap: () => pickLocale(context, settings),
              ),
            ),
            _tvItem(
              onActivate: () => pickUiMode(context, settings),
              child: ListTile(
                title: const Text('Arayüz modu'),
                subtitle: Text(switch (settings.tvMode) {
                  'tv' => 'TV (kumanda odaklı)',
                  'phone' => 'Telefon / tablet',
                  _ => 'Otomatik (TV algılanırsa TV arayüzü)',
                }),
                leading: const Icon(Icons.tv_rounded),
                onTap: () => pickUiMode(context, settings),
              ),
            ),
            _tvItem(
              onActivate: () => pickViewStyle(context, settings),
              child: ListTile(
                title: const Text('Görünüm düzeni'),
                subtitle: Text(switch (settings.viewStyle) {
                  'large' => 'Büyük kartlar (dikey 2 / yatay 3)',
                  'medium' => 'Dengeli (dikey 3 / yatay 4)',
                  'small' => 'Sıkışık (dikey 4 / yatay 6)',
                  _ => 'Otomatik (cihaz genişliğine göre)',
                }),
                leading: const Icon(Icons.grid_view_rounded),
                onTap: () => pickViewStyle(context, settings),
              ),
            ),
            _tvItem(
              onActivate: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const HomeCategoriesScreen()),
              ),
              child: ListTile(
                title: const Text('Ana ekran kartları'),
                subtitle: Text(
                  'Görünmek istemediğiniz özellikleri gizleyin '
                  '(${kHomeCategories.length - settings.hiddenHomeCategories.length}'
                  ' / ${kHomeCategories.length} görünür)',
                ),
                leading: const Icon(Icons.visibility_rounded),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const HomeCategoriesScreen(),
                  ),
                ),
              ),
            ),
            _tvItem(
              onActivate: () => settings.dynamicColor = !settings.dynamicColor,
              child: SwitchListTile(
                title: const Text('Material You (sistem rengi)'),
                subtitle: const Text(
                  'Android 12+ cihazlarda uygulama rengini sistemle eşleştir',
                ),
                secondary: const Icon(Icons.format_color_fill_rounded),
                value: settings.dynamicColor,
                onChanged: (v) => settings.dynamicColor = v,
              ),
            ),
            _tvItem(
              onActivate: () => Navigator.of(context).pushNamed('/vault'),
              child: ListTile(
                title: const Text('Kasa (gizli klasör)'),
                subtitle: const Text('PIN ile korunan şifreli dosyalar'),
                leading: const Icon(Icons.lock_outline_rounded),
                onTap: () => Navigator.of(context).pushNamed('/vault'),
              ),
            ),
            _tvItem(
              onActivate: () => openCloudAdvanced(context),
              child: ListTile(
                title: const Text('Bulut bağlantıları'),
                subtitle: const Text(
                  'Drive / Dropbox / OneDrive / Box — kendi istemci kimliğinizyle '
                  '(gelişmiş)',
                ),
                leading: const Icon(Icons.cloud_rounded),
                onTap: () => openCloudAdvanced(context),
              ),
            ),
            _tvItem(
              onActivate: () => Navigator.of(context).pushNamed('/clean'),
              child: ListTile(
                title: const Text('Temizlik merkezi'),
                subtitle: const Text(
                  'Öneriler, geçici, mükerrer, büyük dosyalar',
                ),
                leading: const Icon(Icons.cleaning_services_rounded),
                onTap: () => Navigator.of(context).pushNamed('/clean'),
              ),
            ),
            _tvItem(
              onActivate: () => Navigator.of(context).pushNamed('/usb'),
              child: ListTile(
                title: const Text('USB / SD Kart'),
                subtitle: const Text('Bağlı harici depolama birimleri'),
                leading: const Icon(Icons.sd_card_rounded),
                onTap: () => Navigator.of(context).pushNamed('/usb'),
              ),
            ),
            _tvItem(
              onActivate: () => Navigator.of(context).pushNamed('/duplicates'),
              child: ListTile(
                title: const Text('Mükerrer dosyalar'),
                subtitle: const Text('Aynı içeriğe sahip kopyaları bul'),
                leading: const Icon(Icons.copy_all_rounded),
                onTap: () => Navigator.of(context).pushNamed('/duplicates'),
              ),
            ),
            _tvItem(
              onActivate: () => Navigator.of(context).pushNamed('/privacy'),
              child: ListTile(
                title: const Text('Gizlilik ve ilkeler'),
                subtitle: const Text(
                  'Reklam yok • Veri toplanmaz • Ücretsiz',
                ),
                leading: const Icon(Icons.privacy_tip_rounded),
                onTap: () => Navigator.of(context).pushNamed('/privacy'),
              ),
            ),
            const Divider(),
            _sectionHeader(context, 'Güvenlik'),
            const AppLockSettings(),
            const Divider(),
            _sectionHeader(context, 'Tarayıcı düzeni'),
            _tvItem(
              onActivate: () =>
                  settings.forceDualPane = !settings.forceDualPane,
              child: SwitchListTile(
                title: const Text('Çift bölme (telefon dahil)'),
                subtitle: const Text(
                  'Açıkken dar ekranda da klasör ağacı + liste yan yana',
                ),
                secondary: const Icon(Icons.view_column_rounded),
                value: settings.forceDualPane,
                onChanged: (v) => settings.forceDualPane = v,
              ),
            ),
            _tvItem(
              onActivate: () => pickDualPaneWidth(context, settings),
              child: ListTile(
                title: const Text('Çift bölme genişlik eşiği'),
                subtitle: Text('${settings.dualPaneMinWidth} px'),
                leading: const Icon(Icons.width_wide_rounded),
                onTap: () => pickDualPaneWidth(context, settings),
              ),
            ),
            _tvItem(
              onActivate: () => pickDropAction(context, settings),
              child: ListTile(
                title: const Text('Sürükle-bırak eylemi'),
                subtitle: Text(switch (settings.dropAction) {
                  'copy' => 'Her zaman kopyala',
                  'move' => 'Her zaman taşı',
                  _ => 'Her seferinde sor',
                }),
                leading: const Icon(Icons.drag_indicator_rounded),
                onTap: () => pickDropAction(context, settings),
              ),
            ),
            _tvItem(
              onActivate: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const PermissionsScreen()),
              ),
              child: ListTile(
                title: const Text('İzinler'),
                subtitle: const Text('Tüm erişim izinlerini gör ve değiştir'),
                leading: const Icon(Icons.shield_rounded),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const PermissionsScreen()),
                ),
              ),
            ),
            _tvItem(
              onActivate: () {
                settings.deviceModeChosen = false;
                Navigator.of(context).popUntil((r) => r.isFirst);
              },
              child: ListTile(
                title: const Text('Sürüm seçimini göster'),
                subtitle: const Text(
                  'Mobil-Tablet / TV seçim ekranı yeniden açılsın',
                ),
                leading: const Icon(Icons.restart_alt_rounded),
                onTap: () {
                  settings.deviceModeChosen = false;
                  Navigator.of(context).popUntil((r) => r.isFirst);
                },
              ),
            ),
            _tvItem(
              onActivate: () async {
                final ok = await PlatformService.openDefaultAppsSettings();
                if (!ok && context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Ayarlar açılamadı')),
                  );
                }
              },
              child: ListTile(
                title: const Text('Varsayılan uygulamalar'),
                subtitle: const Text(
                  'Dosya türleri için varsayılan uygulamalar',
                ),
                leading: const Icon(Icons.open_in_new_rounded),
                onTap: () async {
                  final ok = await PlatformService.openDefaultAppsSettings();
                  if (!ok && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Ayarlar açılamadı')),
                    );
                  }
                },
              ),
            ),
            _tvItem(
              onActivate: () => Navigator.of(context).pushNamed('/apps/system'),
              child: ListTile(
                title: const Text('Dahili uygulamalar'),
                subtitle: const Text('Cihazla gelen (sistem) uygulamalar'),
                leading: const Icon(Icons.apps_rounded),
                onTap: () => Navigator.of(context).pushNamed('/apps/system'),
              ),
            ),
            const Divider(),
            _sectionHeader(context, 'Diğer ayarlar'),
            _tvItem(
              onActivate: () => pickSizeUnit(context, settings),
              child: ListTile(
                title: const Text('Dosya boyutu birimi'),
                subtitle: Text(settings.sizeUnit),
                leading: const Icon(Icons.data_object_rounded),
                onTap: () => pickSizeUnit(context, settings),
              ),
            ),
            _tvItem(
              onActivate: () => pickDateFormat(context, settings),
              child: ListTile(
                title: const Text('Tarih biçimi'),
                subtitle: Text(
                  Formats.date(DateTime.now(), pattern: settings.datePattern),
                ),
                leading: const Icon(Icons.event_rounded),
                onTap: () => pickDateFormat(context, settings),
              ),
            ),
            const Divider(),
            _sectionHeader(context, 'Geçici dosyalar'),
            _tvItem(
              onActivate: () => Navigator.of(context).pushNamed('/temp'),
              child: ListTile(
                title: const Text('Geçici dosyalar'),
                subtitle: const Text('Önbellek ve geçici dosyaları temizle'),
                leading: const Icon(Icons.cleaning_services_rounded),
                onTap: () => Navigator.of(context).pushNamed('/temp'),
              ),
            ),
            const Divider(),
            _sectionHeader(context, 'Geri Dönüşüm Kutusu Ayarları'),
            _tvItem(
              onActivate: () =>
                  settings.recycleBinDefault = !settings.recycleBinDefault,
              child: SwitchListTile(
                title: const Text('Varsayılan olarak geri dönüşüm kutusu'),
                subtitle: const Text(
                  'Kapalı: F Dosya Yöneticisi gibi kalıcı siler. '
                  'Açık: silinenleri kutuya taşır',
                ),
                value: settings.recycleBinDefault,
                onChanged: (v) => settings.recycleBinDefault = v,
              ),
            ),
            _tvItem(
              onActivate: () =>
                  settings.recycleBinConfirm = !settings.recycleBinConfirm,
              child: SwitchListTile(
                title: const Text('Geri Dönüşüm onayını göster'),
                value: settings.recycleBinConfirm,
                onChanged: (v) => settings.recycleBinConfirm = v,
              ),
            ),
            const Divider(),
            const UpdateCheckTile(),
            const Divider(),
            _sectionHeader(context, 'Bildirim ayarları'),
            _tvItem(
              onActivate: () => pickWarnPercent(context, settings),
              child: ListTile(
                title: const Text('Bellek dolu'),
                subtitle: Text(
                  'Depolama alanı %${settings.storageWarnPercent} dolu olduğunda göster',
                ),
                leading: const Icon(Icons.notifications_active_rounded),
                onTap: () => pickWarnPercent(context, settings),
              ),
            ),
            const Divider(),
            _sectionHeader(context, 'Gelişmiş Ayarlar'),
            _tvItem(
              onActivate: () => settings.showNavIcon = !settings.showNavIcon,
              child: SwitchListTile(
                title: const Text('Nav icon simgesini (≡) her zaman göster'),
                value: settings.showNavIcon,
                onChanged: (v) => settings.showNavIcon = v,
              ),
            ),
            _tvItem(
              onActivate: () => settings.detectUsb = !settings.detectUsb,
              child: SwitchListTile(
                title: const Text('USB bağlantısını algıla'),
                value: settings.detectUsb,
                onChanged: (v) => settings.detectUsb = v,
              ),
            ),
            _tvItem(
              onActivate: () =>
                  settings.showSystemStorage = !settings.showSystemStorage,
              child: SwitchListTile(
                title: const Text('Sistem depolamasını göster'),
                value: settings.showSystemStorage,
                onChanged: (v) => settings.showSystemStorage = v,
              ),
            ),
            const Divider(),
            _sectionHeader(context, 'Gelişmiş menüleri göster'),
            _tvItem(
              onActivate: () =>
                  settings.showBookmarkMenu = !settings.showBookmarkMenu,
              child: SwitchListTile(
                title: const Text('Yer imine ekle'),
                subtitle: const Text('Klasör satır menüsünde yer imi seçeneği'),
                value: settings.showBookmarkMenu,
                onChanged: (v) => settings.showBookmarkMenu = v,
              ),
            ),
            _tvItem(
              onActivate: () =>
                  settings.showAddToHomeMenu = !settings.showAddToHomeMenu,
              child: SwitchListTile(
                title: const Text('Ana ekrana ekle'),
                subtitle: const Text(
                  'Klasörü cihaz ana ekranına kısayol olarak ekle',
                ),
                value: settings.showAddToHomeMenu,
                onChanged: (v) => settings.showAddToHomeMenu = v,
              ),
            ),
            _tvItem(
              onActivate: () =>
                  settings.showHideToggleMenu = !settings.showHideToggleMenu,
              child: SwitchListTile(
                title: const Text('Gizli dosya anahtarı'),
                subtitle: const Text(
                  'Tarayıcı menüsünde gizli dosyaları göster/gizle',
                ),
                value: settings.showHideToggleMenu,
                onChanged: (v) => settings.showHideToggleMenu = v,
              ),
            ),
            _tvItem(
              onActivate: () =>
                  settings.showOpenWithMenu = !settings.showOpenWithMenu,
              child: SwitchListTile(
                title: const Text('Farklı aç'),
                subtitle: const Text('Dosyayı başka uygulamayla açma seçeneği'),
                value: settings.showOpenWithMenu,
                onChanged: (v) => settings.showOpenWithMenu = v,
              ),
            ),
            _tvItem(
              onActivate: () =>
                  settings.showHiddenFiles = !settings.showHiddenFiles,
              child: SwitchListTile(
                title: const Text('Gizli dosyaları göster'),
                subtitle: const Text('Nokta ile başlayan dosya ve klasörler'),
                value: settings.showHiddenFiles,
                onChanged: (v) => settings.showHiddenFiles = v,
              ),
            ),
            const Divider(),
            _tvItem(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Text(
                  AppLocalizations.of(context).aboutTitle,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            _tvItem(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _aboutCard(context, theme),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  static Widget _tvItem({
    required Widget child,
    VoidCallback? onActivate,
    bool autofocus = false,
  }) {
    return TvFocusable(
      autofocus: autofocus,
      onActivate: onActivate,
      child: child,
    );
  }

  static Widget _sectionHeader(BuildContext context, String title) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Text(
          title,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.bold,
              ),
        ),
      );

  static final Future<PackageInfo> _packageInfo = PackageInfo.fromPlatform();

  static Widget _aboutCard(BuildContext context, ThemeData theme) => Card(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        elevation: 2,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FutureBuilder<PackageInfo>(
            future: _packageInfo,
            builder: (context, snapshot) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Makay Dosya Yöneticisi',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  AppLocalizations.of(context)
                      .aboutVersion(snapshot.data?.version ?? '…'),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                const Divider(height: 1),
                const SizedBox(height: 12),
                Text(
                  AppLocalizations.of(context).aboutDeveloper,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  AppLocalizations.of(context).aboutDescription,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                const Divider(height: 1),
                const SizedBox(height: 12),
                Text(
                  AppLocalizations.of(context).aboutCopyright,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}
