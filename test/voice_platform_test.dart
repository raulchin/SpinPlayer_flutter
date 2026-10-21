import 'package:dj_dev_spinplayer/core/voice/voice_platform.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.djdev.spinplayer/voice_control');
  const platform = VoicePlatform();
  final calls = <MethodCall>[];

  setUp(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return switch (call.method) {
        'availability' => true,
        'listen' => ['Pausa la musica'],
        _ => null,
      };
    });
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('Voice channel uses the same methods and arguments as Android',
      () async {
    expect(await platform.available, isTrue);
    expect(await platform.listen(), ['Pausa la musica']);
    await platform.speak('Titulo, de artista.');
    await platform.adjustVolume(increase: true);
    await platform.adjustVolume(increase: false);
    await platform.cancel();
    await platform.stopSpeaking();
    expect(calls.map((call) => call.method), [
      'availability',
      'listen',
      'speak',
      'adjustVolume',
      'adjustVolume',
      'cancel',
      'stopSpeaking',
    ]);
    expect(calls[2].arguments, {'text': 'Titulo, de artista.'});
    expect(calls[3].arguments, {'direction': 'up'});
    expect(calls[4].arguments, {'direction': 'down'});
  });

  test('Spoken metadata respects the native text limit', () async {
    await platform.speak('x' * 700);
    expect((calls.single.arguments as Map)['text'], hasLength(500));
  });
}
