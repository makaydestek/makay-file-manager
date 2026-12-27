import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ftpconnect/ftpconnect.dart';

import 'remote_service.dart';

/// Kalıcı FTP/FTPS oturumu — F Dosya Yöneticisi tarzı hızlı/stabil gezinme.
///
/// Kritik noktalar (F-FM ile aynı mantık):
/// 1. Kontrol kanalı açık kalır (her klasörde yeniden LOGIN yok).
/// 2. Tüm komutlar **tek kuyrukta** (küçük resim RETR ile LIST çakışmaz).
/// 3. PASV adresi 0.0.0.0 / yanlış IP ise kontrol bağlantı host'u kullanılır.
/// 4. MLSD → LIST yedeği; `total` ve bozuk satırlar atlanır.
/// 5. Dizin listesi kısa süreli önbellekte tutulur (geri navigasyon anında).
/// 6. FTPS (AUTH TLS + PROT P): kontrol ve veri kanalları şifrelenir.
class FtpSession {
  FtpSession._(this._socket, this._iterator, this.location, this._peerHost,
      this._useTls);

  /// Kontrol soketi (FTPS'te TLS sonrası güvenli soket olur).
  Socket _socket;

  /// Soket akışının yineleyicisi (TLS sonrası yeniden oluşturulur).
  StreamIterator<List<int>> _iterator;
  final RemoteLocation location;

  /// Kontrol soketinin bağlandığı gerçek IP/host (PASV düzeltmesi için).
  final String _peerHost;

  /// FTPS aktif mi? Kontrol ve veri kanalları TLS ile şifrelenir.
  final bool _useTls;

  var _remainder = <int>[];
  String _cwd = '';
  bool _closed = false;

  /// Komut sırası — FTP tek kanallıdır; paralel RETR/LIST bozar.
  Future<void> _chain = Future.value();

  /// Yol → liste önbelleği (geri/ileri gezinmeyi hızlandırır).
  final _listCache = HashMap<String, List<FTPEntry>>();

  /// Önbellek üst sınırı: oturum saatlerce açık kalırsa binlerce klasörün
  /// listesi bellekte birikmesin (LRU benzeri basit tahliye).
  static const int _maxCachedDirs = 60;

  /// Bağlanır, oturumu hazırlar (UTF-8, binary).
  static Future<FtpSession> connect(RemoteLocation loc) async {
    final user = loc.username.trim().isEmpty
        ? 'anonymous'
        : loc.username.trim();
    final pass = loc.username.trim().isEmpty && loc.password.isEmpty
        ? 'guest@'
        : loc.password;
    final host = loc.cleanHost;
    Socket socket;
    if (loc.useTls) {
      socket = await SecureSocket.connect(
        host,
        loc.effectivePort,
        timeout: const Duration(seconds: 15),
      );
    } else {
      socket = await Socket.connect(
        host,
        loc.effectivePort,
        timeout: const Duration(seconds: 15),
      );
    }
    socket.setOption(SocketOption.tcpNoDelay, true);
    final peer = socket.remoteAddress.address;
    final session = FtpSession._(
      socket,
      StreamIterator<List<int>>(socket),
      loc,
      peer.isNotEmpty ? peer : host,
      loc.useTls,
    );
    try {
      await session._readReply(); // 220
      // FTPS (port 990): SecureSocket.connect ile TLS zaten kuruldu.
      if (session._useTls) {
        await session._command('USER $user');
        final passReply = await session._command('PASS $pass');
        if (passReply.code >= 400) {
          throw FTPConnectException('FTPS giriş başarısız', passReply.message);
        }
        // PROT P: veri kanalı da şifrelenir.
        await session._command('PROT P');
      } else {
        await session._command('USER $user');
        final passReply = await session._command('PASS $pass');
        if (passReply.code >= 400) {
          throw FTPConnectException('FTP giriş başarısız', passReply.message);
        }
      }
      try {
        await session._command('OPTS UTF8 ON');
      } catch (_) {}
      await session._command('TYPE I');
      final start = loc.startPath.trim().isEmpty ? '/' : loc.startPath.trim();
      await session._cwdTo(start);
      return session;
    } catch (e) {
      session.destroy();
      rethrow;
    }
  }

