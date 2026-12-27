import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_tr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('tr'),
  ];

  // ── Uygulama başlığı ──
  String get appTitle;

  // ── Ayarlar ──
  String get settingsTitle;
  String get settingsSubtitle;
  String get themeTitle;
  String get themeLight;
  String get themeDark;
  String get themeSystem;
  String get languageTitle;
  String get languageSystem;
  String get languageTurkish;
  String get languageEnglish;
  String get appearanceTitle;
  String get appearanceClassic;
  String get appearanceSimple;
  String get appearanceVivid;
  String get appearanceTech;
  String get appearanceLarge;
  String get dynamicColorTitle;
  String get viewStyleTitle;
  String get viewStyleAuto;
  String get viewStyleBalanced;
  String get viewStyleWide;
  String get viewStyleCompact;
  String get browserViewModeTitle;
  String get browserViewModeList;
  String get browserViewModeGrid;
  String get recycleBinTitle;
  String get recycleBinDefault;
  String get recycleBinConfirm;
  String get sizeUnitTitle;
  String get sizeUnitAuto;
  String get sizeUnitBytes;
  String get sizeUnitKb;
  String get sizeUnitMb;
  String get sizeUnitGb;
  String get dateFormatTitle;
  String get fontSizeFactorTitle;
  String get hiddenCategoriesTitle;
  String get showAllCategories;
  String get deviceModeTitle;
  String get deviceModePhone;
  String get deviceModeTv;
  String get deviceModeAuto;
  String get permissionsTitle;
  String get permissionsGrant;
  String get permissionsAllFiles;
  String get permissionsMedia;
  String get permissionsContinue;
  String get updateTitle;
  String get updateChecking;
  String get updateAvailable;
  String get updateNoUpdate;
  String get updateDownload;
  String get updateInstall;
  String get updateSkip;
  String get updateCheckAction;
  String get aboutTitle;
  String aboutVersion(String version);
  String get aboutDeveloper;
  String get aboutDescription;
  String get aboutCopyright;

  // ── Ortak eylemler ──
  String get continueAction;
  String get cancelAction;
  String get okAction;
  String get deleteAction;
  String get editAction;
  String get renameAction;
  String get copyAction;
  String get moveAction;
  String get shareAction;
  String get uploadAction;
  String get downloadAction;
  String get saveAction;
  String get selectAllAction;
  String get refreshAction;
  String get backAction;
  String get closeAction;
  String get confirmAction;

  // ── Dosya tarayıcı ──
  String get browserTitle;
  String get emptyFolder;
  String get noResults;
  String get folderSuffix;
  String get sortTitle;
  String get sortName;
  String get sortDate;
  String get sortAscending;
  String get sortDescending;
  String get searchHint;
  String get selectAction;
  String get deselectAction;

  // ── Dosya işlemleri ──
  String get fileCopy;
  String get fileMove;
  String get fileDelete;
  String get fileRename;
  String get fileNewFolder;
  String get fileOpenWith;
  String get fileProperties;
  String get fileCompress;
  String get fileExtract;
  String get fileVault;
  String get fileChmod;

  // ── Uyarılar ve onaylar ──
  String get confirmDeleteTitle;
  String get confirmDeleteMessage;
  String get deletedSuccessfully;
  String get errorOccurred;
  String get connectionFailed;
  String get connectionSuccessful;
  String get operationCancelled;
  String get accessDenied;

  // ── Medya ──
  String get imagesTitle;
  String get videosTitle;
  String get audioTitle;
  String get documentsTitle;
  String get downloadsTitle;
  String get recentFilesTitle;
  String get appsTitle;
  String get storageAnalysisTitle;
  String get vaultTitle;
  String get networkAccessTitle;
  String get cloudAdvancedTitle;

  // ── Kasa ──
  String get vaultCreatePin;
  String get vaultEnterPin;
  String get vaultConfirmPin;
  String get vaultUnlock;
  String get vaultLocked;
  String get vaultLockout;
  String get vaultExport;
  String get vaultImport;

  // ── Ağ ──
  String get ftpTitle;
  String get sftpTitle;
  String get smbTitle;
  String get webdavTitle;
  String get addConnection;
  String get editConnection;
  String get testConnection;
  String get connectionName;
  String get connectionHost;
  String get connectionPort;
  String get connectionUsername;
  String get connectionPassword;
  String get connectionStartPath;
  String get connectionShare;
  String get connectionUseTls;
  String get connectionTlsSubtitle;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'tr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'tr':
      return AppLocalizationsTr();
  }
  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
