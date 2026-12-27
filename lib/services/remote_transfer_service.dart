import 'dart:async';
import 'dart:io';

import 'package:ftpconnect/ftpconnect.dart';

import '../models/remote_item.dart';
import 'file_service.dart';
import 'ftp_session.dart';
import 'remote_service.dart';
import 'sftp_service.dart';
import 'smb_client.dart';
import 'transfer.dart';
import 'webdav_service.dart';

/// Cross-storage transfer dispatcher for local files and FTP/SFTP/SMB/WebDAV.
///
/// File content is streamed between its source and destination. It is never
/// staged in a temporary device file. Directory traversal is shared by all
/// protocols, while protocol-specific methods handle byte streams and moves.
class RemoteTransferService {
  const RemoteTransferService._();

  static const _webDav = WebDavService();
  static const _local = FileService();

  static Future<({int files, int bytes})> measureRemote(
    RemoteLocation location,
    RemoteItem item, {
    CancelToken? cancelToken,
  }) async {
    var files = 0;
    var bytes = 0;
    Future<void> visit(RemoteItem entry, int depth) async {
      _check(cancelToken);
      if (depth > 64) throw StateError('Klasör derinliği sınırı aşıldı.');
      if (!entry.isDir) {
        files++;
        bytes += entry.size;
        return;
      }
      for (final child in await listDirectory(location, entry.remotePath)) {
        await visit(child, depth + 1);
      }
    }

    await visit(item, 0);
    return (files: files, bytes: bytes);
  }

  static Future<List<RemoteItem>> listDirectory(
    RemoteLocation location,
    String path,
  ) async {
    switch (location.type) {
      case 'ftp':
        final session = await FtpSession.connect(location);
        try {
          final rows = await session.list(path, forceRefresh: true);
          return [
            for (final row in rows)
              RemoteItem(
                name: row.name,
                remotePath: _join(location, path, row.name),
                isDir:
                    row.type == FTPEntryType.dir ||
                    row.type == FTPEntryType.link,
                size: row.size ?? 0,
                modified: row.modifyTime,
              ),
          ];
        } finally {
          await session.close();
        }
      case 'sftp':
        final session = await SftpSession.connect(location);
        try {
          final rows = await session.list(path);
          return [
            for (final row in rows)
              RemoteItem(
                name: row.name,
                remotePath: _join(location, path, row.name),
                isDir: row.isDir,
                size: row.size,
                modified: row.modified,
              ),
          ];
        } finally {
          await session.close();
        }
      case 'smb':
        final client = await SmbClient.connect(location);
        try {
          final rows = await client.list(path);
          return [
            for (final row in rows)
              RemoteItem(
                name: row.name,
                remotePath: _join(location, path, row.name),
                isDir: row.isDir,
                size: row.size,
                modified: row.modified,
              ),
          ];
        } finally {
          await client.close();
        }
      case 'webdav':
        final rows = await _webDav.list(_cloud(location), path: path);
        return [
          for (final row in rows)
            RemoteItem(
              name: row.name,
              remotePath: _join(location, path, row.name),
              isDir: row.isDir,
              size: row.size,
              modified: row.modified,
            ),
        ];
      default:
        throw StateError('Desteklenmeyen uzak bağlantı: ${location.type}');
    }
  }

  static Future<TransferResult> copyRemoteToLocal({
    required RemoteLocation source,
    required RemoteItem item,
    required String targetDirectory,
    bool move = false,
    CancelToken? cancelToken,
    void Function(TransferProgress)? onProgress,
  }) async {
    final total = await measureRemote(source, item, cancelToken: cancelToken);
    var doneFiles = 0;
    var doneBytes = 0;
    final root = Directory(
      '$targetDirectory${Platform.pathSeparator}${item.name}',
    );

    Future<void> copyEntry(
      RemoteItem entry,
      String localPath,
      int depth,
    ) async {
      _check(cancelToken);
      if (depth > 64) throw StateError('Klasör derinliği sınırı aşıldı.');
      if (entry.isDir) {
        await Directory(localPath).create(recursive: true);
        for (final child in await listDirectory(source, entry.remotePath)) {
          await copyEntry(
            child,
            '$localPath${Platform.pathSeparator}${child.name}',
            depth + 1,
          );
        }
        return;
      }
      final output = File(localPath);
      await output.parent.create(recursive: true);
      final sink = output.openWrite();
      try {
        await _withReadStream(source, entry.remotePath, (stream) async {
          await for (final chunk in stream) {
            _check(cancelToken);
            sink.add(chunk);
            doneBytes += chunk.length;
            onProgress?.call(
              TransferProgress(
                phase: TransferPhase.copying,
                doneFiles: doneFiles,
                totalFiles: total.files,
                doneBytes: doneBytes,
                totalBytes: total.bytes,
                currentPath: entry.name,
              ),
            );
          }
        });
        await sink.flush();
        doneFiles++;
      } catch (_) {
        await sink.close();
        if (await output.exists()) await output.delete();
        rethrow;
      } finally {
        await sink.close();
      }
    }

    try {
      await copyEntry(item, root.path, 0);
      if (move) await _deleteRemoteRecursive(source, item, cancelToken);
    } catch (_) {
      await _deleteLocalQuietly(root.path);
      rethrow;
    }
    onProgress?.call(
      TransferProgress(
        phase: TransferPhase.copying,
        doneFiles: doneFiles,
        totalFiles: total.files,
        doneBytes: doneBytes,
        totalBytes: total.bytes,
        currentPath: item.name,
      ),
    );
    return TransferResult(files: doneFiles, bytes: doneBytes, cancelled: false);
  }

