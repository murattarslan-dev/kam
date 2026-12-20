/// Sunucu girişi: `dart compile js -O2 -o kam_core.js bin/kam_core_js.dart`.
/// `globalThis.kamCore.handle(json)` → json. Edge Function (supabase/
/// functions/game) bu dosyayı yükleyip her istekte çağırır.
library;

import 'dart:convert';
import 'dart:js_interop';

import 'package:kam_core/kam_core.dart';

/// Derlenen kodun sürümü; sunucu yanıtında döner.
const coreVersion = 1;

@JS('globalThis')
external JSObject get _global;

extension on JSObject {
  external set kamCore(JSObject v);
}

@JS()
@anonymous
extension type _Api._(JSObject _) implements JSObject {
  external factory _Api({JSFunction handle, int version});
}

String _handle(String input) {
  final j = jsonDecode(input) as Map<String, Object?>;
  final now = (j['now'] as num).toInt();
  final out = handleAction(
    state: j['state'] as Map<String, Object?>?,
    action: '${j['action']}',
    args: Map<String, Object?>.from(j['args'] as Map? ?? const {}),
    now: now,
    seed: (j['seed'] as num?)?.toInt() ?? now,
  );
  return jsonEncode({
    'state': out.data.toJson(),
    'result': out.result,
    'error': out.error,
    'public': publicSummary(out.data, now),
    'version': coreVersion,
  });
}

void main() {
  _global.kamCore = _Api(
    handle: ((JSString s) => _handle(s.toDart).toJS).toJS,
    version: coreVersion,
  );
}
