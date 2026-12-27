import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_localizations.dart';
import '../providers/settings_provider.dart';
import '../services/auth_service.dart';
import '../services/update_service.dart';
import '../utils/formats.dart';
import '../utils/tv_ui.dart';
import '../widgets/appearance_picker.dart';
import '../widgets/tv_focusable.dart';
import '../widgets/update_dialog.dart';

/// Görünüm (görsel preset) seçimi: yazı, ikon, köşe ve arka plan birlikte.
Future<void> pickAppearance(
  BuildContext context,
  SettingsProvider settings,
) async {
  final appearance = await showAppearanceDialog(
    context,
    selected: settings.appearance,
  );
  if (appearance != null) settings.appearance = appearance;
}

/// Ana ekran kartı kapalı; gelişmiş kullanıcılar Ayarlar'dan açabilir.
Future<void> openCloudAdvanced(BuildContext context) async {
  final go = await showDialog<bool>(
    context: context,
    builder: (ctx) {
      final l10n = AppLocalizations.of(ctx);
      return AlertDialog(
        title: Text(l10n.cloudAdvancedTitle),
        content: const Text(
          'Google Drive, Dropbox, OneDrive ve Box için kendi ücretsiz '
          'geliştirici istemci kimliğinizi oluşturup uygulamaya yapıştırmanız '
          'gerekir.\n\n'
          'Google Drive "drive" kapsamı restricted olduğu için genel yayın '
          'doğrulaması (CASA) tamamlanmadan ana ekranda kart gösterilmez. '
          'Bu ekran ileri düzey kullanım içindir.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.cancelAction),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.continueAction),
          ),
        ],
      );
    },
  );
  if (go == true && context.mounted) {
    await Navigator.of(context).pushNamed('/cloud');
  }
}

/// Tema seçimi: sistem / açık / koyu.
Future<void> pickTheme(
  BuildContext context,
  SettingsProvider settings,
) async {
  final mode = await showDialog<ThemeMode>(
    context: context,
    builder: (context) => SimpleDialog(
      title: const Text('Tema seçin'),
      children: [
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final m in ThemeMode.values)
              RadioListTile<ThemeMode>(
                groupValue: settings.themeMode,
                onChanged: (v) {
                  if (v != null) Navigator.of(context).pop(v);
                },
                title: Text(switch (m) {
                  ThemeMode.system => 'Sistem',
                  ThemeMode.light => 'Açık',
                  ThemeMode.dark => 'Koyu',
                }),
                value: m,
              ),
          ],
        ),
      ],
    ),
  );
  if (mode != null) settings.themeMode = mode;
}

/// Arayüz modu: otomatik / TV / telefon-tablet.
Future<void> pickUiMode(
  BuildContext context,
  SettingsProvider settings,
) async {
  const labels = {
    'auto': 'Otomatik (TV algılanırsa TV arayüzü)',
    'tv': 'TV (kumanda odaklı büyük kartlar)',
    'phone': 'Telefon / tablet',
  };
  final mode = await showDialog<String>(
    context: context,
    builder: (context) => SimpleDialog(
      title: const Text('Arayüz modu'),
      children: [
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final m in labels.entries)
              RadioListTile<String>(
                groupValue: settings.tvMode,
                onChanged: (v) {
                  if (v != null) Navigator.of(context).pop(v);
                },
                title: Text(m.value),
                value: m.key,
              ),
          ],
        ),
      ],
    ),
  );
  if (mode != null) settings.tvMode = mode;
}

