import 'dart:io';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/services.dart';

/// Oyunun ses oturumunu başka uygulamaların müziğiyle birlikte çalacak
/// biçimde kurar ve başka bir uygulama çalıyor mu diye bakar.
///
/// Oturum kurulmazsa just_audio ilk seste "müzik uygulaması" ayarını
/// kullanır; o da telefonda çalan müziği (Spotify vb.) durdurur.
class OtherAudioBackend {
  /// Android tarafı MainActivity.kt'de.
  static const _channel = MethodChannel('kam/audio');

  /// Android: oyunun sesleri "game" kullanımıyla çalar. MainActivity.kt
  /// başka uygulamaların sesini bu kullanımla ayırır; "media" yapılırsa
  /// oyun kendi müziğini başkasınınki sanıp susar.
  /// iOS: [AVAudioSessionCategoryOptions.mixWithOthers] başkasını kesmez.
  static const _config = AudioSessionConfiguration(
    avAudioSessionCategory: AVAudioSessionCategory.playback,
    avAudioSessionCategoryOptions: AVAudioSessionCategoryOptions.mixWithOthers,
    avAudioSessionMode: AVAudioSessionMode.defaultMode,
    androidAudioAttributes: AndroidAudioAttributes(
      contentType: AndroidAudioContentType.music,
      usage: AndroidAudioUsage.game,
    ),
  );

  Future<void> init(void Function(bool playing) onChanged) async {
    if (Platform.isAndroid) {
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'otherAudio') onChanged(call.arguments as bool);
      });
      await (await AudioSession.instance).configure(_config);
    } else if (Platform.isIOS) {
      AVAudioSession().silenceSecondaryAudioHintStream.listen(
        (type) => onChanged(
          type == AVAudioSessionSilenceSecondaryAudioHintType.begin,
        ),
      );
      await _activateIos();
    }
  }

  /// iOS başkasının çaldığını yalnız etkin oturuma bildirir. Reklamlar
  /// oturumun ayarını değiştirebildiğinden her denetimde yeniden kurulur.
  Future<void> _activateIos() async {
    final session = await AudioSession.instance;
    await session.configure(_config);
    await session.setActive(true);
  }

  Future<bool> check() async {
    if (Platform.isAndroid) {
      return await _channel.invokeMethod<bool>('otherAudioPlaying') ?? false;
    }
    if (Platform.isIOS) {
      await _activateIos();
      return AVAudioSession().secondaryAudioShouldBeSilencedHint;
    }
    return false;
  }
}
