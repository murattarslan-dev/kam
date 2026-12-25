import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/audio/other_audio.dart';
import 'package:kam/app/audio/other_audio_backend.dart';

class _Phone implements OtherAudioBackend {
  bool playing = false;
  late void Function(bool) changed;

  @override
  Future<void> init(void Function(bool playing) onChanged) async =>
      changed = onChanged;

  @override
  Future<bool> check() async => playing;
}

void main() {
  testWidgets('açılışta çalan müzik görülür, durunca biraz beklenir', (
    tester,
  ) async {
    final phone = _Phone()..playing = true;
    final other = OtherAudio(backend: phone);
    await other.load();
    expect(other.playing, isTrue);

    // Şarkı arası boşluk: durum değişmez.
    phone.changed(false);
    await tester.pump(OtherAudio.quiet ~/ 2);
    phone.changed(true);
    await tester.pump(OtherAudio.quiet * 2);
    expect(other.playing, isTrue);

    phone.changed(false);
    await tester.pump(OtherAudio.quiet);
    expect(other.playing, isFalse);
  });

  testWidgets('oyun açıkken başlayan müzik hemen, öne gelince de görülür', (
    tester,
  ) async {
    final phone = _Phone();
    final other = OtherAudio(backend: phone);
    await other.load();
    expect(other.playing, isFalse);
    var calls = 0;
    other.addListener(() => calls++);

    phone.changed(true);
    phone.changed(true);
    expect(other.playing, isTrue);
    expect(calls, 1);

    phone.changed(false);
    await tester.pump(OtherAudio.quiet);
    phone.playing = true;
    await other.refresh();
    expect(other.playing, isTrue);
  });
}