  static Future<TransferResult> copyLocalToRemote({
    required String sourcePath,
    required RemoteLocation destination,
    required String destinationPath,
    bool move = false,
    CancelToken? cancelToken,
    void Function(TransferProgress)? onProgress,
  }) async {
    final total = await _local.estimate([sourcePath]);
    var doneFiles = 0;
    var doneBytes = 0;
    Future<void> copyEntry(
      String localPath,
      String remotePath,
      int depth,
    ) async {
      _check(cancelToken);
      if (depth > 64) throw StateError('Klasör derinliği sınırı aşıldı.');
      if (FileSystemEntity.isDirectorySync(localPath)) {
        await _createRemoteDirectory(destination, remotePath);
        final directory = Directory(localPath);
        await for (final entity in directory.list(followLinks: false)) {
          final name = entity.uri.pathSegments.lastWhere(
            (segment) => segment.isNotEmpty,
            orElse: () => entity.path.split(Platform.pathSeparator).last,
          );
          await copyEntry(
            entity.path,
            _join(destination, remotePath, name),
            depth + 1,
          );
        }
        return;
      }

      final file = File(localPath);
      final input = file.openRead();
      final counted = _countStream(
        input,
        cancelToken: cancelToken,
        onChunk: (length) {
          doneBytes += length;
          onProgress?.call(
            TransferProgress(
              phase: TransferPhase.copying,
              doneFiles: doneFiles,
              totalFiles: total.files,
              doneBytes: doneBytes,
              totalBytes: total.bytes,
              currentPath: file.uri.pathSegments.last,
            ),
          );
        },
      );
      await _uploadStream(destination, remotePath, counted);
      doneFiles++;
    }

    try {
      await copyEntry(sourcePath, destinationPath, 0);
      if (move) {
        await _local.deleteEntry(sourcePath, useRecycleBin: false);
      }
    } catch (_) {
      await _deleteRemoteRecursiveByPath(destination, destinationPath);
      rethrow;
    }
    onProgress?.call(
      TransferProgress(
        phase: TransferPhase.copying,
        doneFiles: doneFiles,
        totalFiles: total.files,
        doneBytes: doneBytes,
        totalBytes: total.bytes,
        currentPath: sourcePath,
      ),
    );
    return TransferResult(files: doneFiles, bytes: doneBytes, cancelled: false);
  }

  static Future<TransferResult> copyRemoteToRemote({
    required RemoteLocation source,
    required RemoteItem item,
    required RemoteLocation destination,
    required String destinationPath,
    bool move = false,
    CancelToken? cancelToken,
    void Function(TransferProgress)? onProgress,
  }) async {
    final total = await measureRemote(source, item, cancelToken: cancelToken);
    var doneFiles = 0;
    var doneBytes = 0;
    final sameLocation = source.secretKey == destination.secretKey;

    if (move && sameLocation) {
      await _moveRemote(source, item, destinationPath);
      onProgress?.call(
        TransferProgress(
          phase: TransferPhase.copying,
          doneFiles: total.files,
          totalFiles: total.files,
          doneBytes: total.bytes,
          totalBytes: total.bytes,
          currentPath: item.name,
        ),
      );
      return TransferResult(
        files: total.files,
        bytes: total.bytes,
        cancelled: false,
      );
    }

    Future<void> copyEntry(
      RemoteItem entry,
      String remotePath,
      int depth,
    ) async {
      _check(cancelToken);
      if (depth > 64) throw StateError('Klasör derinliği sınırı aşıldı.');
      if (entry.isDir) {
        await _createRemoteDirectory(destination, remotePath);
        for (final child in await listDirectory(source, entry.remotePath)) {
          await copyEntry(
            child,
            _join(destination, remotePath, child.name),
            depth + 1,
          );
        }
        return;
      }
      final counted = _countStream(
        await _openReadStream(source, entry.remotePath),
        cancelToken: cancelToken,
        onChunk: (length) {
          doneBytes += length;
          onProgress?.call(
            TransferProgress(
              phase: TransferPhase.copying,
              doneFiles: doneFiles,
              totalFiles: total.files,
              doneBytes: doneBytes,
              totalBytes: total.bytes,
              currentPath: entry.name,
            ),
          );
        },
      );
      await _uploadStream(destination, remotePath, counted);
      doneFiles++;
    }

    try {
      if (sameLocation && source.type == 'webdav' && !item.isDir) {
        await _webDav.copy(_cloud(source), item.remotePath, destinationPath);
        doneFiles = 1;
        doneBytes = item.size;
      } else {
        await copyEntry(item, destinationPath, 0);
      }
      if (move) await _deleteRemoteRecursive(source, item, cancelToken);
    } catch (_) {
      await _deleteRemoteRecursiveByPath(destination, destinationPath);
      rethrow;
    }
    onProgress?.call(
      TransferProgress(
        phase: TransferPhase.copying,
        doneFiles: doneFiles,
        totalFiles: total.files,
        doneBytes: doneBytes,
        totalBytes: total.bytes,
        currentPath: item.name,
      ),
    );
    return TransferResult(files: doneFiles, bytes: doneBytes, cancelled: false);
  }

