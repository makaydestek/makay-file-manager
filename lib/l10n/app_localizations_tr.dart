// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Turkish (`tr`).
class AppLocalizationsTr extends AppLocalizations {
  AppLocalizationsTr([String locale = 'tr']) : super(locale);

  @override
  String get appTitle => 'Makay Dosya Yöneticisi';

  @override
  String get settingsTitle => 'Ayarlar';

  @override
  String get vaultTitle => 'Kasa';

  @override
  String get networkAccessTitle => 'Ağdan erişim';

  @override
  String get cloudAdvancedTitle => 'Bulut bağlantıları';

  @override
  String get continueAction => 'Devam';

  @override
  String get cancelAction => 'Vazgeç';

  @override
  String get aboutHeading => 'ℹ️ Hakkında';

  @override
  String aboutVersion(String version) {
    return 'Sürüm: $version';
  }

  @override
  String get aboutDeveloper => 'Geliştirici';

  @override
  String get aboutDescription =>
      'Bu uygulamanın tasarımı ve geliştirmesi Murat AKAY tarafından yapılmıştır.';

  @override
  String get aboutCopyright =>
      '© 2026 Tüm hakları saklıdır. Sideload / yerel dağıtım için hazırlanmıştır.';

  @override
  String get updateCheckAction => '🔄 Güncelleme kontrol et';

  @override
  String get updateChecking => 'Kontrol ediliyor…';
}
