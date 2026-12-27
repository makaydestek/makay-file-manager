// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Turkish (`tr`).
class AppLocalizationsTr extends AppLocalizations {
  AppLocalizationsTr([String locale = 'tr']) : super(locale);

  @override
  String get appTitle => 'Makay Dosya Yöneticisi';

  // ── Ayarlar ──
  @override
  String get settingsTitle => 'Ayarlar';
  @override
  String get settingsSubtitle => 'Uygulama yapılandırması ve tercihler';
  @override
  String get themeTitle => 'Tema';
  @override
  String get themeLight => 'Açık';
  @override
  String get themeDark => 'Koyu';
  @override
  String get themeSystem => 'Sistem';
  @override
  String get languageTitle => 'Dil';
  @override
  String get languageSystem => 'Cihaz dili';
  @override
  String get languageTurkish => 'Türkçe';
  @override
  String get languageEnglish => 'English';
  @override
  String get appearanceTitle => 'Görünüm preset';
  @override
  String get appearanceClassic => 'Klasik';
  @override
  String get appearanceSimple => 'Sade & İnce';
  @override
  String get appearanceVivid => 'Canlı & Yuvarlak';
  @override
  String get appearanceTech => 'Teknolojik';
  @override
  String get appearanceLarge => 'Büyük & Okunaklı';
  @override
  String get dynamicColorTitle => 'Material You dinamik renk';
  @override
  String get viewStyleTitle => 'Görünüm stili';
  @override
  String get viewStyleAuto => 'Otomatik';
  @override
  String get viewStyleBalanced => 'Dengeli';
  @override
  String get viewStyleWide => 'Geniş';
  @override
  String get viewStyleCompact => 'Sık';
  @override
  String get browserViewModeTitle => 'Tarayıcı görünümü';
  @override
  String get browserViewModeList => 'Liste';
  @override
  String get browserViewModeGrid => 'Izgara';
  @override
  String get recycleBinTitle => 'Geri dönüşüm kutusu';
  @override
  String get recycleBinDefault => 'Varsayılan olarak geri dönüşüm kutusuna taşı';
  @override
  String get recycleBinConfirm => 'Silmeden onay iste';
  @override
  String get sizeUnitTitle => 'Dosya boyutu birimi';
  @override
  String get sizeUnitAuto => 'Otomatik';
  @override
  String get sizeUnitBytes => 'B';
  @override
  String get sizeUnitKb => 'KB';
  @override
  String get sizeUnitMb => 'MB';
  @override
  String get sizeUnitGb => 'GB';
  @override
  String get dateFormatTitle => 'Tarih biçimi';
  @override
  String get fontSizeFactorTitle => 'Yazı büyüklüğü';
  @override
  String get hiddenCategoriesTitle => 'Ana ekran kartlarını gizle';
  @override
  String get showAllCategories => 'Tümünü göster';
  @override
  String get deviceModeTitle => 'Cihaz modu';
  @override
  String get deviceModePhone => 'Mobil-Tablet';
  @override
  String get deviceModeTv => 'TV';
  @override
  String get deviceModeAuto => 'Otomatik';
  @override
  String get permissionsTitle => 'İzinler';
  @override
  String get permissionsGrant => 'İzin ver';
  @override
  String get permissionsAllFiles => 'Tüm dosyalara erişim';
  @override
  String get permissionsMedia => 'Medya erişimi';
  @override
  String get permissionsContinue => 'Devam et';
  @override
  String get updateTitle => 'Güncelleme';
  @override
  String get updateChecking => 'Kontrol ediliyor…';
  @override
  String get updateAvailable => 'Yeni sürüm mevcut';
  @override
  String get updateNoUpdate => 'Güncelleme yok';
  @override
  String get updateDownload => 'İndir';
  @override
  String get updateInstall => 'Kur';
  @override
  String get updateSkip => 'Atla';
  @override
  String get updateCheckAction => '🔄 Güncelleme kontrol et';
  @override
  String get aboutTitle => 'ℹ️ Hakkında';
  @override
  String aboutVersion(String version) => 'Sürüm: $version';
  @override
  String get aboutDeveloper => 'Geliştirici';
  @override
  String get aboutDescription =>
      'Bu uygulamanın tasarımı ve geliştirmesi Murat AKAY tarafından yapılmıştır.';
  @override
  String get aboutCopyright =>
      '© 2026 Tüm hakları saklıdır. Sideload / yerel dağıtım için hazırlanmıştır.';

  // ── Ortak eylemler ──
  @override
  String get continueAction => 'Devam';
  @override
  String get cancelAction => 'Vazgeç';
  @override
  String get okAction => 'Tamam';
  @override
  String get deleteAction => 'Sil';
  @override
  String get editAction => 'Düzenle';
  @override
  String get renameAction => 'Yeniden adlandır';
  @override
  String get copyAction => 'Kopyala';
  @override
  String get moveAction => 'Taşı';
  @override
  String get shareAction => 'Paylaş';
  @override
  String get uploadAction => 'Yükle';
  @override
  String get downloadAction => 'İndir';
  @override
  String get saveAction => 'Kaydet';
  @override
  String get selectAllAction => 'Tümünü seç';
  @override
  String get refreshAction => 'Yenile';
  @override
  String get backAction => 'Geri';
  @override
  String get closeAction => 'Kapat';
  @override
  String get confirmAction => 'Onayla';

