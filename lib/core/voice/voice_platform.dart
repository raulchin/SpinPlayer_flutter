import 'package:flutter/services.dart';

class VoicePlatform {
  const VoicePlatform();

  static const _channel = MethodChannel('com.djdev.spinplayer/voice_control');

  Future<bool> get available async =>
      await _channel.invokeMethod<bool>('availability') ?? false;

  Future<List<String>> listen() async =>
      await _channel.invokeListMethod<String>('listen') ?? const [];

  Future<void> cancel() => _channel.invokeMethod<void>('cancel');

  Future<void> speak(String text) => _channel.invokeMethod<void>(
        'speak',
        {'text': text.length > 500 ? text.substring(0, 500) : text},
      );

  Future<void> stopSpeaking() => _channel.invokeMethod<void>('stopSpeaking');

  Future<void> adjustVolume({required bool increase}) =>
      _channel.invokeMethod<void>(
        'adjustVolume',
        {'direction': increase ? 'up' : 'down'},
      );
}
