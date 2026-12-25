// Telefonda başka uygulamanın sesi: Android/iOS'ta sorulur, web'de bilinemez.
export 'other_audio_backend_native.dart'
    if (dart.library.js_interop) 'other_audio_backend_web.dart';
