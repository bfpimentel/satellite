import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:signals_flutter/signals_flutter.dart';

import 'stores/audio_store.dart';

class SatelliteServer {
  static final SatelliteServer _instance = SatelliteServer._internal();
  factory SatelliteServer() => _instance;
  SatelliteServer._internal();

  static const port = 6333;

  final Signal<List<String>> addresses = signal(const []);
  final Signal<bool> isRunning = signal(false);

  final _audioStore = AudioStore();
  final _sockets = <WebSocket>{};
  HttpServer? _server;

  Future<void> start() async {
    if (_server != null) return;

    _server = await HttpServer.bind(InternetAddress.anyIPv4, port, shared: true);
    isRunning.value = true;
    _server!.listen(_serve);

    effect(() => _broadcast(_audioStore.state.value.toJson()));

    await refreshAddresses();
  }

  Future<void> refreshAddresses() async {
    final interfaces = await NetworkInterface.list(type: InternetAddressType.IPv4);
    addresses.value = [
      for (final interface in interfaces)
        for (final address in interface.addresses)
          if (!address.isLoopback) 'http://${address.address}:$port',
    ];
  }

  Future<void> _serve(HttpRequest request) async {
    try {
      await _handle(request);
    } catch (e) {
      debugPrint('[Satellite server] $e');
      try {
        await _sendJson(request, {'error': 'Internal error'}, HttpStatus.internalServerError);
      } catch (_) {}
    }
  }

  Future<void> _handle(HttpRequest request) async {
    final path = request.uri.path;
    final method = request.method;

    if (path == '/ws' && WebSocketTransformer.isUpgradeRequest(request)) {
      return _acceptSocket(request);
    }
    if (method == 'GET' && path == '/') {
      return _sendAsset(request, 'assets/web/index.html');
    }
    if (method == 'GET' && path.startsWith('/assets/')) {
      return _sendAsset(request, path.substring(1));
    }
    if (method == 'GET' && path == '/status') {
      await _audioStore.refreshVolume();
      return _sendStatus(request);
    }
    if (method == 'POST' && path == '/status') {
      final state = (await _readJson(request))['state'];
      if (state != 'Playing' && state != 'Paused') {
        return _sendJson(request, {'error': 'Invalid state'}, HttpStatus.badRequest);
      }
      await _audioStore.setPlaying(state == 'Playing');
      return _sendStatus(request);
    }
    if (method == 'POST' && path == '/volume') {
      final volume = (await _readJson(request))['volume'];
      if (volume is! num) {
        return _sendJson(request, {'error': 'Invalid volume'}, HttpStatus.badRequest);
      }
      await _audioStore.setVolume(volume.toDouble());
      return _sendStatus(request);
    }
    if (method == 'POST' && path == '/track') {
      final name = (await _readJson(request))['track'];
      final track = AudioTrack.values.where((t) => t.name == name).firstOrNull;
      if (track == null) {
        return _sendJson(request, {'error': 'Invalid track'}, HttpStatus.badRequest);
      }
      await _audioStore.setTrack(track);
      return _sendStatus(request);
    }

    return _sendJson(request, {'error': 'Not found'}, HttpStatus.notFound);
  }

  Future<void> _acceptSocket(HttpRequest request) async {
    final socket = await WebSocketTransformer.upgrade(request);
    socket.pingInterval = const Duration(seconds: 15);
    _sockets.add(socket);
    await _audioStore.refreshVolume();
    socket.add(jsonEncode(_audioStore.state.value.toJson()));
    socket.listen(
      null,
      onDone: () => _sockets.remove(socket),
      onError: (_) => _sockets.remove(socket),
      cancelOnError: true,
    );
  }

  void _broadcast(Map<String, dynamic> payload) {
    final message = jsonEncode(payload);
    for (final socket in _sockets.toList()) {
      try {
        socket.add(message);
      } catch (_) {
        _sockets.remove(socket);
      }
    }
  }

  Future<Map<String, dynamic>> _readJson(HttpRequest request) async {
    try {
      final decoded = jsonDecode(await utf8.decoder.bind(request).join());
      return decoded is Map<String, dynamic> ? decoded : const {};
    } on FormatException {
      return const {};
    }
  }

  Future<void> _sendStatus(HttpRequest request) =>
      _sendJson(request, _audioStore.state.value.toJson());

  Future<void> _sendJson(
    HttpRequest request,
    Object body, [
    int status = HttpStatus.ok,
  ]) async {
    request.response
      ..statusCode = status
      ..headers.contentType = ContentType.json
      ..write(jsonEncode(body));
    await request.response.close();
  }

  Future<void> _sendAsset(HttpRequest request, String key) async {
    final ByteData data;
    try {
      data = await rootBundle.load(key);
    } catch (_) {
      return _sendJson(request, {'error': 'Not found'}, HttpStatus.notFound);
    }
    request.response
      ..headers.contentType = _contentTypeFor(key)
      ..add(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
    await request.response.close();
  }

  ContentType _contentTypeFor(String key) {
    final extension = key.split('.').last;
    return switch (extension) {
      'html' => ContentType.html,
      'json' => ContentType('application', 'manifest+json'),
      'svg' => ContentType('image', 'svg+xml'),
      'png' => ContentType('image', 'png'),
      'ico' => ContentType('image', 'x-icon'),
      'ttf' => ContentType('font', 'ttf'),
      'mp3' => ContentType('audio', 'mpeg'),
      'wav' => ContentType('audio', 'wav'),
      _ => ContentType.binary,
    };
  }
}