  /// Dizin içeriğini listeler. [forceRefresh] true ise önbellek yok sayılır.
  Future<List<FTPEntry>> list(String path, {bool forceRefresh = false}) {
    return _serialized(() async {
      final key = _normalizePath(path);
      if (!forceRefresh) {
        final cached = _listCache[key];
        if (cached != null) return List<FTPEntry>.of(cached);
      }
      await _cwdTo(key);
      List<FTPEntry> entries = const [];
      try {
        final raw = await _dataTransfer('MLSD');
        entries = _withoutDots(_parseLines(raw, preferMlsd: true));
      } catch (_) {
        entries = const [];
      }
      if (entries.isEmpty) {
        final raw = await _dataTransfer('LIST');
        entries = _withoutDots(_parseLines(raw, preferMlsd: false));
      }
      _listCache[key] = entries;
      if (_listCache.length > _maxCachedDirs) {
        _listCache.remove(_listCache.keys.first);
      }
      return List<FTPEntry>.of(entries);
    });
  }

  /// Önbelleği temizler (Yenile).
  void invalidateCache([String? path]) {
    if (path == null) {
      _listCache.clear();
    } else {
      _listCache.remove(_normalizePath(path));
    }
  }

  Future<void> download(String remotePath, File target) {
    return _serialized(() async {
      final (dir, name) = _split(remotePath);
      await _cwdTo(dir);
      await target.parent.create(recursive: true);
      final sink = target.openWrite();
      try {
        await _dataTransferStream('RETR $name', (chunk) => sink.add(chunk));
      } finally {
        await sink.flush();
        await sink.close();
      }
    });
  }

  Future<Uint8List> downloadBytes(String remotePath) {
    return _serialized(() async {
      final (dir, name) = _split(remotePath);
      await _cwdTo(dir);
      final builder = BytesBuilder(copy: false);
      await _dataTransferStream('RETR $name', builder.add);
      return builder.takeBytes();
    });
  }

  Future<void> upload(String remotePath, File source) {
    return _serialized(() async {
      final (dir, name) = _split(remotePath);
      await _cwdTo(dir);
      await _dataTransferStream('STOR $name', (chunk) {}, upload: source);
      invalidateCache(dir);
    });
  }

  Future<void> uploadStream(String remotePath, Stream<List<int>> source) {
    return _serialized(() async {
      final (dir, name) = _split(remotePath);
      await _cwdTo(dir);
      await _dataTransferStream('STOR $name', (_) {}, uploadStream: source);
      invalidateCache(dir);
    });
  }

  FtpReadStream openReadStream(String remotePath, {int offset = 0}) =>
      FtpReadStream._(this, remotePath, offset: offset);

  Future<void> _readToPipe(
    String path,
    StreamController<_FtpPipeChunk> pipe,
    Completer<void> consumerCancelled,
    int offset,
  ) async {
    final (dir, name) = _split(path);
    try {
      await _serialized(() async {
        await _cwdTo(dir);
        await _dataTransferStream('RETR $name', (bytes) async {
          final chunk = _FtpPipeChunk(bytes);
          pipe.add(chunk);
          await Future.any([
            chunk.consumed.future,
            consumerCancelled.future.then<void>((_) {
              throw StateError('FTP aktarım hedefi akışı durdurdu.');
            }),
          ]);
        }, restartOffset: offset);
      });
    } catch (error, stack) {
      if (!pipe.isClosed && !consumerCancelled.isCompleted) {
        pipe.addError(error, stack);
      }
      rethrow;
    } finally {
      if (!pipe.isClosed) await pipe.close();
    }
  }

