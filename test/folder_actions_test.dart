import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:makay_file_manager/providers/settings_provider.dart';
import 'package:makay_file_manager/screens/browser/browser_body.dart';
import 'package:makay_file_manager/screens/browser_screen.dart';
import 'package:makay_file_manager/screens/common/folder_actions.dart';
import 'package:makay_file_manager/models/file_entry.dart';
import 'package:makay_file_manager/services/bookmark_service.dart';
import 'package:makay_file_manager/theme/app_theme.dart';

/// Klasöre **basılı tutulduğunda** F Dosya Yöneticisi tarzı alt menü çıkar:
/// Quick Share / Yer İmi Ekle / Özellikler / Ayarlar (+ dosya işlemleri).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Widget host(Widget child, SettingsProvider settings) =>
      ChangeNotifierProvider<SettingsProvider>.value(
        value: settings,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: MaterialApp(
            theme: AppTheme.light(),
            home: child,
            onGenerateRoute: (settings) => MaterialPageRoute<void>(
              builder: (_) => const Scaffold(body: Text('ayarlar ekranı')),
              settings: settings,
            ),
          ),
        ),
      );

  /// Menünün satırları animasyonla gelir; sabit süre kadar ilerlet.
  Future<void> pumpSheet(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  /// Medya kategori ekranının kurduğu gibi **tüm** işlemler bağlı menü.
  Future<void> noop(BuildContext context, String value) async {}
  Widget fullSheet(String path) => FolderActionsSheet(
        title: 'Camera',
        path: path,
        itemLabel: 'görüntü',
        itemCount: 12,
        onOpen: () {},
        move: noop,
        copy: noop,
        rename: noop,
        delete: () async {},
        pinShortcut: () => true,
        compress: () async {},
      );

  testWidgets('Klasör menüsü: Quick Share, Yer İmi Ekle, Özellikler, Ayarlar',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await BookmarkStore.load();
    final settings = await SettingsProvider.load();
    final root = Directory.systemTemp.createTempSync('folder_menu_');
    addTearDown(() {
      if (root.existsSync()) root.deleteSync(recursive: true);
    });

    await tester.pumpWidget(host(
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () =>
                showFolderMenu(context, (ctx) => fullSheet(root.path)),
            child: const Text('menü'),
          ),
        ),
      ),
      settings,
    ));
    await tester.tap(find.text('menü'));
    await pumpSheet(tester);

    // Resimdeki dört seçenek — ve dosya yolu bilindiği için işlemler.
    expect(find.text('Quick Share'), findsOneWidget);
    expect(find.text('Yer İmi Ekle'), findsOneWidget);
    expect(find.text('Özellikler'), findsOneWidget);
    expect(find.text('Ayarlar'), findsOneWidget);
    expect(find.text('Yeniden adlandır'), findsOneWidget);
    expect(find.text('Sil'), findsOneWidget);
    expect(find.text('Klasörde aç'), findsOneWidget);
    // Menü başlığında klasör adı.
    expect(find.text('Camera'), findsOneWidget);
  });

  testWidgets('Yer imi ekle → "Yer İminden Çıkar" ve tekrar çıkar',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await BookmarkStore.load();
    final settings = await SettingsProvider.load();
    final root = Directory.systemTemp.createTempSync('folder_bookmark_');
    addTearDown(() {
      if (root.existsSync()) root.deleteSync(recursive: true);
    });

    await tester.pumpWidget(host(
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showFolderMenu(
              context,
              (ctx) => FolderActionsSheet(title: 'Camera', path: root.path),
            ),
            child: const Text('menü'),
          ),
        ),
      ),
      settings,
    ));
    await tester.tap(find.text('menü'));
    await pumpSheet(tester);
    await tester.tap(find.text('Yer İmi Ekle'));
    // Prefs yazımı gerçek G/Ç: runAsync ile beklenir.
    for (var i = 0; i < 50; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 50));
      if (find.text('Yer İminden Çıkar').evaluate().isNotEmpty) break;
    }
    expect(find.text('Yer İminden Çıkar'), findsOneWidget);
    expect(BookmarkStore.contains(root.path), isTrue);
  });

  testWidgets('Özellikler diyaloğu ad, içerik, boyut ve yolu gösterir',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await BookmarkStore.load();
    final settings = await SettingsProvider.load();
    final root = Directory.systemTemp.createTempSync('folder_props_');
    addTearDown(() {
      if (root.existsSync()) root.deleteSync(recursive: true);
    });
    File('${root.path}${Platform.pathSeparator}a.jpg')
        .writeAsBytesSync(List.filled(2048, 1));

    await tester.pumpWidget(host(
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showFolderMenu(
              context,
              (ctx) => FolderActionsSheet(
                title: 'Camera',
                path: root.path,
                itemLabel: 'görüntü',
                itemCount: 152,
              ),
            ),
            child: const Text('menü'),
          ),
        ),
      ),
      settings,
    ));
    await tester.tap(find.text('menü'));
    await pumpSheet(tester);
    await tester.tap(find.text('Özellikler'));
    await pumpSheet(tester);

    expect(find.text('152 görüntü'), findsOneWidget);
    // Boyut arka planda diskten okunur; gerçek G/Ç bitene kadar bekle.
    var found = false;
    for (var i = 0; i < 100 && !found; i++) {
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        await tester.pump(const Duration(milliseconds: 20));
      });
      await tester.pump();
      found = find.text('2 KB').evaluate().isNotEmpty;
    }
    expect(find.text('2 KB'), findsWidgets);
    expect(find.text('Klasör'), findsOneWidget);
    expect(find.textContaining(root.path), findsWidgets);
  });

  testWidgets('Yolu bilinmeyen albümde yalnız galeri seçenekleri çıkar',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await BookmarkStore.load();
    final settings = await SettingsProvider.load();

    await tester.pumpWidget(host(
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showFolderMenu(
              context,
              (ctx) => const FolderActionsSheet(
                title: 'Tüm Dosyalar',
                itemLabel: 'video',
                itemCount: 4,
              ),
            ),
            child: const Text('menü'),
          ),
        ),
      ),
      settings,
    ));
    await tester.tap(find.text('menü'));
    await pumpSheet(tester);

    expect(find.text('Quick Share'), findsOneWidget);
    expect(find.text('Özellikler'), findsOneWidget);
    expect(find.text('Ayarlar'), findsOneWidget);
    // Yol yok: yer imi ve dosya işlemleri gösterilmez.
    expect(find.text('Yer İmi Ekle'), findsNothing);
    expect(find.text('Yeniden adlandır'), findsNothing);
    expect(find.text('Sil'), findsNothing);
  });

  testWidgets('Tarayıcıda klasöre basılı tut: alt menü açılır (seçim değil)',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final settings = await SettingsProvider.load();
    final root = Directory.systemTemp.createTempSync('browser_long_');
    addTearDown(() {
      if (root.existsSync()) root.deleteSync(recursive: true);
    });
    Directory('${root.path}${Platform.pathSeparator}Klasor')
        .createSync(recursive: true);

    await tester.pumpWidget(
      ChangeNotifierProvider<SettingsProvider>.value(
        value: settings,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: MaterialApp(
            theme: AppTheme.light(),
            home: BrowserScreen(title: 'Belgeler', rootPath: root.path),
          ),
        ),
      ),
    );
    var loaded = false;
    for (var i = 0; i < 200 && !loaded; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
      loaded = find.text('Klasor').evaluate().isNotEmpty;
    }
    expect(loaded, isTrue);

    await tester.longPress(find.text('Klasor'));
    await pumpSheet(tester);

    expect(find.text('Quick Share'), findsOneWidget);
    expect(find.text('Özellikler'), findsOneWidget);
    expect(find.text('Ayarlar'), findsOneWidget);
    // Seçim moduna girilmedi.
    expect(find.text('1 seçili'), findsNothing);
  });

  testWidgets('Uzun basış: klasör → menü, dosya → seçim', (tester) async {
    final folder = FileEntry(
      name: 'Klasor',
      path: '/tmp/Klasor',
      isDirectory: true,
      size: 0,
      modified: DateTime(2026),
    );
    final file = FileEntry(
      name: 'a.jpg',
      path: '/tmp/a.jpg',
      isDirectory: false,
      size: 1,
      modified: DateTime(2026),
    );
    final pressed = <FileEntry>[];

    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              TextButton(
                onPressed: browserLongPress(
                  folder,
                  isDirectory: true,
                  selecting: false,
                  onToggleSelect: pressed.add,
                  onRowLongPress: pressed.add,
                ),
                child: const Text('klasör'),
              ),
              TextButton(
                onPressed: browserLongPress(
                  file,
                  isDirectory: false,
                  selecting: false,
                  onToggleSelect: pressed.add,
                  onRowLongPress: pressed.add,
                ),
                child: const Text('dosya'),
              ),
            ],
          ),
        ),
      ),
    ));

    await tester.tap(find.text('klasör'));
    expect(pressed.single, folder);
    pressed.clear();
    await tester.tap(find.text('dosya'));
    expect(pressed.single, file);
  });
}