  // ── Dosya tarayıcı ──
  @override
  String get browserTitle => 'Dosyalar';
  @override
  String get emptyFolder => 'Boş Klasör';
  @override
  String get noResults => 'Sonuç bulunamadı';
  @override
  String get folderSuffix => 'öğe';
  @override
  String get sortTitle => 'Sırala';
  @override
  String get sortName => 'Ad';
  @override
  String get sortDate => 'Değiştirilme tarihi';
  @override
  String get sortAscending => 'Artan';
  @override
  String get sortDescending => 'Azalan';
  @override
  String get searchHint => 'Ara…';
  @override
  String get selectAction => 'Seç';
  @override
  String get deselectAction => 'Seçimi kaldır';

  // ── Dosya işlemleri ──
  @override
  String get fileCopy => 'Kopyala';
  @override
  String get fileMove => 'Taşı';
  @override
  String get fileDelete => 'Sil';
  @override
  String get fileRename => 'Yeniden adlandır';
  @override
  String get fileNewFolder => 'Yeni klasör';
  @override
  String get fileOpenWith => 'Farklı aç';
  @override
  String get fileProperties => 'Özellikler';
  @override
  String get fileCompress => 'Sıkıştır';
  @override
  String get fileExtract => 'Çıkar';
  @override
  String get fileVault => 'Kasaya taşı';
  @override
  String get fileChmod => 'İzinleri değiştir (chmod)';

  // ── Uyarılar ve onaylar ──
  @override
  String get confirmDeleteTitle => 'Silmeyi onayla';
  @override
  String get confirmDeleteMessage => 'Bu dosyayı silmek istediğinize emin misiniz?';
  @override
  String get deletedSuccessfully => 'Silindi.';
  @override
  String get errorOccurred => 'Bir hata oluştu.';
  @override
  String get connectionFailed => 'Bağlantı başarısız.';
  @override
  String get connectionSuccessful => 'Bağlantı başarılı.';
  @override
  String get operationCancelled => 'İşlem iptal edildi.';
  @override
  String get accessDenied => 'Erişim engellendi.';

  // ── Medya ──
  @override
  String get imagesTitle => 'Resimler';
  @override
  String get videosTitle => 'Videolar';
  @override
  String get audioTitle => 'Ses';
  @override
  String get documentsTitle => 'Belgeler';
  @override
  String get downloadsTitle => 'İndirilenler';
  @override
  String get recentFilesTitle => 'Yeni Dosyalar';
  @override
  String get appsTitle => 'Uygulamalar';
  @override
  String get storageAnalysisTitle => 'Bellek Analizi';
  @override
  String get vaultTitle => 'Kasa';
  @override
  String get networkAccessTitle => 'Ağdan erişim';
  @override
  String get cloudAdvancedTitle => 'Bulut bağlantıları';

  // ── Kasa ──
  @override
  String get vaultCreatePin => 'PIN oluştur';
  @override
  String get vaultEnterPin => 'PIN girin';
  @override
  String get vaultConfirmPin => 'PIN onaylayın';
  @override
  String get vaultUnlock => 'Kilidi aç';
  @override
  String get vaultLocked => 'Kasa kilitli';
  @override
  String get vaultLockout => 'Çok fazla hatalı deneme. Daha sonra tekrar deneyin.';
  @override
  String get vaultExport => 'Dışa aktar';
  @override
  String get vaultImport => 'İçe aktar';

  // ── Ağ ──
  @override
  String get ftpTitle => 'FTP';
  @override
  String get sftpTitle => 'SFTP';
  @override
  String get smbTitle => 'SMB';
  @override
  String get webdavTitle => 'WebDAV';
  @override
  String get addConnection => 'Bağlantı ekle';
  @override
  String get editConnection => 'Bağlantıyı düzenle';
  @override
  String get testConnection => 'Test et';
  @override
  String get connectionName => 'Bağlantı adı';
  @override
  String get connectionHost => 'Sunucu (host / IP)';
  @override
  String get connectionPort => 'Port';
  @override
  String get connectionUsername => 'Kullanıcı adı';
  @override
  String get connectionPassword => 'Şifre';
  @override
  String get connectionStartPath => 'Başlangıç yolu';
  @override
  String get connectionShare => 'Paylaşım adı';
  @override
  String get connectionUseTls => 'FTPS (AUTH TLS + PROT P)';
  @override
  String get connectionTlsSubtitle =>
      'Kontrol ve veri kanalları TLS ile şifrelenir';
}
