// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Makay File Manager';

  // ── Ayarlar ──
  @override
  String get settingsTitle => 'Settings';
  @override
  String get settingsSubtitle => 'Application configuration and preferences';
  @override
  String get themeTitle => 'Theme';
  @override
  String get themeLight => 'Light';
  @override
  String get themeDark => 'Dark';
  @override
  String get themeSystem => 'System';
  @override
  String get languageTitle => 'Language';
  @override
  String get languageSystem => 'Device language';
  @override
  String get languageTurkish => 'Turkish';
  @override
  String get languageEnglish => 'English';
  @override
  String get appearanceTitle => 'Appearance preset';
  @override
  String get appearanceClassic => 'Classic';
  @override
  String get appearanceSimple => 'Simple & Thin';
  @override
  String get appearanceVivid => 'Vivid & Rounded';
  @override
  String get appearanceTech => 'Technological';
  @override
  String get appearanceLarge => 'Large & Readable';
  @override
  String get dynamicColorTitle => 'Material You dynamic color';
  @override
  String get viewStyleTitle => 'View style';
  @override
  String get viewStyleAuto => 'Auto';
  @override
  String get viewStyleBalanced => 'Balanced';
  @override
  String get viewStyleWide => 'Wide';
  @override
  String get viewStyleCompact => 'Compact';
  @override
  String get browserViewModeTitle => 'Browser view';
  @override
  String get browserViewModeList => 'List';
  @override
  String get browserViewModeGrid => 'Grid';
  @override
  String get recycleBinTitle => 'Recycle bin';
  @override
  String get recycleBinDefault => 'Move to recycle bin by default';
  @override
  String get recycleBinConfirm => 'Confirm before delete';
  @override
  String get sizeUnitTitle => 'File size unit';
  @override
  String get sizeUnitAuto => 'Auto';
  @override
  String get sizeUnitBytes => 'B';
  @override
  String get sizeUnitKb => 'KB';
  @override
  String get sizeUnitMb => 'MB';
  @override
  String get sizeUnitGb => 'GB';
  @override
  String get dateFormatTitle => 'Date format';
  @override
  String get fontSizeFactorTitle => 'Text size';
  @override
  String get hiddenCategoriesTitle => 'Hide home screen cards';
  @override
  String get showAllCategories => 'Show all';
  @override
  String get deviceModeTitle => 'Device mode';
  @override
  String get deviceModePhone => 'Phone-Tablet';
  @override
  String get deviceModeTv => 'TV';
  @override
  String get deviceModeAuto => 'Auto';
  @override
  String get permissionsTitle => 'Permissions';
  @override
  String get permissionsGrant => 'Grant';
  @override
  String get permissionsAllFiles => 'Access all files';
  @override
  String get permissionsMedia => 'Media access';
  @override
  String get permissionsContinue => 'Continue';
  @override
  String get updateTitle => 'Update';
  @override
  String get updateChecking => 'Checking…';
  @override
  String get updateAvailable => 'New version available';
  @override
  String get updateNoUpdate => 'No update';
  @override
  String get updateDownload => 'Download';
  @override
  String get updateInstall => 'Install';
  @override
  String get updateSkip => 'Skip';
  @override
  String get updateCheckAction => '🔄 Check for updates';
  @override
  String get aboutTitle => 'ℹ️ About';
  @override
  String aboutVersion(String version) => 'Version: $version';
  @override
  String get aboutDeveloper => 'Developer';
  @override
  String get aboutDescription =>
      'This application was designed and developed by Murat AKAY.';
  @override
  String get aboutCopyright =>
      '© 2026 All rights reserved. Prepared for sideload / local distribution.';

  // ── Ortak eylemler ──
  @override
  String get continueAction => 'Continue';
  @override
  String get cancelAction => 'Cancel';
  @override
  String get okAction => 'OK';
  @override
  String get deleteAction => 'Delete';
  @override
  String get editAction => 'Edit';
  @override
  String get renameAction => 'Rename';
  @override
  String get copyAction => 'Copy';
  @override
  String get moveAction => 'Move';
  @override
  String get shareAction => 'Share';
  @override
  String get uploadAction => 'Upload';
  @override
  String get downloadAction => 'Download';
  @override
  String get saveAction => 'Save';
  @override
  String get selectAllAction => 'Select all';
  @override
  String get refreshAction => 'Refresh';
  @override
  String get backAction => 'Back';
  @override
  String get closeAction => 'Close';
  @override
  String get confirmAction => 'Confirm';

  // ── Dosya tarayıcı ──
  @override
  String get browserTitle => 'Files';
  @override
  String get emptyFolder => 'Empty Folder';
  @override
  String get noResults => 'No results found';
  @override
  String get folderSuffix => 'items';
  @override
  String get sortTitle => 'Sort';
  @override
  String get sortName => 'Name';
  @override
  String get sortDate => 'Date modified';
  @override
  String get sortAscending => 'Ascending';
  @override
  String get sortDescending => 'Descending';
  @override
  String get searchHint => 'Search…';
  @override
  String get selectAction => 'Select';
  @override
  String get deselectAction => 'Deselect';

  // ── Dosya işlemleri ──
  @override
  String get fileCopy => 'Copy';
  @override
  String get fileMove => 'Move';
  @override
  String get fileDelete => 'Delete';
  @override
  String get fileRename => 'Rename';
  @override
  String get fileNewFolder => 'New folder';
  @override
  String get fileOpenWith => 'Open with';
  @override
  String get fileProperties => 'Properties';
  @override
  String get fileCompress => 'Compress';
  @override
  String get fileExtract => 'Extract';
  @override
  String get fileVault => 'Move to vault';
  @override
  String get fileChmod => 'Change permissions (chmod)';

  // ── Uyarılar ve onaylar ──
  @override
  String get confirmDeleteTitle => 'Confirm delete';
  @override
  String get confirmDeleteMessage => 'Are you sure you want to delete this file?';
  @override
  String get deletedSuccessfully => 'Deleted.';
  @override
  String get errorOccurred => 'An error occurred.';
  @override
  String get connectionFailed => 'Connection failed.';
  @override
  String get connectionSuccessful => 'Connection successful.';
  @override
  String get operationCancelled => 'Operation cancelled.';
  @override
  String get accessDenied => 'Access denied.';

  // ── Medya ──
  @override
  String get imagesTitle => 'Images';
  @override
  String get videosTitle => 'Videos';
  @override
  String get audioTitle => 'Audio';
  @override
  String get documentsTitle => 'Documents';
  @override
  String get downloadsTitle => 'Downloads';
  @override
  String get recentFilesTitle => 'Recent Files';
  @override
  String get appsTitle => 'Apps';
  @override
  String get storageAnalysisTitle => 'Storage Analysis';
  @override
  String get vaultTitle => 'Vault';
  @override
  String get networkAccessTitle => 'Network access';
  @override
  String get cloudAdvancedTitle => 'Cloud connections';

  // ── Kasa ──
  @override
  String get vaultCreatePin => 'Create PIN';
  @override
  String get vaultEnterPin => 'Enter PIN';
  @override
  String get vaultConfirmPin => 'Confirm PIN';
  @override
  String get vaultUnlock => 'Unlock';
  @override
  String get vaultLocked => 'Vault locked';
  @override
  String get vaultLockout =>
      'Too many failed attempts. Please try again later.';
  @override
  String get vaultExport => 'Export';
  @override
  String get vaultImport => 'Import';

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
  String get addConnection => 'Add connection';
  @override
  String get editConnection => 'Edit connection';
  @override
  String get testConnection => 'Test';
  @override
  String get connectionName => 'Connection name';
  @override
  String get connectionHost => 'Server (host / IP)';
  @override
  String get connectionPort => 'Port';
  @override
  String get connectionUsername => 'Username';
  @override
  String get connectionPassword => 'Password';
  @override
  String get connectionStartPath => 'Start path';
  @override
  String get connectionShare => 'Share name';
  @override
  String get connectionUseTls => 'FTPS (AUTH TLS + PROT P)';
  @override
  String get connectionTlsSubtitle =>
      'Control and data channels encrypted with TLS';
}
