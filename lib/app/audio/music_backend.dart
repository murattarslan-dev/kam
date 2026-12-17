// Platforma göre müzik çalıcı: telefonda just_audio, web'de Web Audio.
export 'music_backend_native.dart'
    if (dart.library.js_interop) 'music_backend_web.dart';