/// Arayüz dili: cihaz dili / Türkçe / İngilizce.
Future<void> pickLocale(
  BuildContext context,
  SettingsProvider settings,
) async {
  final value = await showDialog<String>(
    context: context,
    builder: (context) => SimpleDialog(
      title: const Text('Uygulama dili'),
      children: [
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RadioListTile<String>(
              groupValue: settings.localeCode ?? 'system',
              onChanged: (v) {
                if (v != null) Navigator.of(context).pop(v);
              },
              title: const Text('Cihaz dili (otomatik)'),
              value: 'system',
            ),
            RadioListTile<String>(
              groupValue: settings.localeCode ?? 'system',
              onChanged: (v) {
                if (v != null) Navigator.of(context).pop(v);
              },
              title: const Text('Türkçe'),
              value: 'tr',
            ),
            RadioListTile<String>(
              groupValue: settings.localeCode ?? 'system',
              onChanged: (v) {
                if (v != null) Navigator.of(context).pop(v);
              },
              title: const Text('English'),
              value: 'en',
            ),
          ],
        ),
      ],
    ),
  );
  if (value != null) settings.localeCode = value;
}

/// Görünüm düzeni seçimi: dikey/yatay sütun sayısı.
Future<void> pickViewStyle(
  BuildContext context,
  SettingsProvider settings,
) async {
  const labels = <String, String>{
    'auto': 'Otomatik (cihaz genişliğine göre)',
    'large': 'Büyük kartlar — dikey 2 / yatay 3',
    'medium': 'Dengeli — dikey 3 / yatay 4',
    'small': 'Sıkışık — dikey 4 / yatay 6',
  };
  final style = await showDialog<String>(
    context: context,
    builder: (context) => SimpleDialog(
      title: const Text('Görünüm düzeni'),
      children: [
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final m in labels.entries)
              RadioListTile<String>(
                groupValue: settings.viewStyle,
                onChanged: (v) {
                  if (v != null) Navigator.of(context).pop(v);
                },
                title: Text(m.value),
                value: m.key,
              ),
          ],
        ),
      ],
    ),
  );
  if (style != null) settings.viewStyle = style;
}

/// Dosya boyutu birimi: B / KB / MB / GB.
Future<void> pickSizeUnit(
  BuildContext context,
  SettingsProvider settings,
) async {
  const units = ['B', 'KB', 'MB', 'GB'];
  final unit = await showDialog<String>(
    context: context,
    builder: (context) => SimpleDialog(
      title: const Text('Dosya boyutu birimi'),
      children: [
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final u in units)
              RadioListTile<String>(
                groupValue: settings.sizeUnit,
                onChanged: (v) {
                  if (v != null) Navigator.of(context).pop(v);
                },
                title: Text(u),
                value: u,
              ),
          ],
        ),
      ],
    ),
  );
  if (unit != null) settings.sizeUnit = unit;
}

/// Tarih biçimi seçimi.
Future<void> pickDateFormat(
  BuildContext context,
  SettingsProvider settings,
) async {
  final pattern = await showDialog<String>(
    context: context,
    builder: (context) => SimpleDialog(
      title: const Text('Tarih biçimi'),
      children: [
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final p in Formats.datePatterns)
              RadioListTile<String>(
                groupValue: settings.datePattern,
                onChanged: (v) {
                  if (v != null) Navigator.of(context).pop(v);
                },
                title: Text(p.label),
                value: p.pattern,
              ),
          ],
        ),
      ],
    ),
  );
  if (pattern != null) settings.datePattern = pattern;
}

/// Bellek dolu uyarı yüzdesi.
Future<void> pickWarnPercent(
  BuildContext context,
  SettingsProvider settings,
) async {
  final value = await showDialog<int>(
    context: context,
    builder: (context) => SimpleDialog(
      title: const Text('Uyarı eşiği'),
      children: [
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final p in [80, 85, 90, 95, 98, 99])
              RadioListTile<int>(
                groupValue: settings.storageWarnPercent,
                onChanged: (v) {
                  if (v != null) Navigator.of(context).pop(v);
                },
                title: Text('%$p'),
                value: p,
              ),
          ],
        ),
      ],
    ),
  );
  if (value != null) settings.storageWarnPercent = value;
}

