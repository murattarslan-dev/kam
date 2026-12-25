import 'dart:io';

import 'package:just_audio/just_audio.dart';

/// Oyunun bütün sesleri bu oynatıcıyla açılır.
///
/// Android'de ses odağı istemez: odağı almak telefonda çalan müziği
/// durdurur. iOS'ta oturum başkalarıyla birlikte çalacak biçimde kurulduğu
/// için (other_audio_backend_native.dart) etkinleştirmek kimseyi kesmez.
AudioPlayer gamePlayer() =>
    AudioPlayer(handleAudioSessionActivation: !Platform.isAndroid);
