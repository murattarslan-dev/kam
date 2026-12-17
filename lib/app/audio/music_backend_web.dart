import 'dart:js_interop';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:web/web.dart' as web;

/// Web: Web Audio API. <audio> öğesi kullanılmaz; tarayıcılar yalnız medya
/// öğeleri için sistem medya bildirimi/kilit ekranı denetimi gösterir, Web
/// Audio için göstermez. AudioBufferSourceNode döngüsü de örnek hassasiyetinde
/// dikişsizdir.
class MusicBackend {
  web.AudioContext? _ctx;
  web.GainNode? _gain;
  web.AudioBufferSourceNode? _source;
  web.AudioBuffer? _buffer;
  String? _asset;
  final Map<String, web.AudioBuffer> _decoded = {};
  bool _playing = false;
  double _volume = 1;

  bool get playing => _playing;

  web.AudioContext get _context {
    var ctx = _ctx;
    if (ctx == null) {
      ctx = _ctx = web.AudioContext();
      final gain = _gain = ctx.createGain();
      gain.gain.value = _volume;
      gain.connect(ctx.destination);
    }
    return ctx;
  }

  Future<void> init(double volume) async => _volume = volume;

  void setVolume(double volume) {
    _volume = volume;
    _gain?.gain.value = volume;
  }

  Future<void> setAsset(String asset) async {
    _asset = asset;
    final buffer = _decoded[asset] ?? await _decode(asset);
    _decoded[asset] = buffer;
    if (_asset != asset) return; // bu arada başka parça seçildi
    _buffer = buffer;
    if (_playing || _source != null) _start();
  }

  Future<web.AudioBuffer> _decode(String asset) async {
    final data = await rootBundle.load(asset);
    final bytes = Uint8List.fromList(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
    return _context.decodeAudioData(bytes.buffer.toJS).toDart;
  }

  /// Seçili parçayı baştan, döngüde başlatır.
  void _start() {
    final buffer = _buffer;
    if (buffer == null) return;
    _source?.stop();
    _source?.disconnect();
    final src = _context.createBufferSource()
      ..buffer = buffer
      ..loop = true;
    src.connect(_gain!);
    src.start();
    _source = src;
  }

  Future<void> play() async {
    _playing = true;
    if (_source == null) _start();
    await _context.resume().toDart;
  }

  /// Bağlamı askıya alır; konum korunur.
  Future<void> pause() async {
    _playing = false;
    await _ctx?.suspend().toDart;
  }

  /// Tarayıcı ilk dokunuştan önce sesi açmaz; dokunuşta bağlamı açar.
  void unlock() {
    if (_playing) _ctx?.resume();
  }
}
