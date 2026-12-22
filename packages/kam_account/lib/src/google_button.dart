/// Web'de Google'ın kendi düğmesi; diğer platformlarda kullanılmaz.
library;

export 'google_button_stub.dart'
    if (dart.library.js_interop) 'google_button_web.dart';
