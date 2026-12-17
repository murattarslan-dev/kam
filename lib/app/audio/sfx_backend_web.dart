import 'dart:js_interop';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:web/web.dart' as web;

/// Web: Web Audio API. Ses bir kez çözülür, her çalışta yeni bir
/// AudioBufferSourceNode oluşur (tek kullanımlık, ucuz); bu yüzden aynı ses
/// istendiği kadar, üst üste de çalar. Eski çözüm (just_audio_web'in tek
/// <audio> öğesi) ilk çalıştan sonra susuyordu (Murat 17 Ara).
class SfxBackend {
  web.AudioContext? _ctx;
  final Map<String, web.AudioBuffer> _buffers = {};

  web.AudioContext get _context => _ctx ??= web.AudioContext();

  Future<bool> prepare(String asset) async {
    if (_buffers.containsKey(asset)) return true;
    final data = await rootBundle.load(asset);
    final bytes = Uint8List.fromList(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
    _buffers[asset] = await _context.decodeAudioData(bytes.buffer.toJS).toDart;
    return true;
  }

  Future<void> play(String asset, double volume) async {
    final buffer = _buffers[asset];
    if (buffer == null) return;
    final ctx = _context;
    // Tarayıcı ilk dokunuştan önce bağlamı askıda başlatır.
    if (ctx.state != 'running') ctx.resume();
    final gain = ctx.createGain()..gain.value = volume;
    gain.connect(ctx.destination);
    final src = ctx.createBufferSource()..buffer = buffer;
    src.connect(gain);
    src.onended = ((web.Event _) {
      src.disconnect();
      gain.disconnect();
    }).toJS;
    src.start();
  }

  void unlock() => _ctx?.resume();
}
