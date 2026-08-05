import 'package:share_plus/share_plus.dart';

import '../../features/playlists/domain/entities/local_audio_track.dart';

Future<void> shareAudioTrack(LocalAudioTrack track) {
  return Share.shareXFiles(
    [XFile(track.path)],
    text: 'Escucha "${track.title}" en Dj-Dev SpinPlayer',
    subject: track.title,
  );
}
