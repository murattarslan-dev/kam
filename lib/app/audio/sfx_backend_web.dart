import 'dart:js_interop';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:web/web.dart' as web;

/// Web: Web Audio API. Ses bir kez çözülür, her çalışta yeni bir
/// AudioBufferSourceNode oluşur (tek kullanımlık, ucuz); bu yüzden aynı ses
/// her istekte baştan çalar. Aynı ses yeniden çalınınca önceki kesilir,
/// üst üste binmez (Murat 17 Ara). Farklı sesler birlikte çalabilir.
/// Eski çözüm (just_audio_web'in tek <audio> öğesi) ilk çalıştan sonra
/// susuyordu.
class SfxBackend {
  web.AudioContext? _ctx;
  final Map<String, web.AudioBuffer> _buffers = {};
  final Map<String, web.AudioBufferSourceNode> _current = {};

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
    // Aynı sesin çalmakta olanını kes.
    final old = _current.remove(asset);
    if (old != null) {
      try {
        old.stop();
      } catch (_) {
        // Zaten bitmiş olabilir.
      }
    }
    final gain = ctx.createGain()..gain.value = volume;
    gain.connect(ctx.destination);
    final src = ctx.createBufferSource()..buffer = buffer;
    src.connect(gain);
    src.onended = ((web.Event _) {
      src.disconnect();
      gain.disconnect();
      if (identical(_current[asset], src)) _current.remove(asset);
    }).toJS;
    _current[asset] = src;
    src.start();
  }

  void unlock() => _ctx?.resume();
}
