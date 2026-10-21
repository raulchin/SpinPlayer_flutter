enum VoiceAction {
  greet,
  play,
  pause,
  next,
  previous,
  playlist,
  shuffleOn,
  shuffleOff,
  repeatOne,
  repeatOff,
  volumeUp,
  volumeDown,
  currentTrack,
  unknown,
}

String normalizeVoiceText(String text) {
  const accented = 'áéíóúüñ';
  const plain = 'aeiouun';
  var normalized = text.toLowerCase().trim();
  for (var index = 0; index < accented.length; index++) {
    normalized = normalized.replaceAll(accented[index], plain[index]);
  }
  return normalized
      .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

class VoiceCommand {
  const VoiceCommand(this.action, [this.playlistName]);

  final VoiceAction action;
  final String? playlistName;

  static VoiceCommand parse(String text) {
    var normalized = normalizeVoiceText(text);
    normalized =
        normalized.replaceFirst(RegExp(r'^hola spin\s?player\b'), '').trim();
    if (normalized.isEmpty &&
        normalizeVoiceText(text).startsWith('hola spin')) {
      return const VoiceCommand(VoiceAction.greet);
    }
    final action = switch (normalized) {
      'reproduce musica' ||
      'reproducir musica' ||
      'continua la musica' =>
        VoiceAction.play,
      'pausa la musica' ||
      'pausa musica' ||
      'pausar musica' ||
      'pausa' =>
        VoiceAction.pause,
      'siguiente cancion' ||
      'siguiente pista' ||
      'siguiente' =>
        VoiceAction.next,
      'cancion anterior' ||
      'pista anterior' ||
      'anterior' =>
        VoiceAction.previous,
      'activa aleatorio' ||
      'activar aleatorio' ||
      'activa el aleatorio' =>
        VoiceAction.shuffleOn,
      'desactiva aleatorio' ||
      'desactiva el aleatorio' =>
        VoiceAction.shuffleOff,
      'repite esta cancion' || 'repite la cancion' => VoiceAction.repeatOne,
      'desactiva repeticion' ||
      'no repitas la cancion' =>
        VoiceAction.repeatOff,
      'sube el volumen' || 'sube volumen' => VoiceAction.volumeUp,
      'baja el volumen' || 'baja volumen' => VoiceAction.volumeDown,
      'que cancion suena' || 'que esta sonando' => VoiceAction.currentTrack,
      _ => VoiceAction.unknown,
    };
    if (action != VoiceAction.unknown) return VoiceCommand(action);
    final playlist = RegExp(
      r'^(?:pon|reproduce) (?:la )?(?:playlist|lista(?: de reproduccion)?|musica) (.+)$',
    ).firstMatch(normalized);
    if (playlist != null) {
      return VoiceCommand(VoiceAction.playlist, playlist.group(1)!);
    }
    return const VoiceCommand(VoiceAction.unknown);
  }
}
