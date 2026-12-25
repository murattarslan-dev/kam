/// Web: tarayıcı başka uygulamaların çaldığını bildirmez.
class OtherAudioBackend {
  Future<void> init(void Function(bool playing) onChanged) async {}

  Future<bool> check() async => false;
}
