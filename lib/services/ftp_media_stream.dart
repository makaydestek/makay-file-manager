import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';

import '../models/remote_item.dart';
import '../screens/image_viewer_screen.dart';
import '../screens/media_viewer_screen.dart';
import 'ftp_session.dart';

/// Exposes one FTP file as a short-lived loopback HTTP stream for Flutter's
/// image decoder and ExoPlayer. Bytes pass through memory; no local file is
/// created. Range requests use FTP REST to begin RETR at the requested offset,
/// avoiding retransmission from byte zero on long-distance seeks.
class FtpMediaStream {
  FtpMediaStream._(this._server, this._session, this._item, this._token);

  final HttpServer _server;
  final FtpSession _session;
  final RemoteItem _item;
  final String _token;

  Uri get uri => Uri(
        scheme: 'http',
        host: InternetAddress.loopbackIPv4.address,
        port: _server.port,
        path: '/$_token',
      );

  static Future<void> open(
    BuildContext context, {
    required FtpSession session,
    required RemoteItem item,
  }) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final token = List<int>.generate(24, (_) => Random.secure().nextInt(256))
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
    final proxy = FtpMediaStream._(server, session, item, token);
    final subscription = server.listen(proxy._serve);
    try {
      if (item.isImage) {
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ImageViewerScreen(
              networkUrl: proxy.uri,
              title: item.name,
            ),
          ),
        );
      } else {
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => MediaViewerScreen(
              contentUri: proxy.uri,
              isVideo: item.isVideo,
              title: item.name,
            ),
          ),
        );
      }
    } finally {
      await subscription.cancel();
      await server.close(force: true);
    }
  }

  Future<void> _serve(HttpRequest request) async {
    final response = request.response;
    if (request.uri.path != '/$_token' ||
        (request.method != 'GET' && request.method != 'HEAD')) {
      response.statusCode = HttpStatus.notFound;
      await response.close();
      return;
    }
    response.headers
      ..set(HttpHeaders.contentTypeHeader, _contentType(_item.name))
      ..set(HttpHeaders.acceptRangesHeader, 'bytes')
      ..set(HttpHeaders.cacheControlHeader, 'no-store');

    final range = request.headers.value(HttpHeaders.rangeHeader);
    final match = range == null
        ? null
        : RegExp(r'^bytes=(\d*)-(\d*)$').firstMatch(range.trim());
    final rangeStart = match?.group(1) ?? '';
    final rangeEnd = match?.group(2) ?? '';
    final suffixRange = match != null && rangeStart.isEmpty;
    final start = match == null
        ? 0
        : suffixRange
            ? max(0, _item.size - (int.tryParse(rangeEnd) ?? 0))
            : int.parse(rangeStart);
    final end = match == null || suffixRange || rangeEnd.isEmpty
        ? _item.size - 1
        : int.parse(rangeEnd);
    if (match != null &&
        (_item.size <= 0 || (suffixRange && rangeEnd.isEmpty) ||
            start >= _item.size || end < start)) {
      response
        ..statusCode = HttpStatus.requestedRangeNotSatisfiable
        ..headers.set(HttpHeaders.contentRangeHeader, 'bytes */${_item.size}');
      await response.close();
      return;
    }

    final last = _item.size > 0 ? min(end, _item.size - 1) : end;
    final length = _item.size > 0 ? last - start + 1 : -1;
    response.statusCode = match == null
        ? HttpStatus.ok
        : HttpStatus.partialContent;
    if (length >= 0) {
      response.headers.set(HttpHeaders.contentLengthHeader, '$length');
    }
    if (match != null) {
      response.headers.set(
        HttpHeaders.contentRangeHeader,
        'bytes $start-$last/${_item.size}',
      );
    }
    if (request.method == 'HEAD') {
      await response.close();
      return;
    }

    try {
      var remaining = length;
      await for (final chunk in _session
          .openReadStream(_item.remotePath, offset: start).stream) {
        final take = remaining < 0 ? chunk.length : min(chunk.length, remaining);
        if (take > 0) {
          response.add(take == chunk.length ? chunk : chunk.sublist(0, take));
          await response.flush();
          if (remaining >= 0) {
            remaining -= take;
          }
        }
      }
    } catch (_) {
      // The media player reports a stream error; avoid surfacing raw FTP
      // protocol details through an HTTP response body.
    } finally {
      try {
        await response.close();
      } catch (_) {}
    }
  }

  static String _contentType(String name) {
    final extension =
        name.contains('.') ? name.split('.').last.toLowerCase() : '';
    const types = <String, String>{
      'jpg': 'image/jpeg', 'jpeg': 'image/jpeg', 'png': 'image/png',
      'gif': 'image/gif', 'webp': 'image/webp', 'bmp': 'image/bmp',
      'heic': 'image/heic', 'mp4': 'video/mp4', 'm4v': 'video/x-m4v',
      'mov': 'video/quicktime', 'mkv': 'video/x-matroska', 'webm': 'video/webm',
      'avi': 'video/x-msvideo', 'mp3': 'audio/mpeg', 'm4a': 'audio/mp4',
      'aac': 'audio/aac', 'wav': 'audio/wav', 'ogg': 'audio/ogg',
      'flac': 'audio/flac',
    };
    return types[extension] ?? 'application/octet-stream';
  }
}