/// Çift bölme genişlik eşiği.
Future<void> pickDualPaneWidth(
  BuildContext context,
  SettingsProvider settings,
) async {
  final value = await showDialog<int>(
    context: context,
    builder: (context) => SimpleDialog(
      title: const Text('Çift bölme eşiği'),
      children: [
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final w in [600, 720, 900, 1024])
              RadioListTile<int>(
                groupValue: settings.dualPaneMinWidth,
                onChanged: (v) {
                  if (v != null) Navigator.of(context).pop(v);
                },
                title: Text('$w px${w == 600 ? ' (telefon yatay)' : ''}'),
                value: w,
              ),
          ],
        ),
      ],
    ),
  );
  if (value != null) settings.dualPaneMinWidth = value;
}

/// Sürükle-bırak eylemi: sor / kopyala / taşı.
Future<void> pickDropAction(
  BuildContext context,
  SettingsProvider settings,
) async {
  final value = await showDialog<String>(
    context: context,
    builder: (context) => SimpleDialog(
      title: const Text('Sürükle-bırak eylemi'),
      children: [
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RadioListTile<String>(
              groupValue: settings.dropAction,
              onChanged: (v) {
                if (v != null) Navigator.of(context).pop(v);
              },
              title: const Text('Her seferinde sor'),
              value: 'ask',
            ),
            RadioListTile<String>(
              groupValue: settings.dropAction,
              onChanged: (v) {
                if (v != null) Navigator.of(context).pop(v);
              },
              title: const Text('Her zaman kopyala'),
              value: 'copy',
            ),
            RadioListTile<String>(
              groupValue: settings.dropAction,
              onChanged: (v) {
                if (v != null) Navigator.of(context).pop(v);
              },
              title: const Text('Her zaman taşı'),
              value: 'move',
            ),
          ],
        ),
      ],
    ),
  );
  if (value != null) settings.dropAction = value;
}

/// Makay Cleaner’daki “🔄 Güncelleme kontrol et” satırı.
class UpdateCheckTile extends StatefulWidget {
  const UpdateCheckTile({super.key});

  @override
  State<UpdateCheckTile> createState() => _UpdateCheckTileState();
}

class _UpdateCheckTileState extends State<UpdateCheckTile> {
  bool _checking = false;
  String? _status;
  bool _isError = false;
  final _statusKey = GlobalKey();

  Future<void> _run() async {
    if (_checking) return;
    setState(() {
      _checking = true;
      _status = 'Güncelleme kontrol ediliyor…';
      _isError = false;
    });

    _revealStatus();
    try {
      final info = await UpdateService.check();
      if (!mounted) return;
      if (info == null) {
        setState(() {
          _checking = false;
          _status = 'Uygulama güncel';
          _isError = false;
        });
        _revealStatus(snack: 'Uygulama güncel');
      } else {
        setState(() {
          _checking = false;
          _status = 'Yeni sürüm: ${info.version}';
          _isError = false;
        });
        _revealStatus(snack: 'Yeni sürüm: ${info.version}');
        await showUpdateDialog(context, info);
      }
    } catch (e) {
      if (!mounted) return;
      var detail = e.toString();
      if (detail.startsWith('StateError: ')) {
        detail = detail.substring('StateError: '.length);
      }
      if (detail.startsWith('Exception: ')) {
        detail = detail.substring('Exception: '.length);
      }
      if (detail.length > 280) detail = '${detail.substring(0, 280)}…';
      setState(() {
        _checking = false;
        _status = 'Kontrol başarısız: $detail';
        _isError = true;
      });
      _revealStatus(snack: 'Kontrol başarısız: $detail', error: true);
    }
  }

