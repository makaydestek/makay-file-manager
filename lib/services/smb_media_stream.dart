import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';

import '../models/remote_item.dart';
import '../screens/media_viewer_screen.dart';
import 'smb_client.dart';

/// Serves an SMB media file over loopback HTTP with byte-range support.
/// SMB2 READ requests carry a file offset, so seeking never reads from byte 0.
class SmbMediaStream {
  SmbMediaStream._(this._server, this._client, this._item, this._token);

  final HttpServer _server;
  final SmbClient _client;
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
    required SmbClient client,
    required RemoteItem item,
  }) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final token = List<int>.generate(24, (_) => Random.secure().nextInt(256))
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
    final proxy = SmbMediaStream._(server, client, item, token);
    final subscription = server.listen(proxy._serve);
    try {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => MediaViewerScreen(
            contentUri: proxy.uri,
            isVideo: item.isVideo,
            title: item.name,
          ),
        ),
      );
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

    final size = _item.size;
    final range = request.headers.value(HttpHeaders.rangeHeader);
    final match = range == null
        ? null
        : RegExp(r'^bytes=(\d*)-(\d*)$').firstMatch(range.trim());
    if (range != null && match == null) {
      response.statusCode = HttpStatus.requestedRangeNotSatisfiable;
      response.headers.set(HttpHeaders.contentRangeHeader, 'bytes */$size');
      await response.close();
      return;
    }

    final rangeStart = match?.group(1) ?? '';
    final rangeEnd = match?.group(2) ?? '';
    final suffixRange = match != null && rangeStart.isEmpty;
    final start = match == null
        ? 0
        : suffixRange
            ? max(0, size - (int.tryParse(rangeEnd) ?? 0))
            : int.parse(rangeStart);
    final end = match == null || suffixRange || rangeEnd.isEmpty
        ? size - 1
        : min(int.parse(rangeEnd), size - 1);
    if (size <= 0 ||
        (suffixRange && rangeEnd.isEmpty) ||
        start >= size ||
        end < start) {
      response
        ..statusCode = HttpStatus.requestedRangeNotSatisfiable
        ..headers.set(HttpHeaders.contentRangeHeader, 'bytes */$size');
      await response.close();
      return;
    }

    final length = end - start + 1;
    response.headers
      ..set(HttpHeaders.contentTypeHeader, _contentType(_item.name))
      ..set(HttpHeaders.acceptRangesHeader, 'bytes')
      ..set(HttpHeaders.cacheControlHeader, 'no-store')
      ..set(HttpHeaders.contentLengthHeader, '$length');
    response.statusCode = match == null
        ? HttpStatus.ok
        : HttpStatus.partialContent;
    if (match != null) {
      response.headers.set(
        HttpHeaders.contentRangeHeader,
        'bytes $start-$end/$size',
      );
    }
    if (request.method == 'HEAD') {
      await response.close();
      return;
    }

    try {
      await _client.readRange(
        _item.remotePath,
        offset: start,
        length: length,
        onChunk: (chunk) async {
          response.add(chunk);
          await response.flush();
        },
      );
    } catch (_) {
      // The player reports canceled range requests and SMB read failures.
    } finally {
      try {
        await response.close();
      } catch (_) {}
    }
  }

  static String _contentType(String name) {
    final extension =
        name.contains('.') ? name.split('.').last.toLowerCase() : '';
    return switch (extension) {
      'mp4' => 'video/mp4',
      'm4v' => 'video/x-m4v',
      'mov' => 'video/quicktime',
      'mkv' => 'video/x-matroska',
      'webm' => 'video/webm',
      'avi' => 'video/x-msvideo',
      'mp3' => 'audio/mpeg',
      'm4a' => 'audio/mp4',
      'aac' => 'audio/aac',
      'wav' => 'audio/wav',
      'ogg' => 'audio/ogg',
      'flac' => 'audio/flac',
      _ => 'application/octet-stream',
    };
  }
}