  /// Copies a remote file to another FTP session without a local temp file.
  /// The bounded one-chunk handoff keeps memory use steady for large files.
  Future<void> copyTo(
    FtpSession destination,
    String sourcePath,
    String destinationPath,
  ) async {
    final consumerCancelled = Completer<void>();
    final pipe = StreamController<_FtpPipeChunk>(
      sync: true,
      onCancel: () {
        if (!consumerCancelled.isCompleted) consumerCancelled.complete();
      },
    );
    final (sourceDir, sourceName) = _split(sourcePath);
    final (targetDir, targetName) = _split(destinationPath);
    final read = _serialized(() async {
      try {
        await _cwdTo(sourceDir);
        await _dataTransferStream('RETR $sourceName', (chunk) async {
          final pending = _FtpPipeChunk(chunk);
          pipe.add(pending);
          await Future.any([
            pending.consumed.future,
            consumerCancelled.future.then<void>((_) {
              throw StateError('FTP kopyalama hedefi aktarımı durdurdu.');
            }),
          ]);
        });
      } catch (error, stack) {
        if (!pipe.isClosed && !consumerCancelled.isCompleted) {
          pipe.addError(error, stack);
        }
        rethrow;
      } finally {
        if (!pipe.isClosed) await pipe.close();
      }
    });
    final write = destination._serialized(() async {
      await destination._cwdTo(targetDir);
      await destination._dataTransferStream(
        'STOR $targetName',
        (_) {},
        uploadChunks: pipe.stream,
      );
      destination.invalidateCache(targetDir);
    });
    try {
      await Future.wait([read, write]);
    } catch (_) {
      try {
        await destination.delete(destinationPath, isDir: false);
      } catch (_) {}
      rethrow;
    }
  }

  Future<void> mkdir(String path) => _simplePathCommand('MKD', path);
  Future<void> delete(String path, {required bool isDir}) =>
      _simplePathCommand(isDir ? 'RMD' : 'DELE', path);

  Future<void> rename(String from, String to) {
    return _serialized(() async {
      final first = await _command('RNFR ${_normalizePath(from)}');
      if (first.code < 300 || first.code >= 400) {
        throw FTPConnectException(
          'Yeniden adlandırma başlatılamadı',
          first.message,
        );
      }
      final result = await _command('RNTO ${_normalizePath(to)}');
      if (result.code >= 400) {
        throw FTPConnectException('Yeniden adlandırılamadı', result.message);
      }
      _listCache.clear();
    });
  }

  Future<void> _simplePathCommand(String command, String path) =>
      _serialized(() async {
        final result = await _command('$command ${_normalizePath(path)}');
        if (result.code >= 400) {
          throw FTPConnectException('FTP $command başarısız', result.message);
        }
        _listCache.clear();
      });

  Future<void> close() async {
    if (_closed) return;
    try {
      await _serialized(() => _command('QUIT'))
          .timeout(const Duration(seconds: 3));
    } catch (_) {}
    destroy();
  }

  void destroy() {
    _closed = true;
    _listCache.clear();
    try {
      _socket.destroy();
    } catch (_) {}
  }

  Future<T> _serialized<T>(Future<T> Function() op) {
    final result = Completer<T>();
    // Önceki hata kuyruğu kilitlemesin (F-FM: komutlar sırayla akar).
    _chain = _chain.catchError((_) {}).then((_) async {
      try {
        _ensureOpen();
        result.complete(await op());
      } catch (e, st) {
        if (!result.isCompleted) result.completeError(e, st);
      }
    });
    return result.future;
  }

  void _ensureOpen() {
    if (_closed) throw FTPConnectException('FTP oturumu kapalı');
  }