  static Future<void> deleteRemoteItem(
    RemoteLocation location,
    RemoteItem item, {
    CancelToken? cancelToken,
  }) => _deleteRemoteRecursive(location, item, cancelToken);

  static Future<Stream<List<int>>> _openReadStream(
    RemoteLocation location,
    String path,
  ) async {
    switch (location.type) {
      case 'ftp':
        final session = await FtpSession.connect(location);
        final reader = session.openReadStream(path);
        return _closeAfter(reader.stream, () async {
          try {
            await reader.done;
          } finally {
            await session.close();
          }
        });
      case 'sftp':
        final session = await SftpSession.connect(location);
        final controller = StreamController<List<int>>();
        unawaited(
          session.withReadStream(path, (source) async {
            try {
              await for (final chunk in source) {
                if (controller.isClosed) break;
                controller.add(chunk);
              }
              if (!controller.isClosed) await controller.close();
            } catch (error, stack) {
              if (!controller.isClosed) {
                controller.addError(error, stack);
                await controller.close();
              }
            } finally {
              await session.close();
            }
          }),
        );
        return _closeAfter(controller.stream, () async {
          await controller.close();
          await session.close();
        });
      case 'smb':
        final client = await SmbClient.connect(location);
        final controller = StreamController<List<int>>();
        unawaited(
          client.withReadStream(path, (source) async {
            try {
              await for (final chunk in source) {
                if (controller.isClosed) break;
                controller.add(chunk);
              }
              if (!controller.isClosed) await controller.close();
            } catch (error, stack) {
              if (!controller.isClosed) {
                controller.addError(error, stack);
                await controller.close();
              }
            } finally {
              await client.close();
            }
          }),
        );
        return _closeAfter(controller.stream, () async {
          await controller.close();
          await client.close();
        });
      case 'webdav':
        final controller = StreamController<List<int>>();
        unawaited(
          _webDav.withReadStream(_cloud(location), path, (source) async {
            try {
              await for (final chunk in source) {
                if (controller.isClosed) break;
                controller.add(chunk);
              }
              if (!controller.isClosed) await controller.close();
            } catch (error, stack) {
              if (!controller.isClosed) {
                controller.addError(error, stack);
                await controller.close();
              }
            }
          }),
        );
        return _closeAfter(controller.stream, () async {
          await controller.close();
        });
      default:
        throw StateError('Desteklenmeyen uzak bağlantı: ${location.type}');
    }
  }

  static Future<void> _withReadStream(
    RemoteLocation location,
    String path,
    Future<void> Function(Stream<List<int>> stream) consume,
  ) async {
    final stream = await _openReadStream(location, path);
    await consume(stream);
  }

  static Stream<List<int>> _closeAfter(
    Stream<List<int>> source,
    Future<void> Function() close,
  ) async* {
    try {
      yield* source;
    } finally {
      await close();
    }
  }

  static Stream<List<int>> _countStream(
    Stream<List<int>> source, {
    CancelToken? cancelToken,
    void Function(int length)? onChunk,
  }) async* {
    await for (final chunk in source) {
      _check(cancelToken);
      onChunk?.call(chunk.length);
      yield chunk;
    }
  }