  /// TV overscan / kaydırma: durum satırını görünür yap; TV'de SnackBar da göster.
  void _revealStatus({String? snack, bool error = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ctx = _statusKey.currentContext;
      if (ctx != null && ctx.mounted) {
        Scrollable.ensureVisible(
          ctx,
          alignment: 0.4,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
        );
      }
      if (snack == null || !TvUi.enabled(context)) return;
      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: Text(snack),
          backgroundColor: error ? Theme.of(context).colorScheme.error : null,
          duration: const Duration(seconds: 4),
          behavior: SnackBarBehavior.floating,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return TvFocusable(
      onActivate: _checking ? null : _run,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton(
              onPressed: _checking ? null : _run,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF1565C0),
                minimumSize: const Size.fromHeight(56),
              ),
              child: DefaultTextStyle.merge(
                style: theme.textTheme.titleMedium,
                child: Text(
                  _checking
                      ? AppLocalizations.of(context).updateChecking
                      : AppLocalizations.of(context).updateCheckAction,
                ),
              ),
            ),
            if (_status != null) ...[
              const SizedBox(height: 8),
              KeyedSubtree(
                key: _statusKey,
                child: Text(
                  _status!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: _isError
                        ? theme.colorScheme.error
                        : theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Uygulama kilidi + biyometri ayarları (stateful — Async tercihler).
class AppLockSettings extends StatefulWidget {
  const AppLockSettings({super.key});

  @override
  State<AppLockSettings> createState() => _AppLockSettingsState();
}

class _AppLockSettingsState extends State<AppLockSettings> {
  bool _loading = true;
  bool _enabled = false;
  bool _hasPin = false;
  bool _bio = false;
  bool _vaultBio = false;
  bool _canBio = false;
  int _timeout = 0;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final enabled = await AuthService.isEnabled;
    final hasPin = await AuthService.hasPin;
    final bio = await AuthService.biometricsEnabled;
    final vaultBio = await AuthService.vaultBiometricsEnabled;
    final can = await AuthService.canUseBiometrics();
    final timeout = await AuthService.timeoutSeconds;
    if (!mounted) return;
    setState(() {
      _enabled = enabled;
      _hasPin = hasPin;
      _bio = bio;
      _vaultBio = vaultBio;
      _canBio = can;
      _timeout = timeout;
      _loading = false;
    });
  }

  /// PIN soran diyalog. Oluşturulan controller'lar diyalog kapandığında
  /// dispose edilir (aksi halde her çağrı 2 ChangeNotifier sızdırır).
  Future<String?> _askPin({required String title, String? confirmLabel}) async {
    final c1 = TextEditingController();
    final c2 = TextEditingController();
    try {
      return await _showPinDialog(
        title: title,
        confirmLabel: confirmLabel,
        c1: c1,
        c2: c2,
      );
    } finally {
      c1.dispose();
      c2.dispose();
    }
  }

  Future<String?> _showPinDialog({
    required String title,
    required String? confirmLabel,
    required TextEditingController c1,
    required TextEditingController c2,
  }) {
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: c1,
              obscureText: true,
              keyboardType: TextInputType.number,
              maxLength: AuthService.pinMax,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'PIN',
                border: OutlineInputBorder(),
              ),
            ),
            if (confirmLabel != null) ...[
              const SizedBox(height: 12),
              TextField(
                controller: c2,
                obscureText: true,
                keyboardType: TextInputType.number,
                maxLength: AuthService.pinMax,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(
                  labelText: confirmLabel,
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () {
              final a = c1.text.trim();
              if (a.length < AuthService.pinMin) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'PIN en az ${AuthService.pinMin} haneli olmalı',
                    ),
                  ),
                );
                return;
              }
              if (confirmLabel != null && a != c2.text.trim()) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('PIN tekrarları uyuşmuyor')),
                );
                return;
              }
              Navigator.pop(context, a);
            },
            child: const Text('Tamam'),
          ),
        ],
      ),
    );
  }

  Future<void> _toggleLock(bool value) async {
    if (value) {
      if (!_hasPin) {
        final pin = await _askPin(
          title: 'Uygulama kilidi PIN\'i',
          confirmLabel: 'PIN tekrar',
        );
        if (pin == null) return;
        try {
          await AuthService.setPin(pin);
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text('$e')));
          }
          return;
        }
      }
      await AuthService.setEnabled(true);
      AuthService.markUnlocked();
    } else {
      final pin = await _askPin(title: 'Kilidi kapatmak için PIN');
      if (pin == null) return;
      if (!await AuthService.verifyPin(pin)) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('PIN hatalı')));
        }
        return;
      }
      await AuthService.setEnabled(false);
    }
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const ListTile(
        title: Text('Uygulama kilidi'),
        trailing: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    return Column(
      children: [
        SwitchListTile(
          title: const Text('Uygulama kilidi'),
          subtitle: const Text(
            'Açılışta ve arka plandan dönüşte PIN/biyometri',
          ),
          secondary: const Icon(Icons.lock_rounded),
          value: _enabled,
          onChanged: _toggleLock,
        ),
        if (_enabled) ...[
          ListTile(
            title: const Text('PIN değiştir'),
            leading: const Icon(Icons.pin_rounded),
            onTap: () async {
              final old = await _askPin(title: 'Mevcut PIN');
              if (old == null || !mounted) return;
              if (!await AuthService.verifyPin(old)) {
                if (!mounted) return;
                ScaffoldMessenger.of(this.context)
                    .showSnackBar(const SnackBar(content: Text('PIN hatalı')));
                return;
              }
              if (!mounted) return;
              final neu = await _askPin(
                title: 'Yeni PIN',
                confirmLabel: 'Yeni PIN tekrar',
              );
              if (neu == null || !mounted) return;
              await AuthService.setPin(neu);
              if (!mounted) return;
              ScaffoldMessenger.of(
                this.context,
              ).showSnackBar(const SnackBar(content: Text('PIN güncellendi')));
              await _reload();
            },
          ),
          ListTile(
            title: const Text('Kilit zaman aşımı'),
            subtitle: Text(switch (_timeout) {
              0 => 'Hemen (arka plana gidince)',
              30 => '30 saniye',
              60 => '1 dakika',
              300 => '5 dakika',
              _ => '$_timeout sn',
            }),
            leading: const Icon(Icons.timer_rounded),
            onTap: () async {
              final v = await showDialog<int>(
                context: context,
                builder: (context) => SimpleDialog(
                  title: const Text('Zaman aşımı'),
                  children: [
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        RadioListTile<int>(
                          groupValue: _timeout,
                          onChanged: (x) {
                            if (x != null) Navigator.pop(context, x);
                          },
                          title: const Text('Hemen'),
                          value: 0,
                        ),
                        RadioListTile<int>(
                          groupValue: _timeout,
                          onChanged: (x) {
                            if (x != null) Navigator.pop(context, x);
                          },
                          title: const Text('30 saniye'),
                          value: 30,
                        ),
                        RadioListTile<int>(
                          groupValue: _timeout,
                          onChanged: (x) {
                            if (x != null) Navigator.pop(context, x);
                          },
                          title: const Text('1 dakika'),
                          value: 60,
                        ),
                        RadioListTile<int>(
                          groupValue: _timeout,
                          onChanged: (x) {
                            if (x != null) Navigator.pop(context, x);
                          },
                          title: const Text('5 dakika'),
                          value: 300,
                        ),
                      ],
                    ),
                  ],
                ),
              );
              if (v != null) {
                await AuthService.setTimeoutSeconds(v);
                await _reload();
              }
            },
          ),
          SwitchListTile(
            title: const Text('Biyometri (uygulama kilidi)'),
            subtitle: Text(
              _canBio
                  ? 'Parmak izi / yüz ile kilit aç'
                  : 'Bu cihazda biyometri yok veya kayıtlı değil',
            ),
            secondary: const Icon(Icons.fingerprint_rounded),
            value: _bio && _canBio,
            onChanged: !_canBio
                ? null
                : (v) async {
                    await AuthService.setBiometricsEnabled(v);
                    await _reload();
                  },
          ),
        ],
        SwitchListTile(
          title: const Text('Biyometri (kasa)'),
          subtitle: Text(
            _canBio
                ? 'Kasa PIN yerine parmak izi / yüz'
                : 'Bu cihazda biyometri yok veya kayıtlı değil',
          ),
          secondary: const Icon(Icons.fingerprint_outlined),
          value: _vaultBio && _canBio,
          onChanged: !_canBio
              ? null
              : (v) async {
                  await AuthService.setVaultBiometricsEnabled(v);
                  await _reload();
                },
        ),
      ],
    );
  }
}