  Future<void> _cwdTo(String path) async {
    final normalized = _normalizePath(path);
    if (normalized == _cwd) return;

    var r = await _command('CWD $normalized');
    if (r.code < 400) {
      _cwd = normalized;
      return;
    }

    r = await _command('CWD /');
    if (r.code >= 400) {
      throw FTPConnectException('Kök dizine geçilemedi', r.message);
    }
    _cwd = '/';
    if (normalized == '/') return;

    for (final seg in normalized.split('/').where((s) => s.isNotEmpty)) {
      r = await _command('CWD $seg');
      if (r.code >= 400) {
        throw FTPConnectException('Klasöre girilemedi: $seg', r.message);
      }
      _cwd = _cwd == '/' ? '/$seg' : '$_cwd/$seg';
    }
  }

  static String _normalizePath(String path) {
    var p = path.replaceAll('\\', '/').trim();
    if (p.isEmpty) return '/';
    if (!p.startsWith('/')) p = '/$p';
    while (p.contains('//')) {
      p = p.replaceAll('//', '/');
    }
    if (p.length > 1 && p.endsWith('/')) {
      p = p.substring(0, p.length - 1);
    }
    return p;
  }

  static (String dir, String name) _split(String remotePath) {
    final p = _normalizePath(remotePath);
    final i = p.lastIndexOf('/');
    if (i <= 0) return ('/', p.replaceAll('/', ''));
    final dir = p.substring(0, i);
    final name = p.substring(i + 1);
    return (dir.isEmpty ? '/' : dir, name);
  }

  List<FTPEntry> _withoutDots(List<FTPEntry> entries) => entries
      .where((e) {
        final n = e.name.trim();
        if (n.isEmpty || n == '.' || n == '..') return false;
        // MLSD cdir/pdir bazen isim olarak yol bırakır.
        if (n == './' || n == '../') return false;
        return true;
      })
      .toList(growable: false);

  List<FTPEntry> _parseLines(List<int> raw, {required bool preferMlsd}) {
    final text = _decodeListing(raw);
    final out = <FTPEntry>[];
    for (final line in text.split('\n')) {
      final t = line.replaceAll('\r', '').trim();
      if (t.isEmpty) continue;
      if (t.toLowerCase().startsWith('total ')) continue;
      try {
        if (preferMlsd && t.contains(';') && t.contains('=')) {
          // type=cdir / pdir atla
          final lower = t.toLowerCase();
          if (lower.contains('type=cdir') || lower.contains('type=pdir')) {
            continue;
          }
          out.add(FTPEntry.parse(t, ListCommand.mlsd));
        } else {
          out.add(_parseListLine(t));
        }
      } catch (_) {
        // Bozuk satır atlanır — tüm klasör boş kalmaz.
      }
    }
    return out;
  }

  FTPEntry _parseListLine(String line) {
    try {
      return FTPEntry.parse(line, ListCommand.list);
    } catch (_) {
      final m = RegExp(
        r'^([-ld])\S{9}\s+\d+\s+\S+\s+\S+\s+(\d+)\s+(.+?\d{2}:\d{2}|\w{3}\s+\d+\s+\d{4})\s+(.+)$',
      ).firstMatch(line);
      if (m != null) {
        final isDir = m.group(1) == 'd';
        final size = int.tryParse(m.group(2)!) ?? 0;
        final name = m.group(4)!;
        final fake = isDir
            ? 'type=dir;size=$size; $name'
            : 'type=file;size=$size; $name';
        return FTPEntry.parse(fake, ListCommand.mlsd);
      }
      return FTPEntry.parse(line, ListCommand.nlst);
    }
  }

  String _decodeListing(List<int> raw) {
    try {
      return utf8.decode(raw, allowMalformed: true);
    } catch (_) {
      return latin1.decode(raw, allowInvalid: true);
    }
  }

  Future<List<int>> _dataTransfer(String command) async {
    final builder = BytesBuilder(copy: false);
    await _dataTransferStream(command, builder.add);
    return builder.takeBytes();
  }