  static Future<void> _uploadStream(
    RemoteLocation location,
    String path,
    Stream<List<int>> source,
  ) async {
    switch (location.type) {
      case 'ftp':
        final session = await FtpSession.connect(location);
        try {
          await session.uploadStream(path, source);
        } finally {
          await session.close();
        }
      case 'sftp':
        final session = await SftpSession.connect(location);
        try {
          await session.uploadStream(path, source);
        } finally {
          await session.close();
        }
      case 'smb':
        final client = await SmbClient.connect(location);
        try {
          await client.uploadStream(path, source);
        } finally {
          await client.close();
        }
      case 'webdav':
        await _webDav.uploadStream(_cloud(location), path, source);
      default:
        throw StateError('Desteklenmeyen uzak bağlantı: ${location.type}');
    }
  }

  static Future<void> _createRemoteDirectory(
    RemoteLocation location,
    String path,
  ) async {
    switch (location.type) {
      case 'ftp':
        final session = await FtpSession.connect(location);
        try {
          await session.mkdir(path);
        } finally {
          await session.close();
        }
      case 'sftp':
        final session = await SftpSession.connect(location);
        try {
          await session.mkdir(path);
        } finally {
          await session.close();
        }
      case 'smb':
        final client = await SmbClient.connect(location);
        try {
          await client.mkdir(path);
        } finally {
          await client.close();
        }
      case 'webdav':
        await _webDav.createDirectory(_cloud(location), path);
      default:
        throw StateError('Desteklenmeyen uzak bağlantı: ${location.type}');
    }
  }

  static Future<void> _moveRemote(
    RemoteLocation location,
    RemoteItem item,
    String destinationPath,
  ) async {
    switch (location.type) {
      case 'ftp':
        final session = await FtpSession.connect(location);
        try {
          await session.rename(item.remotePath, destinationPath);
        } finally {
          await session.close();
        }
      case 'sftp':
        final session = await SftpSession.connect(location);
        try {
          await session.rename(item.remotePath, destinationPath);
        } finally {
          await session.close();
        }
      case 'smb':
        final client = await SmbClient.connect(location);
        try {
          await client.rename(item.remotePath, destinationPath);
        } finally {
          await client.close();
        }
      case 'webdav':
        await _webDav.rename(
          _cloud(location),
          item.remotePath,
          destinationPath,
        );
      default:
        throw StateError('Desteklenmeyen uzak bağlantı: ${location.type}');
    }
  }

  static Future<void> _deleteRemoteRecursive(
    RemoteLocation location,
    RemoteItem item,
    CancelToken? cancelToken,
  ) async {
    _check(cancelToken);
    if (!item.isDir) {
      await _deleteRemote(location, item.remotePath, isDir: false);
      return;
    }
    for (final child in await listDirectory(location, item.remotePath)) {
      await _deleteRemoteRecursive(location, child, cancelToken);
    }
    await _deleteRemote(location, item.remotePath, isDir: true);
  }

  static Future<void> _deleteRemoteRecursiveByPath(
    RemoteLocation location,
    String path,
  ) async {
    try {
      final rows = await listDirectory(location, path);
      for (final row in rows) {
        await _deleteRemoteRecursive(location, row, null);
      }
      await _deleteRemote(location, path, isDir: true);
    } catch (_) {
      try {
        await _deleteRemote(location, path, isDir: false);
      } catch (_) {}
    }
  }

  static Future<void> _deleteRemote(
    RemoteLocation location,
    String path, {
    required bool isDir,
  }) async {
    switch (location.type) {
      case 'ftp':
        final session = await FtpSession.connect(location);
        try {
          await session.delete(path, isDir: isDir);
        } finally {
          await session.close();
        }
      case 'sftp':
        final session = await SftpSession.connect(location);
        try {
          await session.delete(path, isDir: isDir);
        } finally {
          await session.close();
        }
      case 'smb':
        final client = await SmbClient.connect(location);
        try {
          await client.delete(path, isDir: isDir);
        } finally {
          await client.close();
        }
      case 'webdav':
        await _webDav.delete(_cloud(location), path);
      default:
        throw StateError('Desteklenmeyen uzak bağlantı: ${location.type}');
    }
  }

  static String _join(RemoteLocation location, String parent, String name) {
    final separator = location.type == 'smb' ? '\\' : '/';
    if (parent.isEmpty) return name;
    if (parent.endsWith(separator)) return '$parent$name';
    return '$parent$separator$name';
  }

  static CloudLocation _cloud(RemoteLocation location) => CloudLocation(
    name: location.name,
    provider: 'WebDAV',
    url: WebDavService.normalizeUrl(location.host),
    username: location.username,
    password: location.password,
  );

  static void _check(CancelToken? token) {
    if (token?.isCancelled ?? false) throw const TransferCancelled();
  }

  static Future<void> _deleteLocalQuietly(String path) async {
    try {
      if (await FileSystemEntity.type(path) == FileSystemEntityType.directory) {
        await Directory(path).delete(recursive: true);
      } else {
        final file = File(path);
        if (await file.exists()) await file.delete();
      }
    } catch (_) {}
  }
}
