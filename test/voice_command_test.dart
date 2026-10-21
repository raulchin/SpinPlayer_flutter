import 'package:dj_dev_spinplayer/core/voice/voice_command.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const phrases = {
    'Hola SpinPlayer': VoiceAction.greet,
    'Hola Spin Player': VoiceAction.greet,
    'Reproduce música': VoiceAction.play,
    'Pausa la música': VoiceAction.pause,
    'Siguiente canción': VoiceAction.next,
    'Canción anterior': VoiceAction.previous,
    'Activa aleatorio': VoiceAction.shuffleOn,
    'Desactiva aleatorio': VoiceAction.shuffleOff,
    'Repite esta canción': VoiceAction.repeatOne,
    'Desactiva repetición': VoiceAction.repeatOff,
    'Sube el volumen': VoiceAction.volumeUp,
    'Baja el volumen': VoiceAction.volumeDown,
    '¿Qué canción suena?': VoiceAction.currentTrack,
    'Hola SpinPlayer, PAUSA la música!': VoiceAction.pause,
    'borra todas las canciones': VoiceAction.unknown,
    'desactiva el modo conducción': VoiceAction.unknown,
    'importa archivos': VoiceAction.unknown,
    '': VoiceAction.unknown,
  };
  for (final entry in phrases.entries) {
    test('Recognizes only supported intent: ${entry.key}', () {
      expect(VoiceCommand.parse(entry.key).action, entry.value);
    });
  }

  for (final phrase in [
    'Pon música romántica',
    'Reproduce la playlist romántica',
    'Pon la lista de reproducción romántica',
  ]) {
    test('Resolves a playlist name from $phrase', () {
      final command = VoiceCommand.parse(phrase);
      expect(command.action, VoiceAction.playlist);
      expect(command.playlistName, 'romantica');
    });
  }

  test('Normalizes accents, whitespace and punctuation without fuzzy matching',
      () {
    expect(normalizeVoiceText('  MÚSICA   Romántica! '), 'musica romantica');
    expect(VoiceCommand.parse('tal vez pausa o siguiente').action,
        VoiceAction.unknown);
  });
}