  Future<void> _dataTransferStream(
    String command,
    FutureOr<void> Function(List<int> chunk) onChunk, {
    File? upload,
    Stream<_FtpPipeChunk>? uploadChunks,
    Stream<List<int>>? uploadStream,
    int restartOffset = 0,
  }) async {
    // EPSV dene; olmazsa PASV.
    String dataHost = _peerHost;
    late int dataPort;
    var pasv = await _command('EPSV');
    if (pasv.code < 400) {
      final m = RegExp(r'\|\|\|(\d+)\|').firstMatch(pasv.message);
      if (m == null) {
        throw FTPConnectException('EPSV yanıtı çözülemedi', pasv.message);
      }
      dataPort = int.parse(m.group(1)!);
    } else {
      pasv = await _command('PASV');
      if (pasv.code >= 400) {
        throw FTPConnectException('PASV başarısız', pasv.message);
      }
      final parsed = _parsePasv(pasv.message);
      dataPort = parsed.$2;
      dataHost = _fixPasvHost(parsed.$1);
    }

    final Socket data;
    if (_useTls) {
      data = await SecureSocket.connect(
        dataHost,
        dataPort,
        timeout: const Duration(seconds: 25),
      );
    } else {
      data = await Socket.connect(
        dataHost,
        dataPort,
        timeout: const Duration(seconds: 25),
      );
    }
    // FTPS: PROT P ile veri kanalı da şifrelenir (SecureSocket zaten TLS'li).
    if (_useTls) {
      await _command('PROT P');
    }
    _FtpReply? start;
    try {
      var skipRemaining = 0;
      if (restartOffset > 0) {
        final restart = await _command('REST $restartOffset');
        if (restart.code >= 400) {
          // Older FTP servers may not implement REST STREAM. Preserve
          // compatibility by falling back to RETR from byte zero.
          skipRemaining = restartOffset;
        }
      }
      _socket.write('$command\r\n');
      await _socket.flush();
      start = await _readReply();
      if (start.code != 125 && start.code != 150 && start.code >= 400) {
        throw FTPConnectException('Veri kanalı reddedildi', start.message);
      }
      if (upload != null) {
        await for (final chunk in upload.openRead()) {
          data.add(chunk);
          await data.flush();
        }
        await data.flush();
        await data.close();
      } else if (uploadChunks != null) {
        await for (final chunk in uploadChunks) {
          data.add(chunk.bytes);
          await data.flush();
          if (!chunk.consumed.isCompleted) chunk.consumed.complete();
        }
        await data.flush();
        await data.close();
      } else if (uploadStream != null) {
        await for (final chunk in uploadStream) {
          data.add(chunk);
          await data.flush();
        }
        await data.flush();
        await data.close();
      } else {
        await for (final chunk in data) {
          if (skipRemaining >= chunk.length) {
            skipRemaining -= chunk.length;
            continue;
          }
          if (skipRemaining > 0) {
            final remaining = chunk.sublist(skipRemaining);
            skipRemaining = 0;
            await onChunk(remaining);
          } else {
            await onChunk(chunk);
          }
        }
      }
      if (start.code == 125 || start.code == 150) {
        final done = await _readReply();
        if (done.code >= 400) {
          throw FTPConnectException('Aktarım hatası', done.message);
        }
      }
    } catch (_) {
      // A player commonly cancels the previous range request after a seek.
      // Drain the FTP completion reply so the persistent control channel is
      // synchronized before the next REST/RETR pair.
      data.destroy();
      // Yalnızca transfer açıldıysa (125/150) tamamlanma yanıtı beklenir.
      // Hata yanıtında (ör. MLSD → 502) sunucu ikinci yanıt göndermez; orada
      // beklemek StreamIterator'ı bozar ("Already waiting for next").
      final opened = start;
      if (opened != null && (opened.code == 125 || opened.code == 150)) {
        try {
          final reply = await _readReply().timeout(const Duration(seconds: 2));
          // Some servers send 426 and then a final 226 after an aborted RETR.
          if (reply.code >= 400) {
            await _readReply().timeout(const Duration(seconds: 2));
          }
        } catch (_) {}
      }
      rethrow;
    } finally {
      data.destroy();
    }
  }

