import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../../core/audio/spin_audio_handler.dart';
import '../../../../core/voice/voice_command.dart';
import '../../../../core/voice/voice_platform.dart';
import '../../../library/presentation/providers/library_provider.dart';
import '../../../playlists/domain/entities/user_playlist.dart';
import '../../../playlists/presentation/providers/playlists_provider.dart';
import 'audio_player_provider.dart';
import 'driving_mode_provider.dart';

enum VoicePhase { idle, listening, executing, speaking, error }

class VoiceControlState {
  const VoiceControlState(this.phase, [this.message = '']);

  final VoicePhase phase;
  final String message;
  bool get busy => phase != VoicePhase.idle && phase != VoicePhase.error;
}

final voicePlatformProvider = Provider<VoicePlatform>((ref) {
  return const VoicePlatform();
});

final voiceControlProvider =
    StateNotifierProvider<VoiceControlController, VoiceControlState>(
  (ref) => VoiceControlController(ref, ref.read(voicePlatformProvider)),
);

class VoiceControlController extends StateNotifier<VoiceControlState> {
  VoiceControlController(this.ref, this.platform)
      : super(const VoiceControlState(VoicePhase.idle));

  final Ref ref;
  final VoicePlatform platform;
  int _generation = 0;
  bool _cancelling = false;

  bool _current(int generation) => mounted && _generation == generation;

  Future<void> configure() async {
    ensureDrivingActionsAllowed(ref.read(drivingModeProvider));
    if (state.busy) return;
    final generation = ++_generation;
    state = const VoiceControlState(VoicePhase.executing);
    try {
      final available = await platform.available;
      if (!_current(generation)) return;
      if (!available) {
        throw PlatformException(code: 'unavailable');
      }
      ensureDrivingActionsAllowed(ref.read(drivingModeProvider));
      final permission = await Permission.microphone.request();
      if (!_current(generation)) return;
      state = VoiceControlState(
        permission.isGranted ? VoicePhase.idle : VoicePhase.error,
        permission.isGranted
            ? 'Voz disponible. Pulsa el microfono en modo conduccion.'
            : 'Permite el microfono desde los ajustes de Android antes de conducir.',
      );
    } catch (error) {
      if (_current(generation)) {
        state = VoiceControlState(VoicePhase.error, _errorText(error));
      }
    }
  }

  Future<void> listen() async {
    if (state.busy) return;
    final generation = ++_generation;
    state = const VoiceControlState(VoicePhase.listening, 'Escuchando...');
    try {
      final permission = await Permission.microphone.status;
      if (!_current(generation)) return;
      if (!permission.isGranted) {
        throw PlatformException(code: 'microphone_permission');
      }
      if (!await platform.available) {
        throw PlatformException(code: 'unavailable');
      }
      if (!_current(generation)) return;
      final results = await platform.listen();
      if (!_current(generation)) return;
      if (results.isEmpty) throw PlatformException(code: 'no_match');
      final command = VoiceCommand.parse(results.first);
      state = const VoiceControlState(VoicePhase.executing);
      final response = await _execute(command, generation);
      if (!_current(generation)) return;
      state = VoiceControlState(VoicePhase.speaking, response);
      await platform.speak(response);
      if (_current(generation)) {
        state = VoiceControlState(VoicePhase.idle, response);
      }
    } catch (error) {
      if (!_current(generation)) return;
      state = VoiceControlState(VoicePhase.error, _errorText(error));
    }
  }

