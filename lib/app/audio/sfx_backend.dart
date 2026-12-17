// Platforma göre efekt çalıcı: telefonda just_audio havuzu, web'de Web Audio.
export 'sfx_backend_native.dart'
    if (dart.library.js_interop) 'sfx_backend_web.dart';