  /// Veri bağlantısı **her zaman** kontrol bağlantısının gerçek eşine gider.
  ///
  /// Sunucunun PASV/EPSV'de bildirdiği adres yalnızca bilgi olarak okunur:
  /// kötü niyetli/ele geçirilmiş bir sunucu veri kanalını üçüncü taraf bir
  /// adrese yönlendirip SSRF/bounce yapabiliyordu. Yerel NAT ya da 0.0.0.0
  /// döndüren NAS'lar bu sayede de zaten çalışır.
  String _fixPasvHost(String pasvHost) => _peerHost;

  static (String, int) _parsePasv(String message) {
    final m = RegExp(r'(\d+),(\d+),(\d+),(\d+),(\d+),(\d+)')
        .firstMatch(message);
    if (m == null) {
      throw FTPConnectException('PASV yanıtı çözülemedi', message);
    }
    final host = '${m.group(1)}.${m.group(2)}.${m.group(3)}.${m.group(4)}';
    final port = int.parse(m.group(5)!) * 256 + int.parse(m.group(6)!);
    return (host, port);
  }

  Future<_FtpReply> _command(String cmd) async {
    _socket.write('$cmd\r\n');
    await _socket.flush();
    return _readReply();
  }

  Future<_FtpReply> _readReply() async {
    final lines = <String>[];
    while (true) {
      final line = await _readLine();
      if (line.length < 3) continue;
      lines.add(line);
      final code = int.tryParse(line.substring(0, 3));
      if (code == null) continue;
      if (line.length >= 4 && line[3] == '-') continue;
      return _FtpReply(code, lines.join('\n'));
    }
  }

  Future<String> _readLine() async {
    while (true) {
      final nl = _remainder.indexOf(10); // \n
      if (nl >= 0) {
        final lineBytes = _remainder.sublist(0, nl);
        _remainder = _remainder.sublist(nl + 1);
        return latin1
            .decode(lineBytes, allowInvalid: true)
            .replaceAll('\r', '');
      }
      if (!await _iterator.moveNext().timeout(
        const Duration(seconds: 30),
        onTimeout: () => throw TimeoutException('FTP yanıt zaman aşımı'),
      )) {
        throw FTPConnectException('FTP bağlantısı kapandı');
      }
      // Tek geçişte ekleme (her okumada tüm tamponun kopyalanmasını önler).
      if (_remainder.isEmpty) {
        _remainder = List<int>.of(_iterator.current);
      } else {
        _remainder.addAll(_iterator.current);
      }
    }
  }
}

class _FtpReply {
  _FtpReply(this.code, this.message);
  final int code;
  final String message;
}

class _FtpPipeChunk {
  _FtpPipeChunk(this.bytes);

  final List<int> bytes;
  final Completer<void> consumed = Completer<void>();
}

class FtpReadStream {
  FtpReadStream._(FtpSession session, String path, {required int offset})
    : _consumerCancelled = Completer<void>(),
      _pipe = StreamController<_FtpPipeChunk>(sync: true) {
    _pipe.onCancel = () {
      if (!_consumerCancelled.isCompleted) _consumerCancelled.complete();
    };
    done = session._readToPipe(path, _pipe, _consumerCancelled, offset);
  }

  final StreamController<_FtpPipeChunk> _pipe;
  final Completer<void> _consumerCancelled;
  late final Future<void> done;

  Stream<List<int>> get stream async* {
    try {
      await for (final chunk in _pipe.stream) {
        try {
          yield chunk.bytes;
        } finally {
          if (!chunk.consumed.isCompleted) chunk.consumed.complete();
        }
      }
      await done;
    } finally {
      if (!_consumerCancelled.isCompleted) _consumerCancelled.complete();
    }
  }
}