  Future<String> _execute(VoiceCommand command, int generation) async {
    final playback = ref.read(audioPlaybackProvider);
    switch (command.action) {
      case VoiceAction.greet:
        return 'Hola. Pulsa el microfono y dime un comando.';
      case VoiceAction.play:
        if (playback.currentTrack != null) {
          await playback.play();
          _checkPlayback();
          return 'Reproduciendo musica.';
        }
        final tracks = ref.read(libraryProvider).tracks;
        if (tracks.isNotEmpty) {
          await playback.playTrack(tracks.first,
              queue: tracks, queueId: 'voice-library');
          _checkPlayback();
          return 'Reproduciendo musica.';
        }
        return 'Selecciona una playlist antes de conducir.';
      case VoiceAction.pause:
        await playback.pause();
        return 'Musica en pausa.';
      case VoiceAction.next:
        if (!playback.hasNext) return 'No hay siguiente cancion.';
        await playback.playNext();
        _checkPlayback();
        return 'Siguiente cancion.';
      case VoiceAction.previous:
        if (!playback.hasPrevious) return 'No hay cancion anterior.';
        await playback.playPrevious();
        _checkPlayback();
        return 'Cancion anterior.';
      case VoiceAction.playlist:
        final controller = ref.read(playlistsProvider.notifier);
        await controller.ready;
        if (!_current(generation)) return '';
        final name = command.playlistName!;
        final playlists = ref.read(playlistsProvider);
        final matches = playlists.where((playlist) {
          final title = normalizeVoiceText(playlist.name);
          final shortTitle =
              title.replaceFirst(RegExp(r'^(?:playlist|lista|musica) '), '');
          return title == name || shortTitle == name;
        }).toList(growable: false);
        if (matches.isEmpty) return 'No encontre una playlist llamada $name.';
        if (matches.length > 1) {
          return 'Hay varias playlists con ese nombre. Usa un nombre unico.';
        }
        return _playPlaylist(matches.single);
      case VoiceAction.shuffleOn:
        await playback.setShuffleEnabled(true);
        return 'Aleatorio activado.';
      case VoiceAction.shuffleOff:
        await playback.setShuffleEnabled(false);
        return 'Aleatorio desactivado.';
      case VoiceAction.repeatOne:
        if (playback.currentTrack == null) return 'No hay una cancion activa.';
        await playback.setRepeatMode(SpinRepeatMode.one);
        return 'Repetire esta cancion.';
      case VoiceAction.repeatOff:
        await playback.setRepeatMode(SpinRepeatMode.off);
        return 'Repeticion desactivada.';
      case VoiceAction.volumeUp:
        await platform.adjustVolume(increase: true);
        return 'Volumen aumentado.';
      case VoiceAction.volumeDown:
        await platform.adjustVolume(increase: false);
        return 'Volumen reducido.';
      case VoiceAction.currentTrack:
        final track = playback.currentTrack;
        return track == null
            ? 'No hay una cancion activa.'
            : '${track.title}, de ${track.artist}.';
      case VoiceAction.unknown:
        return 'No entendi el comando. Pulsa el microfono e intenta de nuevo.';
    }
  }

  Future<String> _playPlaylist(UserPlaylist playlist) async {
    if (playlist.tracks.isEmpty) {
      return 'La playlist ${playlist.name} esta vacia.';
    }
    await ref.read(audioPlaybackProvider).playTrack(
          playlist.tracks.first,
          queue: playlist.tracks,
          queueId: playlist.id,
        );
    _checkPlayback();
    return 'Reproduciendo ${playlist.name}.';
  }

  void _checkPlayback() {
    if (ref
            .read(spinAudioHandlerProvider)
            .playbackState
            .value
            .processingState ==
        AudioProcessingState.error) {
      throw StateError('No se pudo reproducir el archivo de audio.');
    }
  }

  Future<void> cancel() async {
    if (!mounted || _cancelling) return;
    final generation = ++_generation;
    if (!state.busy) {
      state = const VoiceControlState(VoicePhase.idle);
      return;
    }
    _cancelling = true;
    state = const VoiceControlState(VoicePhase.executing, 'Cancelando voz...');
    try {
      await platform.cancel();
      await platform.stopSpeaking();
    } catch (error) {
      debugPrint('No se pudo cancelar la voz: $error');
    } finally {
      _cancelling = false;
      if (_current(generation)) {
        state = const VoiceControlState(VoicePhase.idle);
      }
    }
  }

  String _errorText(Object error) {
    if (error is PlatformException) {
      return switch (error.code) {
        'microphone_permission' =>
          'Configura el microfono en Ajustes antes de conducir.',
        'unavailable' =>
          'Esta radio no tiene un servicio de reconocimiento de voz disponible.',
        'speech_timeout' ||
        'timeout' ||
        'no_match' =>
          'No se entendio la voz. Pulsa el microfono e intenta de nuevo.',
        'cancelled' || 'not_resumed' => 'Escucha cancelada.',
        'tts_unavailable' ||
        'tts_language_unavailable' ||
        'tts_error' =>
          'El comando se proceso, pero la radio no pudo responder con voz en espanol.',
        'audio_focus_denied' ||
        'audio_focus_lost' =>
          'El audio de voz no esta disponible ahora. Intenta de nuevo.',
        _ => 'No se pudo completar el comando de voz.',
      };
    }
    debugPrint('Error de comando de voz: $error');
    return 'No se pudo completar el comando. Comprueba las playlists y el audio.';
  }
}
